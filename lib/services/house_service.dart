import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../core/utils/invite_code_generator.dart';
import '../models/house_model.dart';
import '../models/house_member_model.dart';
import '../models/user_model.dart';

// Ev yonetimi islemlerine ozel hata sinifi.
class HouseServiceException implements Exception {
  final String message;

  const HouseServiceException(this.message);

  @override
  String toString() => message;
}

// Davet kodu cakismalarini ayirt etmek icin kullanilir.
class _InviteCodeCollision implements Exception {
  const _InviteCodeCollision();
}

class HouseService {
  final FirebaseFirestore _firestore;
  final FirebaseAuth _auth;

  static const int maxHouseNameLength = 80;
  static const int maxInviteCodeAttempts = 5;

  // Firebase bagimliliklari testlerde degistirilebilir.
  HouseService({FirebaseFirestore? firestore, FirebaseAuth? auth})
    : _firestore = firestore ?? FirebaseFirestore.instance,
      _auth = auth ?? FirebaseAuth.instance;

  // ==================================================
  // 1. FIRESTORE KOLEKSIYON REFERANSLARI
  // ==================================================

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  CollectionReference<Map<String, dynamic>> get _houses =>
      _firestore.collection('houses');

  CollectionReference<Map<String, dynamic>> get _houseInvites =>
      _firestore.collection('houseInvites');

  CollectionReference<Map<String, dynamic>> _members(String houseId) {
    return _houses.doc(houseId).collection('members');
  }

  // ==================================================
  // 2. KULLANICI VE VERI DOGRULAMA
  // ==================================================

  // Giris yapmis kullanicinin UID bilgisini alir.
  String _requireUid() {
    final user = _auth.currentUser;

    if (user == null) {
      throw const HouseServiceException(
        'Bu işlemi yapabilmek için giriş yapmalısınız.',
      );
    }

    return user.uid;
  }

  // Ev adini dogrular.
  String _validateHouseName(String name) {
    final normalizedName = name.trim();

    if (normalizedName.isEmpty) {
      throw const HouseServiceException('Ev adı boş bırakılamaz.');
    }

    if (normalizedName.length > maxHouseNameLength) {
      throw const HouseServiceException(
        'Ev adı en fazla 80 karakter olabilir.',
      );
    }

    return normalizedName;
  }

  // Firestore ev belge kimligini dogrular.
  String _validateHouseId(String houseId) {
    if (houseId.trim().isEmpty ||
        houseId != houseId.trim() ||
        houseId.contains('/') ||
        houseId == '.' ||
        houseId == '..') {
      throw const HouseServiceException('Geçersiz ev kimliği.');
    }

    return houseId;
  }

  // Firestore kullanici belgesini UserModel'e donusturur.
  UserModel _requireProfile(DocumentSnapshot<Map<String, dynamic>> document) {
    if (!document.exists || document.data() == null) {
      throw const HouseServiceException(
        'Öncelikle kullanıcı profilinizi tamamlamalısınız.',
      );
    }

    return UserModel.fromDocument(document);
  }

  // Kullanicinin baska bir eve uye olup olmadigini kontrol eder.
  void _ensureUserHasNoHouse(UserModel user) {
    if (user.hasHouse) {
      throw const HouseServiceException('Zaten bir ortak eve üyesiniz.');
    }
  }

  // ==================================================
  // 3. YENI EV OLUSTURMA
  // ==================================================

  Future<String> createHouse({required String name}) async {
    final uid = _requireUid();
    final houseName = _validateHouseName(name);

    final userRef = _users.doc(uid);

    // Firestore otomatik olarak benzersiz ev kimligi uretir.
    final houseRef = _houses.doc();

    for (var attempt = 0; attempt < maxInviteCodeAttempts; attempt++) {
      final inviteCode = InviteCodeGenerator.generate();

      final inviteRef = _houseInvites.doc(inviteCode);

      final memberRef = _members(houseRef.id).doc(uid);

      try {
        return await _firestore.runTransaction<String>((transaction) async {
          // Transaction icerisinde once tum okumalar yapilir.
          final userSnapshot = await transaction.get(userRef);

          final profile = _requireProfile(userSnapshot);

          _ensureUserHasNoHouse(profile);

          final inviteSnapshot = await transaction.get(inviteRef);

          // Ayni davet kodu daha once kullanilmis olabilir.
          if (inviteSnapshot.exists) {
            throw const _InviteCodeCollision();
          }

          // Ev modeli olusturulur.
          final house = HouseModel(
            id: houseRef.id,
            name: houseName,
            ownerId: uid,
            inviteCode: inviteCode,
          );

          // Evi olusturan kullanici yonetici olur.
          final owner = HouseMemberModel(
            userId: uid,
            houseId: houseRef.id,
            displayName: profile.fullName,
            role: HouseMemberRole.owner,
            availableDays: profile.availableDays,
          );

          // 1. Ev belgesinin olusturulmasi.
          transaction.set(houseRef, {
            ...house.toMap(),
            'createdAt': FieldValue.serverTimestamp(),
            'updatedAt': FieldValue.serverTimestamp(),
          });

          // 2. Ev yoneticisinin uyelik belgesi.
          transaction.set(memberRef, {
            ...owner.toMap(),
            'joinedAt': FieldValue.serverTimestamp(),
            'joinCode': inviteCode,
          });

          // 3. Davet kodunun ev ile eslestirilmesi.
          transaction.set(inviteRef, {
            'houseId': houseRef.id,
            'createdAt': FieldValue.serverTimestamp(),
          });

          // 4. Mevcut kullanici profilinin guncellenmesi.
          // Diger profil alanlari korunur.
          transaction.update(userRef, {
            'houseId': houseRef.id,
            'updatedAt': FieldValue.serverTimestamp(),
          });

          return houseRef.id;
        });
      } on _InviteCodeCollision {
        // Kod cakismasi halinde yeni bir kod denenir.
        continue;
      }
    }

    throw const HouseServiceException(
      'Benzersiz davet kodu oluşturulamadı. '
      'Lütfen tekrar deneyiniz.',
    );
  }

  // ==================================================
  // 4. DAVET KODUYLA EVE KATILMA
  // ==================================================

  Future<String> joinHouse({required String inviteCode}) async {
    final uid = _requireUid();

    final normalizedCode = InviteCodeGenerator.validateAndNormalize(inviteCode);

    final userRef = _users.doc(uid);

    final inviteRef = _houseInvites.doc(normalizedCode);

    return _firestore.runTransaction<String>((transaction) async {
      // Once kullanici profili okunur.
      final userSnapshot = await transaction.get(userRef);

      final profile = _requireProfile(userSnapshot);

      _ensureUserHasNoHouse(profile);

      // Davet kodunun Firestore kaydi kontrol edilir.
      final inviteSnapshot = await transaction.get(inviteRef);

      final inviteData = inviteSnapshot.data();

      if (!inviteSnapshot.exists || inviteData == null) {
        throw const HouseServiceException('Davet kodu bulunamadı.');
      }

      final storedHouseId = inviteData['houseId'];

      if (storedHouseId is! String) {
        throw const HouseServiceException(
          'Davet koduna ait ev bilgisi geçersiz.',
        );
      }

      final houseId = _validateHouseId(storedHouseId);

      final memberRef = _members(houseId).doc(uid);

      // Yeni katilan kullanici normal uye olur.
      final member = HouseMemberModel(
        userId: uid,
        houseId: houseId,
        displayName: profile.fullName,
        role: HouseMemberRole.member,
        availableDays: profile.availableDays,
      );

      // Uyelik kaydi olusturulur.
      transaction.set(memberRef, {
        ...member.toMap(),
        'joinedAt': FieldValue.serverTimestamp(),
        'joinCode': normalizedCode,
      });

      // Kullanicinin mevcut profilinde ev kimligi guncellenir.
      transaction.update(userRef, {
        'houseId': houseId,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      return houseId;
    });
  }

  // ==================================================
  // 5. KULLANICININ EV BILGISINI GETIRME
  // ==================================================

  Future<String?> getCurrentHouseId() async {
    final uid = _requireUid();

    final snapshot = await _users.doc(uid).get();

    final profile = _requireProfile(snapshot);

    return profile.houseId;
  }

  // Kullanicinin ev uyeligindeki degisiklikleri anlik izler.
  Stream<String?> watchCurrentHouseId() {
    final uid = _requireUid();

    return _users
        .doc(uid)
        .snapshots(includeMetadataChanges: true)
        .where(
          (snapshot) =>
              !snapshot.metadata.hasPendingWrites &&
              (snapshot.exists || !snapshot.metadata.isFromCache),
        )
        .map((snapshot) => _requireProfile(snapshot).houseId)
        .distinct();
  }

  // ==================================================
  // 6. EV BILGILERINI GETIRME
  // ==================================================

  Future<HouseModel?> getHouse(String houseId) async {
    _requireUid();

    final validatedId = _validateHouseId(houseId);

    final snapshot = await _houses.doc(validatedId).get();

    if (!snapshot.exists) {
      return null;
    }

    return HouseModel.fromDocument(snapshot);
  }

  // Ev bilgilerindeki degisiklikleri anlik olarak izler.
  Stream<HouseModel?> watchHouse(String houseId) {
    _requireUid();

    final validatedId = _validateHouseId(houseId);

    return _houses.doc(validatedId).snapshots().map((snapshot) {
      if (!snapshot.exists) {
        return null;
      }

      return HouseModel.fromDocument(snapshot);
    });
  }

  // ==================================================
  // 7. EV UYELERINI GETIRME
  // ==================================================

  Stream<List<HouseMemberModel>> watchMembers(String houseId) {
    _requireUid();

    final validatedId = _validateHouseId(houseId);

    return _members(validatedId).snapshots().map((snapshot) {
      final members = snapshot.docs
          .map(
            (document) =>
                HouseMemberModel.fromDocument(document, houseId: validatedId),
          )
          .toList();

      // Yonetici ilk sirada, diger uyeler isim sirasinda.
      members.sort((first, second) {
        if (first.isOwner != second.isOwner) {
          return first.isOwner ? -1 : 1;
        }

        final nameComparison = first.displayName.toLowerCase().compareTo(
          second.displayName.toLowerCase(),
        );

        if (nameComparison != 0) {
          return nameComparison;
        }

        return first.userId.compareTo(second.userId);
      });

      return List<HouseMemberModel>.unmodifiable(members);
    });
  }

  // ==================================================
  // 8. EV ADINI GUNCELLEME
  // ==================================================

  Future<void> updateHouseName({
    required String houseId,
    required String name,
  }) async {
    final uid = _requireUid();

    final validatedId = _validateHouseId(houseId);

    final houseName = _validateHouseName(name);

    final houseRef = _houses.doc(validatedId);

    await _firestore.runTransaction<void>((transaction) async {
      final snapshot = await transaction.get(houseRef);

      if (!snapshot.exists) {
        throw const HouseServiceException('Ev bilgisi bulunamadı.');
      }

      final house = HouseModel.fromDocument(snapshot);

      if (!house.isOwner(uid)) {
        throw const HouseServiceException(
          'Ev adını yalnızca ev yöneticisi değiştirebilir.',
        );
      }

      transaction.update(houseRef, {
        'name': houseName,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // ==================================================
  // 9. MUSAITLIK GUNLERINI GUNCELLEME
  // ==================================================

  Future<void> updateAvailability({
    required String houseId,
    required List<int> availableDays,
  }) async {
    final uid = _requireUid();

    final validatedId = _validateHouseId(houseId);

    // Gunler pazartesi 1, pazar 7 olacak sekilde tutulur.
    if (availableDays.any((day) => day < 1 || day > 7)) {
      throw const HouseServiceException(
        'Müsaitlik günleri 1 ile 7 arasında olmalıdır.',
      );
    }

    final normalizedDays = availableDays.toSet().toList()..sort();

    final userRef = _users.doc(uid);

    final memberRef = _members(validatedId).doc(uid);

    await _firestore.runTransaction<void>((transaction) async {
      final userSnapshot = await transaction.get(userRef);

      final profile = _requireProfile(userSnapshot);

      if (profile.houseId != validatedId) {
        throw const HouseServiceException('Bu evin üyesi değilsiniz.');
      }

      final memberSnapshot = await transaction.get(memberRef);

      if (!memberSnapshot.exists) {
        throw const HouseServiceException('Ev üyeliğiniz bulunamadı.');
      }

      // Ev uyeligi ve kullanici profili birlikte guncellenir.
      transaction.update(memberRef, {'availableDays': normalizedDays});

      transaction.update(userRef, {
        'availableDays': normalizedDays,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }
}

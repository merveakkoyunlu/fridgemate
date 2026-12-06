import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:fridgemate/services/house_service.dart';

// Daha once olusturdugumuz test evinin davet kodu.
const testInviteCode = '8WXVCWL6PZ';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kDebugMode) {
    throw StateError(
      'Emulator uygulamasi yalnizca debug modunda calistirilabilir.',
    );
  }

  // Bagimsiz Firebase test uygulamasi.
  final testApp = await Firebase.initializeApp(
    name: 'fridgemate-emulator',
    options: const FirebaseOptions(
      apiKey: 'AIzaSyAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA',
      appId: '1:1234567890:android:1234567890abcdef',
      messagingSenderId: '1234567890',
      projectId: 'demo-fridgemate',
    ),
  );

  if (testApp.options.projectId != 'demo-fridgemate') {
    throw StateError('Yanlis Firebase projesi!');
  }

  // Authentication Emulator.
  final auth = FirebaseAuth.instanceFor(app: testApp);

  await auth.useAuthEmulator('10.0.2.2', 9099);

  // Firestore Emulator.
  final firestore = FirebaseFirestore.instanceFor(app: testApp);

  firestore.settings = const Settings(persistenceEnabled: false);

  firestore.useFirestoreEmulator('10.0.2.2', 8080);

  // Gercek HouseService.
  final houseService = HouseService(firestore: firestore, auth: auth);

  debugPrint('FIREBASE TEST ORTAMI HAZIR');
  debugPrint('Proje: ${testApp.options.projectId}');

  runApp(
    JoinTestApp(testResult: runHouseJoinTest(auth, firestore, houseService)),
  );
}

// ==================================================
// TEST DOGRULAMA FONKSIYONU
// ==================================================

void verify(bool condition, String message) {
  if (!condition) {
    throw StateError(message);
  }
}

// ==================================================
// EVE KATILMA ENTEGRASYON TESTLERI
// ==================================================

Future<String> runHouseJoinTest(
  FirebaseAuth auth,
  FirebaseFirestore firestore,
  HouseService houseService,
) async {
  debugPrint('====================================');
  debugPrint('EVE KATILMA ENTEGRASYON TESTI');
  debugPrint('====================================');

  var passedTests = 0;

  try {
    // ----------------------------------------------
    // YENI TEST KULLANICISININ HAZIRLANMASI
    // ----------------------------------------------

    await auth.signOut();

    final uniqueId = DateTime.now().microsecondsSinceEpoch;

    final email = 'member_$uniqueId@example.com';

    final credential = await auth.createUserWithEmailAndPassword(
      email: email,
      password: 'FridgeMateTest123!',
    );

    final user = credential.user;

    if (user == null) {
      throw StateError('Test kullanicisi olusturulamadi.');
    }

    final userRef = firestore.collection('users').doc(user.uid);

    await userRef.set({
      'uid': user.uid,
      'firstName': 'Test',
      'lastName': 'Uye',
      'email': email,
      'availableDays': [2, 4, 6],
      'createdAt': FieldValue.serverTimestamp(),
    });

    debugPrint('[HAZIR] Yeni test uyesi olusturuldu.');
    debugPrint('UID: ${user.uid}');
    debugPrint('Email: $email');

    // Yeni kullanicinin henuz bir evi olmamali.
    final initialHouseId = await houseService.getCurrentHouseId();

    verify(initialHouseId == null, 'Yeni kullanici zaten bir eve uye.');

    // Mevcut davet kodunun kaydini kontrol et.
    final inviteSnapshot = await firestore
        .collection('houseInvites')
        .doc(testInviteCode)
        .get(const GetOptions(source: Source.server));

    final inviteData = inviteSnapshot.data();

    if (inviteData == null) {
      throw StateError(
        'Test evinin davet kodu bulunamadi. '
        'Firebase Emulator verilerini kontrol edin.',
      );
    }

    final expectedHouseId = inviteData['houseId'];

    verify(
      expectedHouseId is String && expectedHouseId.isNotEmpty,
      'Davet koduna ait ev kimligi gecersiz.',
    );

    // ----------------------------------------------
    // TEST 1 - DAVET KODUYLA EVE KATILMA
    // ----------------------------------------------

    // Kucuk harf ve bosluklarla normalizasyonu da
    // gercek servis uzerinde test ediyoruz.
    final houseId = await houseService.joinHouse(
      inviteCode: '  ${testInviteCode.toLowerCase()}  ',
    );

    verify(houseId == expectedHouseId, 'Kullanici yanlis eve katildi.');

    passedTests++;

    debugPrint('[BASARILI 1/5] Eve katilindi.');
    debugPrint('Ev ID: $houseId');

    // ----------------------------------------------
    // TEST 2 - YENI UYELIK BELGESI
    // ----------------------------------------------

    final houseRef = firestore.collection('houses').doc(houseId);

    final memberSnapshot = await houseRef
        .collection('members')
        .doc(user.uid)
        .get(const GetOptions(source: Source.server));

    final memberData = memberSnapshot.data();

    if (memberData == null) {
      throw StateError('Yeni uyelik belgesi bulunamadi.');
    }

    verify(memberData['role'] == 'member', 'Yeni kullanicinin rolu hatali.');

    verify(memberData['displayName'] == 'Test Uye', 'Uye adi hatali.');

    verify(
      listEquals(List<int>.from(memberData['availableDays']), [2, 4, 6]),
      'Musaitlik gunleri dogru aktarilmadi.',
    );

    verify(
      memberData['joinCode'] == testInviteCode,
      'Uyelik davet kodu hatali.',
    );

    verify(memberData['joinedAt'] is Timestamp, 'Uyelik tarihi hatali.');

    verify(
      memberData.containsKey('lastAssignedAt') &&
          memberData['lastAssignedAt'] == null,
      'Son gorev atama bilgisi hatali.',
    );

    passedTests++;

    debugPrint('[BASARILI 2/5] Yeni uyelik dogrulandi.');

    // ----------------------------------------------
    // TEST 3 - KULLANICI PROFILININ GUNCELLENMESI
    // ----------------------------------------------

    final userSnapshot = await userRef.get(
      const GetOptions(source: Source.server),
    );

    final userData = userSnapshot.data();

    if (userData == null) {
      throw StateError('Kullanici profili bulunamadi.');
    }

    verify(
      userData['houseId'] == houseId,
      'Kullanici profiline ev kimligi eklenmedi.',
    );

    verify(
      userData['uid'] == user.uid &&
          userData['firstName'] == 'Test' &&
          userData['lastName'] == 'Uye' &&
          userData['email'] == email,
      'Mevcut profil bilgileri bozuldu.',
    );

    verify(
      listEquals(List<int>.from(userData['availableDays']), [2, 4, 6]),
      'Profil musaitlik bilgileri degisti.',
    );

    verify(
      userData['createdAt'] is Timestamp && userData['updatedAt'] is Timestamp,
      'Profil zaman bilgileri hatali.',
    );

    final currentHouseId = await houseService.getCurrentHouseId();

    verify(
      currentHouseId == houseId,
      'HouseService mevcut evi dogru okuyamadi.',
    );

    passedTests++;

    debugPrint('[BASARILI 3/5] Kullanici profili dogrulandi.');

    // ----------------------------------------------
    // TEST 4 - EV BILGILERINE ERISIM
    // ----------------------------------------------

    final house = await houseService.getHouse(houseId);

    if (house == null) {
      throw StateError('Ev bilgileri okunamadi.');
    }

    verify(house.id == houseId, 'Okunan ev kimligi hatali.');

    verify(house.name == 'Entegrasyon Test Evi', 'Ev adi hatali.');

    verify(house.inviteCode == testInviteCode, 'Ev davet kodu hatali.');

    verify(house.ownerId != user.uid, 'Yeni uye yanlislikla yonetici oldu.');

    passedTests++;

    debugPrint('[BASARILI 4/5] Ev bilgilerine erisildi.');

    // ----------------------------------------------
    // TEST 5 - EV UYELERININ LISTELENMESI
    // ----------------------------------------------

    final members = await houseService
        .watchMembers(houseId)
        .firstWhere(
          (items) =>
              items.any((member) => member.userId == user.uid) &&
              items.any((member) => member.userId == house.ownerId),
        )
        .timeout(const Duration(seconds: 30));

    verify(members.length >= 2, 'Ev uyeleri eksik.');

    verify(
      members.first.userId == house.ownerId && members.first.isOwner,
      'Yonetici ilk sirada degil.',
    );

    final newMember = members.firstWhere((member) => member.userId == user.uid);

    verify(!newMember.isOwner, 'Yeni kullanici yonetici olarak gorunuyor.');

    verify(
      listEquals(newMember.availableDays, [2, 4, 6]),
      'Uye modelindeki musaitlik bilgileri hatali.',
    );

    passedTests++;

    debugPrint('[BASARILI 5/5] Ev uyeleri dogrulandi.');

    debugPrint('Toplam uye sayisi: ${members.length}');

    for (final member in members) {
      debugPrint(
        '${member.displayName} | '
        '${member.role.name} | '
        '${member.availableDays}',
      );
    }

    // ----------------------------------------------
    // NIHAI TEST SONUCU
    // ----------------------------------------------

    debugPrint('====================================');
    debugPrint('$passedTests/5 TEST BASARILI');
    debugPrint('EVE KATILMA ENTEGRASYONU BASARILI');
    debugPrint('Ev ID: $houseId');
    debugPrint('Davet kodu: $testInviteCode');
    debugPrint('====================================');

    return '5/5 eve katılma testi başarılı!';
  } catch (error, stackTrace) {
    debugPrint('====================================');
    debugPrint('EVE KATILMA TESTI BASARISIZ');
    debugPrint('Basarili test: $passedTests/5');
    debugPrint('Hata: $error');
    debugPrint('$stackTrace');
    debugPrint('====================================');

    rethrow;
  }
}

// ==================================================
// TEST SONUC EKRANI
// ==================================================

class JoinTestApp extends StatelessWidget {
  final Future<String> testResult;

  const JoinTestApp({super.key, required this.testResult});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        appBar: AppBar(title: const Text('FridgeMate Test Ortamı')),
        body: FutureBuilder<String>(
          future: testResult,
          builder: (context, snapshot) {
            if (snapshot.connectionState != ConnectionState.done) {
              return const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(),
                    SizedBox(height: 20),
                    Text('Eve katılma test ediliyor...'),
                  ],
                ),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.error_outline,
                        color: Colors.red,
                        size: 64,
                      ),
                      const SizedBox(height: 20),
                      const Text('Eve katılma testi başarısız.'),
                      const SizedBox(height: 12),
                      SelectableText(
                        '${snapshot.error}',
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              );
            }

            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.check_circle_outline,
                      color: Colors.green,
                      size: 72,
                    ),
                    const SizedBox(height: 20),
                    Text(
                      snapshot.data ?? '',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    const Text('Proje: demo-fridgemate'),
                    const SizedBox(height: 12),
                    const Text('Eve katılma başarılı'),
                    const Text('Üyelik doğrulandı'),
                    const Text('Kullanıcı profili doğrulandı'),
                    const Text('Ev bilgileri doğrulandı'),
                    const Text('Üye listesi doğrulandı'),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

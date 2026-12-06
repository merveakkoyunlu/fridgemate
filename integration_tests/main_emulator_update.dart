import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:fridgemate/services/house_service.dart';

const testPassword = 'FridgeMateTest123!';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kDebugMode) {
    throw StateError(
      'Emulator uygulamasi yalnizca debug modunda calistirilabilir.',
    );
  }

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

  final auth = FirebaseAuth.instanceFor(app: testApp);

  await auth.useAuthEmulator('10.0.2.2', 9099);

  final firestore = FirebaseFirestore.instanceFor(app: testApp);

  firestore.settings = const Settings(persistenceEnabled: false);

  firestore.useFirestoreEmulator('10.0.2.2', 8080);

  final houseService = HouseService(firestore: firestore, auth: auth);

  debugPrint('FIREBASE TEST ORTAMI HAZIR');
  debugPrint('Proje: ${testApp.options.projectId}');

  runApp(
    UpdateTestApp(
      testResult: runHouseUpdateTests(auth, firestore, houseService),
    ),
  );
}

// ==================================================
// TEST YARDIMCI FONKSIYONLARI
// ==================================================

void verify(bool condition, String message) {
  if (!condition) {
    throw StateError(message);
  }
}

Future<void> expectPermissionDenied(Future<void> Function() action) async {
  try {
    await action();
  } on FirebaseException catch (error) {
    if (error.code == 'permission-denied') {
      debugPrint('[BEKLENEN] Yetkisiz islem engellendi.');
      return;
    }

    rethrow;
  }

  throw StateError('Yetkisiz isleme izin verildi!');
}

Future<void> expectServiceRejection(Future<void> Function() action) async {
  try {
    await action();
  } on HouseServiceException catch (error) {
    debugPrint('[BEKLENEN] Servis islemi reddetti: $error');
    return;
  } on FirebaseException catch (error) {
    if (error.code == 'permission-denied') {
      debugPrint('[BEKLENEN] Yetkisiz islem engellendi.');
      return;
    }

    rethrow;
  }

  throw StateError('Servis yetkisiz islemi engellemedi!');
}

Future<User> createTestUser({
  required FirebaseAuth auth,
  required FirebaseFirestore firestore,
  required String email,
  required String firstName,
  required String lastName,
  required List<int> availableDays,
}) async {
  await auth.signOut();

  final credential = await auth.createUserWithEmailAndPassword(
    email: email,
    password: testPassword,
  );

  final user = credential.user;

  if (user == null) {
    throw StateError('Test kullanicisi olusturulamadi.');
  }

  await firestore.collection('users').doc(user.uid).set({
    'uid': user.uid,
    'firstName': firstName,
    'lastName': lastName,
    'email': email,
    'availableDays': availableDays,
    'createdAt': FieldValue.serverTimestamp(),
  });

  return user;
}

Future<void> signInTestUser({
  required FirebaseAuth auth,
  required String email,
  required String expectedUid,
}) async {
  await auth.signOut();

  final credential = await auth.signInWithEmailAndPassword(
    email: email,
    password: testPassword,
  );

  verify(
    credential.user?.uid == expectedUid,
    'Yanlis test kullanicisi ile giris yapildi.',
  );
}

// ==================================================
// EV GUNCELLEME ENTEGRASYON TESTLERI
// ==================================================

Future<String> runHouseUpdateTests(
  FirebaseAuth auth,
  FirebaseFirestore firestore,
  HouseService houseService,
) async {
  var passedTests = 0;

  const totalTests = 6;

  debugPrint('====================================');
  debugPrint('EV GUNCELLEME ENTEGRASYON TESTLERI');
  debugPrint('====================================');

  try {
    // ----------------------------------------------
    // TEST ORTAMININ HAZIRLANMASI
    // ----------------------------------------------

    final uniqueId = DateTime.now().microsecondsSinceEpoch;

    final ownerEmail = 'update_owner_$uniqueId@example.com';

    final memberEmail = 'update_member_$uniqueId@example.com';

    final outsiderEmail = 'update_outsider_$uniqueId@example.com';

    final owner = await createTestUser(
      auth: auth,
      firestore: firestore,
      email: ownerEmail,
      firstName: 'Test',
      lastName: 'Yonetici',
      availableDays: [1, 3, 5],
    );

    final houseId = await houseService.createHouse(name: 'Guncelleme Test Evi');

    final initialHouse = await houseService.getHouse(houseId);

    if (initialHouse == null) {
      throw StateError('Test evi olusturulamadi.');
    }

    final inviteCode = initialHouse.inviteCode;

    final houseRef = firestore.collection('houses').doc(houseId);

    final ownerMemberRef = houseRef.collection('members').doc(owner.uid);

    debugPrint('[HAZIR] Test evi olusturuldu.');
    debugPrint('Ev ID: $houseId');
    debugPrint('Davet kodu: $inviteCode');

    final member = await createTestUser(
      auth: auth,
      firestore: firestore,
      email: memberEmail,
      firstName: 'Test',
      lastName: 'Uye',
      availableDays: [2, 4, 6],
    );

    final joinedHouseId = await houseService.joinHouse(inviteCode: inviteCode);

    verify(joinedHouseId == houseId, 'Test uyesi yanlis eve katildi.');

    final memberUserRef = firestore.collection('users').doc(member.uid);

    final memberRef = houseRef.collection('members').doc(member.uid);

    debugPrint('[HAZIR] Normal uye eve katildi.');

    // ----------------------------------------------
    // TEST 1 - YONETICI EV ADINI DEGISTIREBILIR
    // ----------------------------------------------

    await signInTestUser(auth: auth, email: ownerEmail, expectedUid: owner.uid);

    const updatedHouseName = 'Guncellenmis Test Evi';

    await houseService.updateHouseName(
      houseId: houseId,
      name: '  $updatedHouseName  ',
    );

    final updatedHouseSnapshot = await houseRef.get(
      const GetOptions(source: Source.server),
    );

    final updatedHouseData = updatedHouseSnapshot.data();

    if (updatedHouseData == null) {
      throw StateError('Guncellenen ev bulunamadi.');
    }

    verify(
      updatedHouseData['name'] == updatedHouseName,
      'Ev adi dogru guncellenmedi.',
    );

    verify(
      updatedHouseData['ownerId'] == owner.uid,
      'Ev yoneticisi bilgisi degisti.',
    );

    verify(
      updatedHouseData['inviteCode'] == inviteCode,
      'Ev davet kodu degisti.',
    );

    verify(
      updatedHouseData['updatedAt'] is Timestamp,
      'Guncelleme tarihi kaydedilmedi.',
    );

    final updatedHouse = await houseService.getHouse(houseId);

    verify(
      updatedHouse?.name == updatedHouseName,
      'HouseService guncel ev adini okuyamadi.',
    );

    passedTests++;

    debugPrint('[BASARILI 1/6] Yonetici ev adini guncelledi.');

    // ----------------------------------------------
    // TEST 2 - NORMAL UYE EV ADINI DEGISTIREMEZ
    // ----------------------------------------------

    await signInTestUser(
      auth: auth,
      email: memberEmail,
      expectedUid: member.uid,
    );

    // Servis seviyesinde yetki kontrolu.
    await expectServiceRejection(() async {
      await houseService.updateHouseName(
        houseId: houseId,
        name: 'Yetkisiz Ev Adi',
      );
    });

    // Dogrudan Firestore yazma denemesi.
    await expectPermissionDenied(() async {
      await houseRef.update({
        'name': 'Yetkisiz Firestore Degisikligi',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    final unchangedHouse = await houseRef.get(
      const GetOptions(source: Source.server),
    );

    verify(
      unchangedHouse.data()?['name'] == updatedHouseName,
      'Yetkisiz islem ev adini degistirdi.',
    );

    passedTests++;

    debugPrint('[BASARILI 2/6] Normal uye ev adini degistiremedi.');

    // ----------------------------------------------
    // TEST 3 - KENDI MUSAITLIGINI GUNCELLEME
    // ----------------------------------------------

    // Siralama ve tekrar eden gunleri de test ediyoruz.
    await houseService.updateAvailability(
      houseId: houseId,
      availableDays: [7, 2, 6, 2],
    );

    const expectedDays = [2, 6, 7];

    final updatedMemberSnapshot = await memberRef.get(
      const GetOptions(source: Source.server),
    );

    final updatedUserSnapshot = await memberUserRef.get(
      const GetOptions(source: Source.server),
    );

    final updatedMemberData = updatedMemberSnapshot.data();

    final updatedUserData = updatedUserSnapshot.data();

    if (updatedMemberData == null || updatedUserData == null) {
      throw StateError('Guncellenen musaitlik kayitlari bulunamadi.');
    }

    verify(
      listEquals(
        List<int>.from(updatedMemberData['availableDays']),
        expectedDays,
      ),
      'Uyelik musaitlik gunleri hatali.',
    );

    verify(
      listEquals(
        List<int>.from(updatedUserData['availableDays']),
        expectedDays,
      ),
      'Profil musaitlik gunleri hatali.',
    );

    verify(
      updatedUserData['houseId'] == houseId,
      'Kullanicinin ev bilgisi degisti.',
    );

    verify(updatedMemberData['role'] == 'member', 'Kullanicinin rolu degisti.');

    verify(
      updatedUserData['updatedAt'] is Timestamp,
      'Profil guncelleme tarihi bulunamadi.',
    );

    passedTests++;

    debugPrint('[BASARILI 3/6] Musaitlik bilgileri guncellendi.');

    debugPrint('Yeni musaitlik: $expectedDays');

    // ----------------------------------------------
    // TEST 4 - TUTARSIZ MUSAITLIK GUNCELLEMESI
    // ----------------------------------------------

    // Sadece profil bilgisini degistirme.
    await expectPermissionDenied(() async {
      await memberUserRef.update({
        'availableDays': [1],
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    // Sadece uyelik bilgisini degistirme.
    await expectPermissionDenied(() async {
      await memberRef.update({
        'availableDays': [3],
      });
    });

    final protectedUser = await memberUserRef.get(
      const GetOptions(source: Source.server),
    );

    final protectedMember = await memberRef.get(
      const GetOptions(source: Source.server),
    );

    verify(
      listEquals(
        List<int>.from(protectedUser.data()!['availableDays']),
        expectedDays,
      ),
      'Profil musaitlik bilgisi bozuldu.',
    );

    verify(
      listEquals(
        List<int>.from(protectedMember.data()!['availableDays']),
        expectedDays,
      ),
      'Uyelik musaitlik bilgisi bozuldu.',
    );

    passedTests++;

    debugPrint('[BASARILI 4/6] Tutarsiz guncellemeler engellendi.');

    // ----------------------------------------------
    // TEST 5 - BASKA UYENIN MUSAITLIGINI DEGISTIRME
    // ----------------------------------------------

    await expectPermissionDenied(() async {
      await ownerMemberRef.update({
        'availableDays': [7],
      });
    });

    final protectedOwner = await ownerMemberRef.get(
      const GetOptions(source: Source.server),
    );

    verify(
      listEquals(List<int>.from(protectedOwner.data()!['availableDays']), [
        1,
        3,
        5,
      ]),
      'Yoneticinin musaitlik bilgisi degistirildi.',
    );

    passedTests++;

    debugPrint('[BASARILI 5/6] Baska uyenin bilgileri korundu.');

    // ----------------------------------------------
    // TEST 6 - EV DISINDAKI KULLANICI
    // ----------------------------------------------

    final outsider = await createTestUser(
      auth: auth,
      firestore: firestore,
      email: outsiderEmail,
      firstName: 'Test',
      lastName: 'DisKullanici',
      availableDays: [1, 2],
    );

    verify(
      outsider.uid != owner.uid && outsider.uid != member.uid,
      'Dis kullanici kimligi hatali.',
    );

    final outsiderHouseId = await houseService.getCurrentHouseId();

    verify(outsiderHouseId == null, 'Dis kullanici zaten bir eve uye.');

    // Ev bilgilerini okuma denemesi.
    await expectPermissionDenied(() async {
      await houseRef.get(const GetOptions(source: Source.server));
    });

    // Uye listesini okuma denemesi.
    await expectPermissionDenied(() async {
      await houseRef
          .collection('members')
          .get(const GetOptions(source: Source.server));
    });

    // Ev adini degistirme denemesi.
    await expectPermissionDenied(() async {
      await houseRef.update({
        'name': 'Dis Kullanici Degisikligi',
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });

    // Son kontrolu yonetici hesabiyla yapiyoruz.
    await signInTestUser(auth: auth, email: ownerEmail, expectedUid: owner.uid);

    final finalHouse = await houseRef.get(
      const GetOptions(source: Source.server),
    );

    verify(
      finalHouse.data()?['name'] == updatedHouseName,
      'Yetkisiz kullanici ev adini degistirdi.',
    );

    passedTests++;

    debugPrint('[BASARILI 6/6] Ev disindaki kullanici engellendi.');

    // ----------------------------------------------
    // NIHAI TEST SONUCU
    // ----------------------------------------------

    debugPrint('====================================');
    debugPrint('$passedTests/$totalTests TEST BASARILI');
    debugPrint('EV GUNCELLEME ENTEGRASYONU BASARILI');
    debugPrint('Ev ID: $houseId');
    debugPrint('Ev adi: $updatedHouseName');
    debugPrint('Davet kodu: $inviteCode');
    debugPrint('Uyenin yeni musaitligi: $expectedDays');
    debugPrint('====================================');

    return '6/6 ev güncelleme testi başarılı!';
  } catch (error, stackTrace) {
    debugPrint('====================================');
    debugPrint('EV GUNCELLEME TESTI BASARISIZ');
    debugPrint('Basarili test: $passedTests/$totalTests');
    debugPrint('Hata: $error');
    debugPrint('$stackTrace');
    debugPrint('====================================');

    rethrow;
  }
}

// ==================================================
// TEST SONUC EKRANI
// ==================================================

class UpdateTestApp extends StatelessWidget {
  final Future<String> testResult;

  const UpdateTestApp({super.key, required this.testResult});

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
                    Text('Ev güncelleme testleri çalışıyor...'),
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
                      const Text('Ev güncelleme testi başarısız.'),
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
              child: SingleChildScrollView(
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
                    const Text('Ev adı güncellendi'),
                    const Text('Yetkisiz isim değişikliği engellendi'),
                    const Text('Müsaitlik bilgileri güncellendi'),
                    const Text('Tutarsız güncelleme engellendi'),
                    const Text('Diğer üyelerin bilgileri korundu'),
                    const Text('Ev dışındaki kullanıcı engellendi'),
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

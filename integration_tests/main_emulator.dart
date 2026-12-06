import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:fridgemate/services/house_service.dart';
import 'package:fridgemate/core/utils/invite_code_generator.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (!kDebugMode) {
    throw StateError(
      'Emulator uygulamasi yalnizca debug modunda calistirilabilir.',
    );
  }

  // 1. Bagimsiz Firebase test uygulamasi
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

  // 2. Authentication Emulator
  final auth = FirebaseAuth.instanceFor(app: testApp);

  await auth.useAuthEmulator('10.0.2.2', 9099);

  // 3. Firestore Emulator
  final firestore = FirebaseFirestore.instanceFor(app: testApp);

  firestore.settings = const Settings(persistenceEnabled: false);

  firestore.useFirestoreEmulator('10.0.2.2', 8080);

  // 4. Gercek HouseService, yerel Firebase ile kullanilir.
  final houseService = HouseService(firestore: firestore, auth: auth);

  debugPrint('FIREBASE TEST ORTAMI HAZIR');
  debugPrint('Proje: ${testApp.options.projectId}');

  runApp(
    EmulatorTestApp(
      testResult: runHouseCreationTest(auth, firestore, houseService),
    ),
  );
}

// ==================================================
// TEST YARDIMCI FONKSIYONU
// ==================================================

void verify(bool condition, String message) {
  if (!condition) {
    throw StateError(message);
  }
}

// ==================================================
// EV OLUSTURMA ENTEGRASYON TESTLERI
// ==================================================

Future<String> runHouseCreationTest(
  FirebaseAuth auth,
  FirebaseFirestore firestore,
  HouseService houseService,
) async {
  debugPrint('====================================');
  debugPrint('EV OLUSTURMA ENTEGRASYON TESTI');
  debugPrint('====================================');

  var passedTests = 0;

  try {
    // ----------------------------------------------
    // TEST KULLANICISININ HAZIRLANMASI
    // ----------------------------------------------

    await auth.signOut();

    final uniqueId = DateTime.now().microsecondsSinceEpoch;

    final email = 'owner_$uniqueId@example.com';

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
      'lastName': 'Yonetici',
      'email': email,
      'availableDays': [1, 3, 5],
      'createdAt': FieldValue.serverTimestamp(),
    });

    debugPrint('[HAZIR] Test yoneticisi olusturuldu.');
    debugPrint('UID: ${user.uid}');
    debugPrint('Email: $email');

    // ----------------------------------------------
    // TEST 1 - EV OLUSTURMA
    // ----------------------------------------------

    final houseId = await houseService.createHouse(
      name: '  Entegrasyon Test Evi  ',
    );

    verify(houseId.isNotEmpty, 'Ev kimligi olusturulamadi.');

    passedTests++;

    debugPrint('[BASARILI 1/5] Ev olusturuldu.');
    debugPrint('Ev ID: $houseId');

    // ----------------------------------------------
    // TEST 2 - EV BELGESININ DOGRULANMASI
    // ----------------------------------------------

    final houseRef = firestore.collection('houses').doc(houseId);

    final houseSnapshot = await houseRef.get(
      const GetOptions(source: Source.server),
    );

    final houseData = houseSnapshot.data();

    verify(houseSnapshot.exists && houseData != null, 'Ev belgesi bulunamadi.');

    final inviteCode = houseData!['inviteCode'] as String;

    verify(
      houseData['name'] == 'Entegrasyon Test Evi',
      'Ev adi dogru kaydedilmedi.',
    );

    verify(
      houseData['ownerId'] == user.uid,
      'Ev yoneticisinin kimligi hatali.',
    );

    verify(InviteCodeGenerator.isValid(inviteCode), 'Davet kodu gecersiz.');

    verify(
      houseData['createdAt'] is Timestamp &&
          houseData['updatedAt'] is Timestamp,
      'Ev zaman bilgileri hatali.',
    );

    // HouseService okuma metodu da kontrol edilir.
    final house = await houseService.getHouse(houseId);

    verify(
      house != null &&
          house.id == houseId &&
          house.name == 'Entegrasyon Test Evi' &&
          house.ownerId == user.uid &&
          house.inviteCode == inviteCode,
      'HouseService ev bilgilerini dogru okuyamadi.',
    );

    passedTests++;

    debugPrint('[BASARILI 2/5] Ev bilgileri dogrulandi.');

    debugPrint('Davet kodu: $inviteCode');

    // ----------------------------------------------
    // TEST 3 - YONETICI UYELIGININ DOGRULANMASI
    // ----------------------------------------------

    final memberSnapshot = await houseRef
        .collection('members')
        .doc(user.uid)
        .get(const GetOptions(source: Source.server));

    final memberData = memberSnapshot.data();

    verify(
      memberSnapshot.exists && memberData != null,
      'Yonetici uyelik belgesi bulunamadi.',
    );

    verify(
      memberData!['role'] == 'owner',
      'Kullaniciya yonetici rolu verilmedi.',
    );

    verify(
      memberData['displayName'] == 'Test Yonetici',
      'Yonetici adi hatali.',
    );

    verify(
      listEquals(List<int>.from(memberData['availableDays']), [1, 3, 5]),
      'Musaitlik gunleri uyelik belgesine aktarilmadi.',
    );

    verify(memberData['joinedAt'] is Timestamp, 'Uyelik tarihi hatali.');

    verify(
      memberData['joinCode'] == inviteCode,
      'Uyelik davet kodu eslesmiyor.',
    );

    passedTests++;

    debugPrint('[BASARILI 3/5] Yonetici uyeligi dogrulandi.');

    // ----------------------------------------------
    // TEST 4 - DAVET KODU BELGESI
    // ----------------------------------------------

    final inviteSnapshot = await firestore
        .collection('houseInvites')
        .doc(inviteCode)
        .get(const GetOptions(source: Source.server));

    final inviteData = inviteSnapshot.data();

    verify(
      inviteSnapshot.exists && inviteData != null,
      'Davet kodu belgesi bulunamadi.',
    );

    verify(
      inviteData!['houseId'] == houseId,
      'Davet kodu yanlis eve baglanmis.',
    );

    verify(
      inviteData['createdAt'] is Timestamp,
      'Davet kodu olusturma tarihi hatali.',
    );

    passedTests++;

    debugPrint('[BASARILI 4/5] Davet kodu dogrulandi.');

    // ----------------------------------------------
    // TEST 5 - KULLANICI PROFILININ DOGRULANMASI
    // ----------------------------------------------

    final userSnapshot = await userRef.get(
      const GetOptions(source: Source.server),
    );

    final userData = userSnapshot.data();

    verify(userData != null, 'Kullanici profili bulunamadi.');

    verify(
      userData!['houseId'] == houseId,
      'Kullanici profiline ev kimligi eklenmedi.',
    );

    verify(
      userData['firstName'] == 'Test' &&
          userData['lastName'] == 'Yonetici' &&
          userData['uid'] == user.uid &&
          userData['email'] == email,
      'Mevcut profil bilgileri degisti.',
    );

    verify(
      listEquals(List<int>.from(userData['availableDays']), [1, 3, 5]),
      'Kullanici musaitlik bilgileri degisti.',
    );

    verify(
      userData['createdAt'] is Timestamp && userData['updatedAt'] is Timestamp,
      'Profil zaman bilgileri hatali.',
    );

    final currentHouseId = await houseService.getCurrentHouseId();

    verify(
      currentHouseId == houseId,
      'HouseService mevcut ev kimligini okuyamadi.',
    );

    passedTests++;

    debugPrint('[BASARILI 5/5] Kullanici profili dogrulandi.');

    // ----------------------------------------------
    // NIHAI TEST SONUCU
    // ----------------------------------------------

    debugPrint('====================================');
    debugPrint('$passedTests/5 TEST BASARILI');
    debugPrint('EV OLUSTURMA ENTEGRASYONU BASARILI');
    debugPrint('Ev ID: $houseId');
    debugPrint('Davet kodu: $inviteCode');
    debugPrint('====================================');

    return '5/5 ev oluşturma testi başarılı!';
  } catch (error, stackTrace) {
    debugPrint('====================================');
    debugPrint('EV OLUSTURMA TESTI BASARISIZ');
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

class EmulatorTestApp extends StatelessWidget {
  final Future<String> testResult;

  const EmulatorTestApp({super.key, required this.testResult});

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
                    Text('Ev oluşturma test ediliyor...'),
                  ],
                ),
              );
            }

            if (snapshot.hasError) {
              return Center(
                child: Padding(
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
                      const Text('Ev oluşturma testi başarısız.'),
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
                    const Text('Ev oluşturuldu'),
                    const Text('Ev bilgileri doğrulandı'),
                    const Text('Yönetici üyeliği doğrulandı'),
                    const Text('Davet kodu doğrulandı'),
                    const Text('Kullanıcı profili doğrulandı'),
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

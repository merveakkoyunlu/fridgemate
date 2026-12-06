import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'package:fridgemate/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Yalnizca debug modunda calistirilabilir.
  if (!kDebugMode) {
    throw StateError('Bu uygulama yalnizca debug modunda calistirilabilir.');
  }

  // Yalnizca Android test ortami icin.
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
    throw StateError('Bu test Android emulatoru icin hazirlanmistir.');
  }

  // Varsayilan Firebase uygulamasini baslat.
  // Android debug google-services.json kullanilir.
  final testApp = await Firebase.initializeApp();

  // Ortak Firebase projesine baglanmayi engelle.
  if (testApp.options.projectId != 'demo-fridgemate' ||
      testApp.options.appId != '1:1234567890:android:1234567890abcdef') {
    throw StateError('GUVENLIK HATASI: Yanlis Firebase yapilandirmasi!');
  }

  // Authentication Emulator.
  final auth = FirebaseAuth.instance;

  await auth.useAuthEmulator('10.0.2.2', 9099);

  // Firestore Emulator.
  final firestore = FirebaseFirestore.instance;

  firestore.settings = const Settings(persistenceEnabled: false);

  firestore.useFirestoreEmulator('10.0.2.2', 8080);

  debugPrint('====================================');
  debugPrint('FRIDGEMATE YEREL TEST ORTAMI');
  debugPrint('Firebase projesi: ${testApp.options.projectId}');
  debugPrint('Authentication: 10.0.2.2:9099');
  debugPrint('Firestore: 10.0.2.2:8080');
  debugPrint('NORMAL UYGULAMA BASLATILIYOR');
  debugPrint('====================================');

  // Gercek FridgeMate ekranlarini ac.
  runApp(const FridgeMateApp());
}

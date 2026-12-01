import 'package:material_ui/material_ui.dart';
import 'package:firebase_core/firebase_core.dart';

import 'app.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  debugPrint('Firebase baslatildi: ${Firebase.app().options.projectId}');

  runApp(const FridgeMateApp());
}

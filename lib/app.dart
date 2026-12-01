import 'package:material_ui/material_ui.dart';

import 'screens/home/home_screen.dart';

class FridgeMateApp extends StatelessWidget {
  const FridgeMateApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(
      title: 'FridgeMate',
      debugShowCheckedModeBanner: false,
      home: HomeScreen(),
    );
  }
}

import 'package:material_ui/material_ui.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('FridgeMate'), centerTitle: true),
      body: const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.home_outlined, size: 80, color: Colors.teal),
            SizedBox(height: 20),
            Text(
              'FridgeMate',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8),
            Text('Akıllı Ortak Ev Yönetimi', style: TextStyle(fontSize: 16)),
            SizedBox(height: 24),
            Text('Altyapı başarıyla hazırlandı.'),
          ],
        ),
      ),
    );
  }
}

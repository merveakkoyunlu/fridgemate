
import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'services/auth_service.dart';
import 'services/user_service.dart';

import 'screens/auth/login_screen.dart';
import 'screens/auth/complete_profile_screen.dart';
import 'screens/home/home_screen.dart';

class FridgeMateApp extends StatelessWidget {
  const FridgeMateApp({super.key});

  static final AuthService _authService = AuthService();

  static final Stream<User?> _authStream =
      _authService.authStateChanges;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FridgeMate',
      debugShowCheckedModeBanner: false,

      // Kullanıcının oturum durumunu kontrol et
      home: StreamBuilder<User?>(
        stream: _authStream,

        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Scaffold(
              body: Center(
                child: Text('Bir bağlantı hatası oluştu.'),
              ),
            );
          }

          if (snapshot.connectionState ==
              ConnectionState.waiting) {
            return const Scaffold(
              body: Center(
                child: CircularProgressIndicator(),
              ),
            );
          }

          final user = snapshot.data;

          // Oturum yoksa giriş ekranı
          if (user == null) {
            return const LoginScreen();
          }

          // Oturum varsa profil kontrolü
          return ProfileGate(
            key: ValueKey(user.uid),
            user: user,
          );
        },
      ),
    );
  }
}

// Firestore profil kontrolü
class ProfileGate extends StatefulWidget {
  final User user;

  const ProfileGate({
    super.key,
    required this.user,
  });

  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  final UserService _userService = UserService();

  late Stream<bool> _profileStream;

  @override
  void initState() {
    super.initState();

    _profileStream =
        _userService.watchUserProfile(widget.user.uid);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: _profileStream,

      builder: (context, snapshot) {
        // Firestore bağlantı veya erişim hatası
        if (snapshot.hasError) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Profil bilgileri alınamadı.',
                  ),

                  TextButton(
                    onPressed: () {
                      setState(() {
                        _profileStream = _userService
                            .watchUserProfile(widget.user.uid);
                      });
                    },
                    child: const Text('Tekrar Dene'),
                  ),

                  TextButton(
                    onPressed: () async {
                      await AuthService().logout();
                    },
                    child: const Text('Çıkış Yap'),
                  ),
                ],
              ),
            ),
          );
        }

        // Profil kontrolü devam ediyor
        if (snapshot.connectionState ==
            ConnectionState.waiting) {
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),

                  const SizedBox(height: 16),

                  const Text('Profil kontrol ediliyor...'),

                  TextButton(
                    onPressed: () async {
                      await AuthService().logout();
                    },
                    child: const Text('Çıkış Yap'),
                  ),
                ],
              ),
            ),
          );
        }

        // Profil varsa ana sayfaya geç
        if (snapshot.data == true) {
          return const HomeScreen();
        }

        // Profil yoksa profil tamamlama ekranına geç
        return CompleteProfileScreen(
          user: widget.user,
        );
      },
    );
  }
}

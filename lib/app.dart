import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'core/theme/app_theme.dart';

import 'services/auth_service.dart';
import 'services/user_service.dart';

import 'screens/auth/login_screen.dart';
import 'screens/auth/complete_profile_screen.dart';
import 'screens/home/main_screen.dart';

import 'widgets/app_button.dart';
import 'widgets/loading_view.dart';
import 'widgets/error_view.dart';

class FridgeMateApp extends StatelessWidget {
  final Stream<User?>? authStream;

  const FridgeMateApp({super.key, this.authStream});

  static final AuthService _authService = AuthService();

  static final Stream<User?> _authStream = _authService.authStateChanges;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FridgeMate',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      themeMode: ThemeMode.light,

      // Kullanicinin oturum durumunu kontrol et
      home: StreamBuilder<User?>(
        stream: authStream ?? _authStream,

        builder: (context, snapshot) {
          // Oturum kontrolu hatasi
          if (snapshot.hasError) {
            return const Scaffold(
              body: SafeArea(
                child: ErrorView(
                  title: 'Bir bağlantı hatası oluştu.',
                  message: 'Oturum bilgileri alınamadı. Lütfen uygulamayı yeniden açın.',
                ),
              ),
            );
          }

          // Oturum kontrolu devam ediyor
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Scaffold(
              body: SafeArea(
                child: LoadingView(
                  message: 'Oturum kontrol ediliyor...',
                  description: 'Kullanıcı bilgileriniz kontrol ediliyor.',
                ),
              ),
            );
          }

          final user = snapshot.data;

          // Oturum yoksa giris ekrani
          if (user == null) {
            return const LoginScreen();
          }

          // Oturum varsa profil kontrolu
          return ProfileGate(key: ValueKey(user.uid), user: user);
        },
      ),
    );
  }
}

// Firestore profil kontrolu
class ProfileGate extends StatefulWidget {
  final User user;

  const ProfileGate({super.key, required this.user});

  @override
  State<ProfileGate> createState() => _ProfileGateState();
}

class _ProfileGateState extends State<ProfileGate> {
  final UserService _userService = UserService();

  late Stream<bool> _profileStream;

  @override
  void initState() {
    super.initState();

    _profileStream = _userService.watchUserProfile(widget.user.uid);
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<bool>(
      stream: _profileStream,

      builder: (context, snapshot) {
        // Firestore baglanti veya erisim hatasi
        if (snapshot.hasError) {
          return Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: ErrorView(
                      title: 'Profil bilgileri alınamadı.',
                      message: 'Profiliniz yüklenirken bir sorun oluştu.',
                      icon: Icons.person_outline,

                      onRetry: () {
                        setState(() {
                          _profileStream = _userService.watchUserProfile(
                            widget.user.uid,
                          );
                        });
                      },
                    ),
                  ),

                  // Oturumu kapatma butonu
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: AppButton(
                      text: 'Çıkış Yap',
                      icon: Icons.logout,
                      type: AppButtonType.text,

                      onPressed: () async {
                        await AuthService().logout();
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // Profil kontrolu devam ediyor
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  const Expanded(
                    child: LoadingView(
                      message: 'Profil kontrol ediliyor...',
                      description: 'Profil bilgileriniz getiriliyor.',
                    ),
                  ),

                  // Oturumu kapatma butonu
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: AppButton(
                      text: 'Çıkış Yap',
                      icon: Icons.logout,
                      type: AppButtonType.text,

                      onPressed: () async {
                        await AuthService().logout();
                      },
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // Profil varsa ana navigasyon ekranina gec
        if (snapshot.data == true) {
          return const MainScreen();
        }

        // Profil yoksa profil tamamlama ekranina gec
        return CompleteProfileScreen(user: widget.user);
      },
    );
  }
}

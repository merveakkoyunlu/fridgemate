import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';
import 'register_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthService _authService = AuthService();

  final _formKey = GlobalKey<FormState>();

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;

  // Sifrenin gizlilik durumunu tutar
  bool _obscurePassword = true;

  // Kullanici giris islemi
  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      await _authService.login(
        email: _emailController.text,
        password: _passwordController.text,
      ).timeout(
        const Duration(seconds: 15),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Giriş başarılı!')));
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message = 'Giriş yapılamadı.';

      if (e.code == 'user-not-found' ||
          e.code == 'wrong-password' ||
          e.code == 'invalid-credential') {
        message = 'E-posta veya şifre hatalı.';
      } else if (e.code == 'invalid-email') {
        message = 'Geçerli bir e-posta girin.';
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Bir hata oluştu.')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  // Sifre sifirlama islemi
  Future<void> _resetPassword() async {
    final email = _emailController.text.trim();

    if (email.isEmpty || !email.contains('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Geçerli bir e-posta adresi girin.')),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      await _authService.resetPassword(email: email);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'E-posta adresiniz kayıtlıysa şifre sıfırlama bağlantısı gönderildi.',
          ),
        ),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message = 'Şifre sıfırlama işlemi başarısız.';

      if (e.code == 'invalid-email') {
        message = 'Geçerli bir e-posta girin.';
      } else if (e.code == 'network-request-failed') {
        message = 'İnternet bağlantınızı kontrol edin.';
      } else if (e.code == 'user-not-found') {
        message = 'E-posta adresiniz kayıtlıysa şifre sıfırlama bağlantısı gönderildi.';
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Bir hata oluştu.')));
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('FridgeMate'), centerTitle: true),

      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: Form(
              key: _formKey,

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // FridgeMate simgesi
                  Center(
                    child: Container(
                      width: 120,
                      height: 120,
                      decoration: const BoxDecoration(
                        color: AppColors.lightLavender,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.kitchen,
                        size: 64,
                        color: AppColors.primary,
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Karsilama basligi
                  Text(
                    'Tekrar Hoş Geldin!',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium,
                  ),

                  const SizedBox(height: 8),

                  // Karsilama aciklamasi
                  Text(
                    'Birlikte yaşam, daha kolay.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),

                  const SizedBox(height: 32),

                  // Ortak e-posta giris alani
                  AppTextField(
                    controller: _emailController,
                    label: 'E-posta',
                    prefixIcon: Icons.email_outlined,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    enabled: !_isLoading,

                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'E-posta adresinizi girin.';
                      }

                      if (!value.contains('@')) {
                        return 'Geçerli bir e-posta girin.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Ortak sifre giris alani
                  AppTextField(
                    controller: _passwordController,
                    label: 'Şifre',
                    prefixIcon: Icons.lock_outline,
                    obscureText: _obscurePassword,
                    enabled: !_isLoading,
                    textInputAction: TextInputAction.done,

                    // Sifre gosterme ve gizleme butonu
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),

                      tooltip: _obscurePassword
                          ? 'Şifreyi Göster'
                          : 'Şifreyi Gizle',

                      onPressed: _isLoading
                          ? null
                          : () {
                              setState(() {
                                _obscurePassword = !_obscurePassword;
                              });
                            },
                    ),

                    validator: (value) {
                      if (value == null || value.isEmpty) {
                        return 'Şifrenizi girin.';
                      }

                      return null;
                    },
                  ),

                  // Sifremi unuttum butonu
                  Align(
                    alignment: Alignment.centerRight,
                    child: AppButton(
                      text: 'Şifremi Unuttum',
                      type: AppButtonType.text,
                      isFullWidth: false,
                      onPressed: _isLoading ? null : _resetPassword,
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Ortak giris butonu
                  AppButton(
                    text: 'Giriş Yap',
                    onPressed: _login,
                    isLoading: _isLoading,
                  ),

                  const SizedBox(height: 16),

                  // Kayit sayfasina gecis
                  AppButton(
                    text: 'Hesabın yok mu? Kayıt Ol',
                    type: AppButtonType.text,

                    onPressed: _isLoading
                        ? null
                        : () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (context) => const RegisterScreen(),
                              ),
                            );
                          },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';
import '../../services/user_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final AuthService _authService = AuthService();
  final UserService _userService = UserService();

  final _formKey = GlobalKey<FormState>();

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isLoading = false;

  // Sifre gorunurluk degiskenleri
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  User? _registeredUser;

  // Kullanici kayit islemi
  Future<void> _register() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;

    setState(() {
      _isLoading = true;
    });

    try {
      // Hesap daha once olusturulmadiysa olustur
      if (_registeredUser == null) {
        final credential = await _authService.register(
          email: email,
          password: password,
        );

        _registeredUser = credential.user;
      }

      final user = _registeredUser;

      if (user == null) {
        throw StateError('Kullanıcı bilgisi alınamadı.');
      }

      // Kullanici profilini Firestore'a kaydet
      await _userService.createUserProfile(
        uid: user.uid,
        firstName: firstName,
        lastName: lastName,
        email: user.email ?? email,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Hesabınız başarıyla oluşturuldu!')),
      );

      if (ModalRoute.of(context)?.isCurrent == true) {
        Navigator.pop(context);
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message = 'Kayıt sırasında bir hata oluştu.';

      if (e.code == 'email-already-in-use') {
        message = 'Bu e-posta adresi zaten kayıtlı.';
      } else if (e.code == 'weak-password') {
        message = 'Şifreniz yeterince güçlü değil.';
      } else if (e.code == 'invalid-email') {
        message = 'Geçerli bir e-posta adresi girin.';
      } else if (e.code == 'network-request-failed') {
        message = 'İnternet bağlantınızı kontrol edin.';
      }

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (e) {
      if (!mounted) return;

      final message = _registeredUser != null
          ? 'Hesabınız oluşturuldu ancak profil kaydedilemedi. Tekrar deneyin.'
          : 'Beklenmeyen bir hata oluştu.';

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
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
    _firstNameController.dispose();
    _lastNameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return PopScope(
      canPop: !_isLoading,

      child: Scaffold(
        appBar: AppBar(
          title: const Text('FridgeMate - Kayıt'),
          centerTitle: true,
        ),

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
                        width: 100,
                        height: 100,
                        decoration: const BoxDecoration(
                          color: AppColors.lightLavender,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.kitchen,
                          size: 54,
                          color: AppColors.primary,
                        ),
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Karsilama basligi
                    Text(
                      'Aramıza Katıl!',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.headlineMedium,
                    ),

                    const SizedBox(height: 8),

                    // Karsilama aciklamasi
                    Text(
                      'Daha düzenli bir ortak yaşam için ilk adımı at.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.textSecondary,
                      ),
                    ),

                    const SizedBox(height: 28),

                    // Ortak ad alani
                    AppTextField(
                      controller: _firstNameController,
                      label: 'Ad',
                      prefixIcon: Icons.person_outline,
                      enabled: !_isLoading,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,

                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Adınızı girin.';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Ortak soyad alani
                    AppTextField(
                      controller: _lastNameController,
                      label: 'Soyad',
                      prefixIcon: Icons.person_outline,
                      enabled: !_isLoading,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,

                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Soyadınızı girin.';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Ortak e-posta alani
                    AppTextField(
                      controller: _emailController,
                      label: 'E-posta',
                      prefixIcon: Icons.email_outlined,
                      enabled: !_isLoading && _registeredUser == null,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,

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

                    // Ortak sifre alani
                    AppTextField(
                      controller: _passwordController,
                      label: 'Şifre',
                      prefixIcon: Icons.lock_outline,
                      enabled: !_isLoading && _registeredUser == null,
                      obscureText: _obscurePassword,
                      textInputAction: TextInputAction.next,

                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscurePassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),

                        tooltip: _obscurePassword
                            ? 'Şifreyi Göster'
                            : 'Şifreyi Gizle',

                        onPressed: _isLoading || _registeredUser != null
                            ? null
                            : () {
                                setState(() {
                                  _obscurePassword = !_obscurePassword;
                                });
                              },
                      ),

                      validator: (value) {
                        if (value == null || value.length < 6) {
                          return 'Şifre en az 6 karakter olmalı.';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 16),

                    // Ortak sifre tekrar alani
                    AppTextField(
                      controller: _confirmPasswordController,
                      label: 'Şifreyi Tekrar Girin',
                      prefixIcon: Icons.lock_outline,
                      enabled: !_isLoading && _registeredUser == null,
                      obscureText: _obscureConfirmPassword,
                      textInputAction: TextInputAction.done,

                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),

                        tooltip: _obscureConfirmPassword
                            ? 'Şifreyi Göster'
                            : 'Şifreyi Gizle',

                        onPressed: _isLoading || _registeredUser != null
                            ? null
                            : () {
                                setState(() {
                                  _obscureConfirmPassword =
                                      !_obscureConfirmPassword;
                                });
                              },
                      ),

                      validator: (value) {
                        if (value != _passwordController.text) {
                          return 'Şifreler eşleşmiyor.';
                        }

                        return null;
                      },
                    ),

                    const SizedBox(height: 24),

                    // Ortak kayit butonu
                    AppButton(
                      text: _registeredUser == null
                          ? 'Kayıt Ol'
                          : 'Profili Tekrar Kaydet',
                      onPressed: _register,
                      isLoading: _isLoading,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

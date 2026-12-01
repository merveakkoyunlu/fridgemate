
import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/auth_service.dart';
import '../../services/user_service.dart';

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

  // YENİ: Şifre görünürlük değişkenleri
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;

  User? _registeredUser;

  // Kullanıcı kayıt işlemi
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
      // Hesap daha önce oluşturulmadıysa oluştur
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

      // Kullanıcı profilini Firestore'a kaydet
      await _userService.createUserProfile(
        uid: user.uid,
        firstName: firstName,
        lastName: lastName,
        email: user.email ?? email,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hesabınız başarıyla oluşturuldu!'),
        ),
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

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );

    } catch (e) {
      if (!mounted) return;

      final message = _registeredUser != null
          ? 'Hesabınız oluşturuldu ancak profil kaydedilemedi. Tekrar deneyin.'
          : 'Beklenmeyen bir hata oluştu.';

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );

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
    return PopScope(
      canPop: !_isLoading,

      child: Scaffold(
        appBar: AppBar(
          title: const Text('FridgeMate - Kayıt'),
          centerTitle: true,
        ),

        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),

            child: Form(
              key: _formKey,

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,

                children: [
                  const Icon(
                    Icons.kitchen,
                    size: 80,
                    color: Colors.teal,
                  ),

                  const SizedBox(height: 20),

                  const Text(
                    'Aramıza Katıl!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 30),

                  // Ad alanı
                  TextFormField(
                    controller: _firstNameController,
                    enabled: !_isLoading,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Ad',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Adınızı girin.';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Soyad alanı
                  TextFormField(
                    controller: _lastNameController,
                    enabled: !_isLoading,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Soyad',
                      prefixIcon: Icon(Icons.person_outline),
                      border: OutlineInputBorder(),
                    ),
                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Soyadınızı girin.';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // E-posta alanı
                  TextFormField(
                    controller: _emailController,
                    enabled: !_isLoading && _registeredUser == null,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'E-posta',
                      prefixIcon: Icon(Icons.email_outlined),
                      border: OutlineInputBorder(),
                    ),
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

                  // Şifre alanı
                  TextFormField(
                    controller: _passwordController,
                    enabled: !_isLoading && _registeredUser == null,

                    // YENİ: Şifre görünürlüğü
                    obscureText: _obscurePassword,

                    decoration: InputDecoration(
                      labelText: 'Şifre',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),

                      // YENİ: Şifre gösterme/gizleme butonu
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
                            _obscurePassword =
                            !_obscurePassword;
                          });
                        },
                      ),
                    ),

                    validator: (value) {
                      if (value == null || value.length < 6) {
                        return 'Şifre en az 6 karakter olmalı.';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 16),

                  // Şifre tekrar alanı
                  TextFormField(
                    controller: _confirmPasswordController,
                    enabled: !_isLoading && _registeredUser == null,

                    // YENİ: Şifre tekrar görünürlüğü
                    obscureText: _obscureConfirmPassword,

                    decoration: InputDecoration(
                      labelText: 'Şifreyi Tekrar Girin',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: const OutlineInputBorder(),

                      // YENİ: İkinci gösterme/gizleme butonu
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscureConfirmPassword
                              ? Icons.visibility_off
                              : Icons.visibility,
                        ),

                        tooltip: _obscureConfirmPassword
                            ? 'Şifreyi Göster'
                            : 'Şifreyi Gizle',

                        onPressed: _isLoading
                            ? null
                            : () {
                          setState(() {
                            _obscureConfirmPassword =
                            !_obscureConfirmPassword;
                          });
                        },
                      ),
                    ),

                    validator: (value) {
                      if (value != _passwordController.text) {
                        return 'Şifreler eşleşmiyor.';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: 24),

                  // Kayıt butonu
                  ElevatedButton(
                    onPressed: _isLoading ? null : _register,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        vertical: 16,
                      ),
                    ),

                    child: _isLoading
                        ? const CircularProgressIndicator()
                        : Text(
                      _registeredUser == null
                          ? 'Kayıt Ol'
                          : 'Profili Tekrar Kaydet',
                    ),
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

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
        resizeToAvoidBottomInset: true,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.lightLavender,
                AppColors.softLavender,
                AppColors.lightBlue,
              ],
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const IgnorePointer(
                child: CustomPaint(painter: _RegisterBackgroundPainter()),
              ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 16,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 440),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Stack(
                            alignment: Alignment.topCenter,
                            children: [
                              const Center(
                                child: CustomPaint(
                                  size: Size(68, 68),
                                  painter: _RegisterLogoPainter(),
                                ),
                              ),
                              if (!_isLoading)
                                const Align(
                                  alignment: Alignment.topLeft,
                                  child: BackButton(
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                            ],
                          ),

                          const SizedBox(height: 8),

                          const Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: 'Fridge',
                                  style: TextStyle(color: Color(0xFF29106A)),
                                ),
                                TextSpan(
                                  text: 'Mate',
                                  style: TextStyle(color: Color(0xFF7856DE)),
                                ),
                              ],
                            ),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                            ),
                          ),

                          const SizedBox(height: 22),

                          Container(
                            padding: const EdgeInsets.fromLTRB(18, 20, 18, 14),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF9F8FC),
                              borderRadius: BorderRadius.circular(28),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x2055449C),
                                  blurRadius: 28,
                                  offset: Offset(0, 10),
                                ),
                              ],
                            ),
                            child: Form(
                              key: _formKey,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    'Kayıt Ol',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.headlineMedium
                                        ?.copyWith(
                                          fontSize: 26,
                                          fontWeight: FontWeight.w800,
                                          color: const Color(0xFF29106A),
                                        ),
                                  ),

                                  const SizedBox(height: 8),

                                  Text(
                                    'Daha düzenli bir ortak yaşam için ilk adımı at.',
                                    textAlign: TextAlign.center,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: AppColors.textSecondary,
                                      height: 1.4,
                                    ),
                                  ),

                                  const SizedBox(height: 18),

                                  AppTextField(
                                    controller: _firstNameController,
                                    label: 'Ad',
                                    prefixIcon: Icons.person_outline,
                                    enabled: !_isLoading,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    textInputAction: TextInputAction.next,
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Adınızı girin.';
                                      }

                                      return null;
                                    },
                                  ),

                                  const SizedBox(height: 10),

                                  AppTextField(
                                    controller: _lastNameController,
                                    label: 'Soyad',
                                    prefixIcon: Icons.person_outline,
                                    enabled: !_isLoading,
                                    textCapitalization:
                                        TextCapitalization.words,
                                    textInputAction: TextInputAction.next,
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'Soyadınızı girin.';
                                      }

                                      return null;
                                    },
                                  ),

                                  const SizedBox(height: 10),

                                  AppTextField(
                                    controller: _emailController,
                                    label: 'E-posta',
                                    prefixIcon: Icons.email_outlined,
                                    enabled:
                                        !_isLoading && _registeredUser == null,
                                    keyboardType: TextInputType.emailAddress,
                                    textInputAction: TextInputAction.next,
                                    validator: (value) {
                                      if (value == null ||
                                          value.trim().isEmpty) {
                                        return 'E-posta adresinizi girin.';
                                      }

                                      if (!value.contains('@')) {
                                        return 'Geçerli bir e-posta girin.';
                                      }

                                      return null;
                                    },
                                  ),

                                  const SizedBox(height: 10),

                                  AppTextField(
                                    controller: _passwordController,
                                    label: 'Şifre',
                                    prefixIcon: Icons.lock_outline,
                                    enabled:
                                        !_isLoading && _registeredUser == null,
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
                                      onPressed:
                                          _isLoading || _registeredUser != null
                                          ? null
                                          : () {
                                              setState(() {
                                                _obscurePassword =
                                                    !_obscurePassword;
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

                                  const SizedBox(height: 10),

                                  AppTextField(
                                    controller: _confirmPasswordController,
                                    label: 'Şifreyi Tekrar Girin',
                                    prefixIcon: Icons.lock_outline,
                                    enabled:
                                        !_isLoading && _registeredUser == null,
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
                                      onPressed:
                                          _isLoading || _registeredUser != null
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

                                  const SizedBox(height: 18),

                                  Container(
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(16),
                                      gradient: LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: _isLoading
                                            ? const [
                                                AppColors.softLavender,
                                                AppColors.lightLavender,
                                              ]
                                            : const [
                                                Color(0xFF8271D3),
                                                Color(0xFF5B43B3),
                                              ],
                                      ),
                                      boxShadow: const [
                                        BoxShadow(
                                          color: Color(0x245B43B3),
                                          blurRadius: 12,
                                          offset: Offset(0, 5),
                                        ),
                                      ],
                                    ),
                                    child: Theme(
                                      data: theme.copyWith(
                                        elevatedButtonTheme:
                                            ElevatedButtonThemeData(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    Colors.transparent,
                                                disabledBackgroundColor:
                                                    Colors.transparent,
                                                foregroundColor: Colors.white,
                                                disabledForegroundColor:
                                                    AppColors.textSecondary,
                                                shadowColor: Colors.transparent,
                                                surfaceTintColor:
                                                    Colors.transparent,
                                                elevation: 0,
                                                minimumSize: const Size(0, 52),
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(16),
                                                ),
                                                textStyle: const TextStyle(
                                                  fontSize: 16,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                      ),
                                      child: AppButton(
                                        text: _registeredUser == null
                                            ? 'Kayıt Ol'
                                            : 'Profili Tekrar Kaydet',
                                        onPressed: _register,
                                        isLoading: _isLoading,
                                      ),
                                    ),
                                  ),

                                  if (_registeredUser == null) ...[
                                    const SizedBox(height: 12),

                                    TextButton(
                                      onPressed: _isLoading
                                          ? null
                                          : () {
                                              Navigator.pop(context);
                                            },
                                      child: Text.rich(
                                        TextSpan(
                                          style: TextStyle(
                                            color: _isLoading
                                                ? AppColors.textSecondary
                                                : const Color(0xFF29106A),
                                            fontSize: 14,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          children: const [
                                            TextSpan(
                                              text: 'Zaten hesabın var mı? ',
                                            ),
                                            TextSpan(
                                              text: 'Giriş Yap',
                                              style: TextStyle(
                                                fontWeight: FontWeight.w700,
                                                decoration:
                                                    TextDecoration.underline,
                                              ),
                                            ),
                                          ],
                                        ),
                                        textAlign: TextAlign.center,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RegisterLogoPainter extends CustomPainter {
  const _RegisterLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();

    canvas.scale(size.width / 100, size.height / 100);

    final stroke = Paint()
      ..color = const Color(0xFF29106A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    canvas.drawPath(
      Path()
        ..moveTo(9, 47)
        ..lineTo(49, 13)
        ..lineTo(90, 47),
      stroke,
    );

    canvas.drawPath(
      Path()
        ..moveTo(16, 43)
        ..lineTo(16, 83)
        ..quadraticBezierTo(16, 88, 21, 88)
        ..lineTo(78, 88)
        ..quadraticBezierTo(83, 88, 83, 83)
        ..lineTo(83, 43),
      stroke,
    );

    canvas.drawPath(
      Path()
        ..moveTo(69, 29)
        ..lineTo(69, 18)
        ..lineTo(78, 18)
        ..lineTo(78, 37),
      stroke,
    );

    canvas.drawCircle(const Offset(36, 55), 7.8, stroke);

    canvas.drawCircle(const Offset(63, 55), 7.8, stroke);

    canvas.drawPath(
      Path()
        ..moveTo(23, 87)
        ..lineTo(23, 80)
        ..cubicTo(23, 64, 49, 64, 49, 80)
        ..lineTo(49, 87),
      stroke,
    );

    canvas.drawPath(
      Path()
        ..moveTo(50, 87)
        ..lineTo(50, 80)
        ..cubicTo(50, 64, 76, 64, 76, 80)
        ..lineTo(76, 87),
      stroke,
    );

    final accent = Paint()
      ..color = const Color(0xFF7856DE)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(const Offset(82, 5), const Offset(82, 12), accent);

    canvas.drawLine(const Offset(94, 8), const Offset(89, 13), accent);

    canvas.drawLine(const Offset(96, 21), const Offset(90, 21), accent);

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _RegisterLogoPainter oldDelegate) => false;
}

class _RegisterBackgroundPainter extends CustomPainter {
  const _RegisterBackgroundPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.24)
        ..cubicTo(w * 0.30, h * 0.06, w * 0.66, h * 0.22, w, h * 0.11)
        ..lineTo(w, h * 0.37)
        ..cubicTo(w * 0.63, h * 0.48, w * 0.26, h * 0.40, 0, h * 0.51)
        ..close(),
      Paint()..color = const Color(0x52FFFFFF),
    );

    canvas.drawPath(
      Path()
        ..moveTo(w, h * 0.18)
        ..cubicTo(w * 0.88, h * 0.36, w * 0.62, h * 0.26, w * 0.36, h * 0.49)
        ..cubicTo(w * 0.63, h * 0.55, w * 0.86, h * 0.52, w, h * 0.49)
        ..close(),
      Paint()..color = const Color(0x629ABCF6),
    );

    canvas.drawPath(
      Path()
        ..moveTo(0, h * 0.90)
        ..cubicTo(w * 0.28, h * 1.01, w * 0.49, h * 0.84, w * 0.66, h * 0.90)
        ..quadraticBezierTo(w * 0.90, h * 0.98, w, h * 0.92)
        ..lineTo(w, h)
        ..lineTo(0, h)
        ..close(),
      Paint()..color = const Color(0x75AFC9FA),
    );
  }

  @override
  bool shouldRepaint(covariant _RegisterBackgroundPainter oldDelegate) => false;
}

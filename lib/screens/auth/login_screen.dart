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
      await _authService
          .login(
            email: _emailController.text,
            password: _passwordController.text,
          )
          .timeout(const Duration(seconds: 15));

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
              child: CustomPaint(painter: _LoginBackgroundPainter()),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 24,
                  ),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 440),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Center(
                          child: CustomPaint(
                            size: Size(82, 82),
                            painter: _LoginLogoPainter(),
                          ),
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
                            fontSize: 34,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1,
                          ),
                        ),

                        const SizedBox(height: 36),

                        Container(
                          padding: const EdgeInsets.fromLTRB(18, 28, 18, 20),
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
                                  'Giriş Yap',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.headlineLarge
                                      ?.copyWith(
                                        color: const Color(0xFF29106A),
                                        fontWeight: FontWeight.w800,
                                      ),
                                ),

                                const SizedBox(height: 8),

                                Text(
                                  'Hesabına giriş yaparak ortak yaşamını kolaylaştır.',
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyLarge?.copyWith(
                                    color: AppColors.textSecondary,
                                    height: 1.4,
                                  ),
                                ),

                                const SizedBox(height: 26),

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

                                AppTextField(
                                  controller: _passwordController,
                                  label: 'Şifre',
                                  prefixIcon: Icons.lock_outline,
                                  obscureText: _obscurePassword,
                                  enabled: !_isLoading,
                                  textInputAction: TextInputAction.done,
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
                                  validator: (value) {
                                    if (value == null || value.isEmpty) {
                                      return 'Şifrenizi girin.';
                                    }

                                    return null;
                                  },
                                ),

                                Align(
                                  alignment: Alignment.centerRight,
                                  child: AppButton(
                                    text: 'Şifremi Unuttum',
                                    type: AppButtonType.text,
                                    isFullWidth: false,
                                    onPressed: _isLoading
                                        ? null
                                        : _resetPassword,
                                  ),
                                ),

                                const SizedBox(height: 12),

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
                                      text: 'Giriş Yap',
                                      onPressed: _login,
                                      isLoading: _isLoading,
                                    ),
                                  ),
                                ),

                                const SizedBox(height: 16),

                                TextButton(
                                  onPressed: _isLoading
                                      ? null
                                      : () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) =>
                                                  const RegisterScreen(),
                                            ),
                                          );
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
                                        TextSpan(text: 'Hesabın yok mu? '),
                                        TextSpan(
                                          text: 'Kayıt Ol',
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
    );
  }
}

class _LoginLogoPainter extends CustomPainter {
  const _LoginLogoPainter();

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
  bool shouldRepaint(covariant _LoginLogoPainter oldDelegate) => false;
}

class _LoginBackgroundPainter extends CustomPainter {
  const _LoginBackgroundPainter();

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
  bool shouldRepaint(covariant _LoginBackgroundPainter oldDelegate) => false;
}

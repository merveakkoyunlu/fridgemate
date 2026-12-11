import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../services/auth_service.dart';
import '../../core/theme/app_colors.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key});

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _authService = AuthService();

  final _currentPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  bool _isSaving = false;
  bool _obscureCurrent = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;

  @override
  void dispose() {
    _currentPasswordController.dispose();
    _newPasswordController.dispose();
    _confirmPasswordController.dispose();

    super.dispose();
  }

  // Şifre değiştirme işlemi.
  Future<void> _changePassword() async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    try {
      await _authService.changePassword(
        currentPassword: _currentPasswordController.text,
        newPassword: _newPasswordController.text,
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;

      String message;

      switch (e.code) {
        case 'wrong-password':
        case 'invalid-credential':
          message = 'Mevcut şifreniz yanlış.';
          break;

        case 'weak-password':
          message = 'Yeni şifreniz yeterince güçlü değil.';
          break;

        case 'network-request-failed':
          message = 'İnternet bağlantınızı kontrol edin.';
          break;

        case 'too-many-requests':
          message = 'Çok fazla deneme yaptınız.';
          break;

        case 'requires-recent-login':
          message = 'Lütfen yeniden giriş yapınız.';
          break;

        default:
          message = 'Şifre değiştirilemedi.';
      }

      _showMessage(message);
    } catch (_) {
      if (!mounted) return;

      _showMessage('Beklenmeyen bir hata oluştu.');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Tekrar kullanılabilir şifre giriş alanı.
  Widget _buildPasswordField({
    required TextEditingController controller,
    required String label,
    required bool obscureText,
    required VoidCallback onToggle,
    required String? Function(String?) validator,
  }) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      enabled: !_isSaving,
      autocorrect: false,
      enableSuggestions: false,

      decoration: InputDecoration(
        labelText: label,
        prefixIcon: const Icon(Icons.lock_outline),
        border: const OutlineInputBorder(),

        suffixIcon: IconButton(
          onPressed: onToggle,
          icon: Icon(obscureText ? Icons.visibility_off : Icons.visibility),
        ),
      ),

      validator: validator,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Şifre Değiştir'), centerTitle: true),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),

          child: Form(
            key: _formKey,

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,

              children: [
                const CircleAvatar(
                  radius: 44,
                  backgroundColor: AppColors.lightLavender,

                  child: Icon(
                    Icons.lock_outline,
                    size: 44,
                    color: AppColors.primary,
                  ),
                ),

                const SizedBox(height: 20),

                Text(
                  'Hesap Güvenliği',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),

                const SizedBox(height: 8),

                const Text(
                  'Hesabın için yeni bir şifre belirle.',
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 32),

                // Mevcut şifre
                _buildPasswordField(
                  controller: _currentPasswordController,
                  label: 'Mevcut Şifre',
                  obscureText: _obscureCurrent,

                  onToggle: () {
                    setState(() {
                      _obscureCurrent = !_obscureCurrent;
                    });
                  },

                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Mevcut şifrenizi giriniz.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 20),

                // Yeni şifre
                _buildPasswordField(
                  controller: _newPasswordController,
                  label: 'Yeni Şifre',
                  obscureText: _obscureNew,

                  onToggle: () {
                    setState(() {
                      _obscureNew = !_obscureNew;
                    });
                  },

                  validator: (value) {
                    if (value == null || value.length < 6) {
                      return 'En az 6 karakter giriniz.';
                    }

                    if (value == _currentPasswordController.text) {
                      return 'Yeni şifre farklı olmalıdır.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 20),

                // Yeni şifre tekrar
                _buildPasswordField(
                  controller: _confirmPasswordController,
                  label: 'Yeni Şifre Tekrar',
                  obscureText: _obscureConfirm,

                  onToggle: () {
                    setState(() {
                      _obscureConfirm = !_obscureConfirm;
                    });
                  },

                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Yeni şifrenizi tekrar giriniz.';
                    }

                    if (value != _newPasswordController.text) {
                      return 'Şifreler eşleşmiyor.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 28),

                ElevatedButton(
                  onPressed: _isSaving ? null : _changePassword,

                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                  ),

                  child: _isSaving
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Şifremi Değiştir'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

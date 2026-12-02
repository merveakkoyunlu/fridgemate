import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/theme/app_colors.dart';
import '../../services/user_service.dart';
import '../../services/auth_service.dart';
import '../../widgets/app_button.dart';
import '../../widgets/app_text_field.dart';

class CompleteProfileScreen extends StatefulWidget {
  final User user;

  const CompleteProfileScreen({super.key, required this.user});

  @override
  State<CompleteProfileScreen> createState() => _CompleteProfileScreenState();
}

class _CompleteProfileScreenState extends State<CompleteProfileScreen> {
  final UserService _userService = UserService();

  final _formKey = GlobalKey<FormState>();

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();

  bool _isLoading = false;

  // Eksik kullanici profilini kaydetme
  Future<void> _saveProfile() async {
    if (_isLoading) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isLoading = true;
    });

    try {
      await _userService.createUserProfile(
        uid: widget.user.uid,
        firstName: _firstNameController.text,
        lastName: _lastNameController.text,
        email: widget.user.email ?? '',
      );

      // Profil olustugunda app.dart otomatik olarak
      // ana sayfayi gosterecek.
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil kaydedilemedi. Tekrar deneyin.')),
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profilini Tamamla'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Çıkış Yap',
            onPressed: _isLoading
                ? null
                : () async {
                    await AuthService().logout();
                  },
          ),
        ],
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
                  // Profil simgesi
                  Center(
                    child: Container(
                      width: 120,
                      height: 120,
                      decoration: const BoxDecoration(
                        color: AppColors.lightLavender,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.person_outline,
                        size: 64,
                        color: AppColors.primary,
                      ),
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Profil basligi
                  Text(
                    'Profilini Tamamla',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium,
                  ),

                  const SizedBox(height: 8),

                  // Profil aciklamasi
                  Text(
                    'Devam etmek için adınızı ve soyadınızı girin.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: AppColors.textSecondary,
                    ),
                  ),

                  const SizedBox(height: 32),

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
                    textInputAction: TextInputAction.done,

                    validator: (value) {
                      if (value == null || value.trim().isEmpty) {
                        return 'Soyadınızı girin.';
                      }

                      return null;
                    },
                  ),

                  const SizedBox(height: 24),

                  // Ortak profil kaydetme butonu
                  AppButton(
                    text: 'Profili Kaydet',
                    onPressed: _saveProfile,
                    isLoading: _isLoading,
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

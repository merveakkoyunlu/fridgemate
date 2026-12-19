import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

import '../../widgets/profile_photo_menu.dart';

import 'dart:async';

import '../../services/profile_photo_service.dart';

import 'change_password_screen.dart';
import '../../models/user_model.dart';
import '../../services/user_service.dart';
import '../../core/theme/app_colors.dart';
import '../../services/auth_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  UserService? _userService;
  Stream<UserModel>? _profileStream;

  final ImagePicker _imagePicker = ImagePicker();

  ProfilePhotoService? _photoService;
  StreamSubscription<Uint8List?>? _photoSubscription;

  bool _isLoadingPhoto = false;
  String? _photoUserId;

  Uint8List? _profilePhoto;
  bool _isPickingPhoto = false;

  // Kayıtlı profil fotoğrafını dinler.
  void _watchProfilePhoto(String userId) {
    _photoSubscription?.cancel();

    _photoUserId = userId;
    _profilePhoto = null;
    _isLoadingPhoto = true;

    _photoService = ProfilePhotoService();

    _photoSubscription = _photoService!
        .watchProfilePhoto(userId)
        .listen(
          (photo) {
            if (!mounted || _photoUserId != userId) return;

            setState(() {
              _profilePhoto = photo;
              _isLoadingPhoto = false;
            });
          },
          onError: (Object error) {
            if (!mounted || _photoUserId != userId) return;

            debugPrint('Profil fotoğrafı yükleme hatası: $error');

            setState(() {
              _isLoadingPhoto = false;
            });

            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Profil fotoğrafı yüklenemedi.'),
                action: SnackBarAction(
                  label: 'Tekrar Dene',
                  onPressed: () {
                    if (!mounted ||
                        _isLoadingPhoto ||
                        _isPickingPhoto ||
                        _photoUserId != userId ||
                        FirebaseAuth.instance.currentUser?.uid != userId) {
                      return;
                    }

                    setState(() {
                      _watchProfilePhoto(userId);
                    });
                  },
                ),
              ),
            );
          },
        );
  }

  // Profil fotoğrafını tam ekran görüntüler.
  Future<void> _showProfilePhoto() async {
    final photo = _profilePhoto;

    if (photo == null) {
      await _openPhotoMenu();
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          backgroundColor: Colors.black,
          body: SafeArea(
            child: Stack(
              fit: StackFit.expand,
              children: [
                InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 4.0,
                  child: Center(
                    child: Image.memory(
                      photo,
                      width: double.infinity,
                      fit: BoxFit.contain,
                      errorBuilder: (context, error, stackTrace) {
                        return const Text(
                          'Fotoğraf görüntülenemedi.',
                          style: TextStyle(color: Colors.white),
                        );
                      },
                    ),
                  ),
                ),

                Positioned(
                  top: 12,
                  right: 12,
                  child: IconButton(
                    onPressed: () => Navigator.pop(context),
                    tooltip: 'Kapat',
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.black54,
                    ),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // Kullanıcı onayıyla profil fotoğrafını kaldırır.
  Future<void> _removeProfilePhoto() async {
    if (_isPickingPhoto || _isLoadingPhoto) return;

    final service = _photoService;
    final userId = _photoUserId;

    if (service == null || userId == null || _profilePhoto == null) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          icon: Icon(
            Icons.delete_outline_rounded,
            color: Theme.of(dialogContext).colorScheme.error,
            size: 36,
          ),
          title: const Text(
            'Profil Fotoğrafını Kaldır',
            textAlign: TextAlign.center,
          ),
          content: const Text(
            'Profil fotoğrafınızı kaldırmak istediğinize emin misiniz?',
            textAlign: TextAlign.center,
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(dialogContext).colorScheme.error,
                foregroundColor: Theme.of(dialogContext).colorScheme.onError,
              ),
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Kaldır'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) return;

    if (_photoUserId != userId ||
        FirebaseAuth.instance.currentUser?.uid != userId) {
      return;
    }

    setState(() {
      _isPickingPhoto = true;
    });

    try {
      await service.deleteProfilePhoto();

      if (!mounted || _photoUserId != userId) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil fotoğrafı başarıyla kaldırıldı.')),
      );
    } catch (e) {
      debugPrint('Profil fotoğrafı silme hatası: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Profil fotoğrafı kaldırılamadı. Lütfen tekrar deneyin.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPickingPhoto = false;
        });
      }
    }
  }

  // Profil fotoğrafı seçeneklerini açar.
  Future<void> _openPhotoMenu() async {
    if (_isPickingPhoto || _isLoadingPhoto) return;

    final action = await ProfilePhotoMenu.show(
      context,
      hasPhoto: _profilePhoto != null,
    );

    if (!mounted || action == null) return;

    switch (action) {
      case ProfilePhotoAction.camera:
        await _pickProfilePhoto(ImageSource.camera);
        break;

      case ProfilePhotoAction.gallery:
        await _pickProfilePhoto(ImageSource.gallery);
        break;

      case ProfilePhotoAction.remove:
        await _removeProfilePhoto();
        break;
    }
  }

  // Fotoğrafı seçer, sıkıştırır ve Firestore'a kaydeder.
  Future<void> _pickProfilePhoto(ImageSource source) async {
    if (_isPickingPhoto || _isLoadingPhoto) return;

    final service = _photoService;
    final userId = _photoUserId;

    if (service == null || userId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kullanıcı bilgileri yüklenemedi.')),
      );
      return;
    }

    setState(() {
      _isPickingPhoto = true;
    });

    try {
      final photo = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (photo == null) return;

      final bytes = await photo.readAsBytes();

      if (!mounted) return;

      if (FirebaseAuth.instance.currentUser?.uid != userId ||
          _photoUserId != userId) {
        throw StateError('Kullanıcı oturumu değişti.');
      }

      await service.saveProfilePhoto(bytes);

      if (!mounted || _photoUserId != userId) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profil fotoğrafı başarıyla güncellendi.'),
        ),
      );
    } on FormatException catch (e) {
      debugPrint('Fotoğraf biçimi hatası: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Geçersiz fotoğraf. Lütfen başka bir fotoğraf seçin.'),
        ),
      );
    } catch (e) {
      debugPrint('Profil fotoğrafı kaydetme hatası: $e');

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Profil fotoğrafı kaydedilemedi. Lütfen tekrar deneyin.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _isPickingPhoto = false;
        });
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  @override
  void dispose() {
    _photoSubscription?.cancel();
    super.dispose();
  }

  // Kullanıcı bilgilerini ve profil fotoğrafını yükler.
  void _loadProfile() {
    _profileStream = null;

    try {
      final user = FirebaseAuth.instance.currentUser;

      if (user == null) {
        _photoSubscription?.cancel();
        _photoSubscription = null;
        _photoUserId = null;
        _profilePhoto = null;
        _isLoadingPhoto = false;
        return;
      }

      _userService = UserService();

      _profileStream = _userService!.watchUserDetails(user.uid);

      _watchProfilePhoto(user.uid);
    } catch (e) {
      _isLoadingPhoto = false;
      debugPrint('Profil yükleme hatası: $e');
    }
  }

  // Profil bilgilerini düzenleme ekranını açar.
  Future<void> _editProfile(UserModel user) async {
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            EditProfileScreen(user: user, userService: _userService!),
      ),
    );

    if (!mounted) return;

    if (result == true) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profil bilgileri güncellendi.')),
      );
    }
  }

  // Kullanıcıdan çıkış onayı al.
  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Çıkış Yap'),
          content: const Text(
            'Hesabınızdan çıkış yapmak istediğinize emin misiniz?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, false);
              },
              child: const Text('Vazgeç'),
            ),
            TextButton(
              onPressed: () {
                Navigator.pop(dialogContext, true);
              },
              child: const Text(
                'Çıkış Yap',
                style: TextStyle(color: Colors.red),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await AuthService().logout();

      if (!mounted) return;

      Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Çıkış yapılamadı. Tekrar deneyiniz.')),
      );
    }
  }

  // Boş kişisel bilgiler için varsayılan metin.
  String _displayValue(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Belirtilmemiş';
    }

    return value;
  }


  Widget _buildInfoRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.softLavender,
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(
              icon,
              color: AppColors.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }


  Widget _buildProfileHeader(UserModel user) {
    final initial = user.firstName.trim().isEmpty
        ? '?'
        : user.firstName.trim()[0].toUpperCase();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 28, 20, 25),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFC8BDF4),
            Color(0xFFE0E9FF),
            Color(0xFFF0EEFF),
          ],
        ),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            top: -55,
            right: -45,
            child: Container(
              width: 145,
              height: 145,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.20),
              ),
            ),
          ),
          Positioned(
            bottom: -75,
            left: -35,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.primary.withValues(alpha: 0.08),
              ),
            ),
          ),
          Column(
            children: [
              Stack(
                children: [
                  GestureDetector(
                    onTap: _isPickingPhoto || _isLoadingPhoto
                        ? null
                        : _showProfilePhoto,
                    child: Container(
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.primary.withValues(alpha: 0.15),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: CircleAvatar(
                        radius: 49,
                        backgroundColor: AppColors.lightLavender,
                        backgroundImage: _profilePhoto != null
                            ? MemoryImage(_profilePhoto!)
                            : null,
                        child: _isPickingPhoto || _isLoadingPhoto
                            ? const CircularProgressIndicator()
                            : _profilePhoto == null
                            ? Text(
                          initial,
                          style: const TextStyle(
                            fontSize: 40,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        )
                            : null,
                      ),
                    ),
                  ),
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: GestureDetector(
                      onTap: _isPickingPhoto || _isLoadingPhoto
                          ? null
                          : _openPhotoMenu,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: Colors.white,
                            width: 2.5,
                          ),
                        ),
                        child: const Icon(
                          Icons.camera_alt_rounded,
                          color: Colors.white,
                          size: 17,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 17),
              Text(
                user.fullName,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 23,
                  fontWeight: FontWeight.bold,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 5),
              Text(
                user.email,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }



  Widget _buildPersonalInfo(UserModel user) {
    return Card(
      elevation: 2,
      shadowColor: AppColors.primary.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Kişisel Bilgiler',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _editProfile(user),
                  icon: const Icon(Icons.edit_outlined, size: 16),
                  label: const Text('Düzenle'),
                ),
              ],
            ),
            const Divider(height: 12),
            _buildInfoRow(
              icon: Icons.person_outline,
              title: 'Ad ve Soyad',
              value: user.fullName,
            ),
            const Divider(height: 1),
            _buildInfoRow(
              icon: Icons.cake_outlined,
              title: 'Yaş',
              value: user.age == null ? 'Belirtilmemiş' : '${user.age}',
            ),
            const Divider(height: 1),
            _buildInfoRow(
              icon: Icons.work_outline,
              title: 'Meslek',
              value: _displayValue(user.occupation),
            ),
            const Divider(height: 1),
            _buildInfoRow(
              icon: Icons.info_outline,
              title: 'Hakkımda',
              value: _displayValue(user.bio),
            ),
          ],
        ),
      ),
    );
  }


// Kullanıcının uygulamadaki mevcut durumu.

  Widget _buildAccountInfo(UserModel user) {
    return Card(
      elevation: 2,
      shadowColor: AppColors.primary.withValues(alpha: 0.07),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Uygulama Bilgilerim',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 12),
            _buildInfoRow(
              icon: Icons.checklist_rounded,
              title: 'Yaşam Tarzı Tercihleri',
              value: user.hasCompletePreferences
                  ? 'Tamamlandı'
                  : 'Henüz tamamlanmadı',
            ),
            const Divider(height: 1),
            _buildInfoRow(
              icon: Icons.calendar_month_rounded,
              title: 'Haftalık Müsaitlik',
              value: user.hasAvailability
                  ? '${user.availableDays.length} gün müsait'
                  : 'Henüz belirlenmedi',
            ),
          ],
        ),
      ),
    );
  }


  // Profil yüklenemediğinde gösterilir.
  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,

        children: [
          const Icon(Icons.error_outline, size: 50),

          const SizedBox(height: 12),

          const Text('Profil bilgileri yüklenemedi.'),

          TextButton(
            onPressed: () {
              setState(_loadProfile);
            },

            child: const Text('Tekrar Dene'),
          ),
        ],
      ),
    );
  }



  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Profilim'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        actions: [
          IconButton(
            onPressed: _logout,
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Çıkış Yap',
          ),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFFF0EEFF),
                    Color(0xFFF7F8FC),
                    Color(0xFFE8EDFF),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: -70,
            right: -65,
            child: Container(
              width: 190,
              height: 190,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.lightLavender.withValues(alpha: 0.25),
              ),
            ),
          ),
          SafeArea(
            child: _profileStream == null
                ? _buildError()
                : StreamBuilder<UserModel>(
              stream: _profileStream,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return _buildError();
                }

                if (!snapshot.hasData) {
                  return const Center(
                    child: CircularProgressIndicator(),
                  );
                }

                final user = snapshot.data!;

                return SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(
                    18, 12, 18, 30,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildProfileHeader(user),
                      const SizedBox(height: 20),
                      _buildPersonalInfo(user),
                      const SizedBox(height: 15),
                      _buildAccountInfo(user),
                      const SizedBox(height: 15),
                      Card(
                        elevation: 2,
                        shadowColor:
                        AppColors.primary.withValues(alpha: 0.07),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: ListTile(
                          contentPadding:
                          const EdgeInsets.symmetric(
                            horizontal: 18,
                            vertical: 8,
                          ),
                          leading: Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: AppColors.softLavender,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.lock_outline,
                              color: AppColors.primary,
                            ),
                          ),
                          title: const Text(
                            'Şifremi Değiştir',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          subtitle: const Text(
                            'Hesap güvenliğini yönet',
                          ),
                          trailing: const Icon(
                            Icons.chevron_right,
                            color: AppColors.primary,
                          ),
                          onTap: () async {
                            final result =
                            await Navigator.push<bool>(
                              context,
                              MaterialPageRoute(
                                builder: (context) =>
                                const ChangePasswordScreen(),
                              ),
                            );

                            if (!context.mounted) return;

                            if (result == true) {
                              ScaffoldMessenger.of(context)
                                  .showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Şifreniz başarıyla değiştirildi.',
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }


}

// ========================================
// PROFİL DÜZENLEME EKRANI
// ========================================

class EditProfileScreen extends StatefulWidget {
  final UserModel user;
  final UserService userService;

  const EditProfileScreen({
    super.key,
    required this.user,
    required this.userService,
  });

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _firstNameController;
  late final TextEditingController _lastNameController;
  late final TextEditingController _ageController;

  late final TextEditingController _occupationController;

  late final TextEditingController _bioController;

  bool _isSaving = false;

  @override
  void initState() {
    super.initState();

    _firstNameController = TextEditingController(text: widget.user.firstName);

    _lastNameController = TextEditingController(text: widget.user.lastName);

    _ageController = TextEditingController(
      text: widget.user.age?.toString() ?? '',
    );

    _occupationController = TextEditingController(
      text: widget.user.occupation ?? '',
    );

    _bioController = TextEditingController(text: widget.user.bio ?? '');
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _ageController.dispose();
    _occupationController.dispose();
    _bioController.dispose();

    super.dispose();
  }

  // Firebase'e güncellenmiş bilgileri kaydeder.
  Future<void> _saveProfile() async {
    if (_isSaving) return;

    if (!_formKey.currentState!.validate()) return;

    setState(() {
      _isSaving = true;
    });

    try {
      final ageText = _ageController.text.trim();

      await widget.userService.updatePersonalDetails(
        uid: widget.user.uid,
        firstName: _firstNameController.text,
        lastName: _lastNameController.text,
        age: ageText.isEmpty ? null : int.parse(ageText),
        occupation: _occupationController.text,
        bio: _bioController.text,
      );

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      debugPrint('Profil kaydetme hatası: $e');

      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Profil kaydedilemedi: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profili Düzenle')),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),

          child: Form(
            key: _formKey,

            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,

              children: [
                Text(
                  'Kişisel Bilgilerin',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),

                const SizedBox(height: 8),

                const Text(
                  'Kendin hakkında bilgi ekleyebilir '
                  'veya mevcut bilgilerini güncelleyebilirsin.',
                ),

                const SizedBox(height: 24),

                // Ad
                TextFormField(
                  controller: _firstNameController,
                  enabled: !_isSaving,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Ad',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final name = value?.trim() ?? '';

                    if (name.isEmpty) {
                      return 'Adınızı giriniz.';
                    }

                    if (name.length > 60) {
                      return 'Ad çok uzun.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                // Soyad
                TextFormField(
                  controller: _lastNameController,
                  enabled: !_isSaving,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Soyad',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final name = value?.trim() ?? '';

                    if (name.isEmpty) {
                      return 'Soyadınızı giriniz.';
                    }

                    if (name.length > 60) {
                      return 'Soyad çok uzun.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                // E-posta
                TextFormField(
                  initialValue: widget.user.email,
                  readOnly: true,
                  decoration: const InputDecoration(
                    labelText: 'E-posta',
                    prefixIcon: Icon(Icons.email_outlined),
                    suffixIcon: Icon(Icons.lock_outline),
                    border: OutlineInputBorder(),
                  ),
                ),

                const SizedBox(height: 20),

                // Yaş
                TextFormField(
                  controller: _ageController,

                  enabled: !_isSaving,

                  keyboardType: TextInputType.number,

                  decoration: const InputDecoration(
                    labelText: 'Yaş',
                    prefixIcon: Icon(Icons.cake_outlined),
                    border: OutlineInputBorder(),
                  ),

                  validator: (value) {
                    final text = value?.trim() ?? '';

                    if (text.isEmpty) return null;

                    final age = int.tryParse(text);

                    if (age == null || age < 1 || age > 120) {
                      return 'Geçerli bir yaş giriniz.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 20),

                // Meslek
                TextFormField(
                  controller: _occupationController,

                  enabled: !_isSaving,

                  maxLength: 60,

                  decoration: const InputDecoration(
                    labelText: 'Meslek',
                    hintText: 'Öğrenci, mühendis...',
                    prefixIcon: Icon(Icons.work_outline),
                    border: OutlineInputBorder(),
                  ),

                  validator: (value) {
                    if ((value?.trim().length ?? 0) > 60) {
                      return 'En fazla 60 karakter giriniz.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                // Hakkımda
                TextFormField(
                  controller: _bioController,

                  enabled: !_isSaving,

                  maxLines: 5,
                  maxLength: 250,

                  decoration: const InputDecoration(
                    labelText: 'Hakkımda',

                    hintText: 'Kendinden kısaca bahset...',

                    alignLabelWithHint: true,

                    border: OutlineInputBorder(),
                  ),

                  validator: (value) {
                    if ((value?.trim().length ?? 0) > 250) {
                      return 'En fazla 250 karakter giriniz.';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 24),

                ElevatedButton(
                  onPressed: _isSaving ? null : _saveProfile,

                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.all(16),
                  ),

                  child: _isSaving
                      ? const SizedBox(
                          width: 24,
                          height: 24,

                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Değişiklikleri Kaydet'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

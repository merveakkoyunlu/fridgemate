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

  // Kişisel bilgi satırı.
  Widget _buildInfoRow({
    required IconData icon,
    required String title,
    required String value,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),

      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(icon, color: AppColors.primary, size: 24),

          const SizedBox(width: 16),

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

                Text(value, style: const TextStyle(fontSize: 16)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Profilin üst kısmı.
  Widget _buildProfileHeader(UserModel user) {
    final theme = Theme.of(context);

    final initial = user.firstName.trim().isEmpty
        ? '?'
        : user.firstName.trim()[0].toUpperCase();

    return Column(
      children: [
        Stack(
          children: [
            GestureDetector(
              onTap: _isPickingPhoto || _isLoadingPhoto
                  ? null
                  : _showProfilePhoto,
              child: CircleAvatar(
                radius: 48,
                backgroundColor: AppColors.lightLavender,
                backgroundImage: _profilePhoto != null
                    ? MemoryImage(_profilePhoto!)
                    : null,
                child: _isPickingPhoto || _isLoadingPhoto
                    ? const CircularProgressIndicator(color: AppColors.primary)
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

            Positioned(
              right: 0,
              bottom: 0,
              child: Tooltip(
                message: 'Profil fotoğrafını değiştir',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _isPickingPhoto || _isLoadingPhoto
                      ? null
                      : _openPhotoMenu,
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: Align(
                      alignment: Alignment.bottomRight,
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: theme.scaffoldBackgroundColor,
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
                ),
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        Text(
          user.fullName,
          textAlign: TextAlign.center,
          style: theme.textTheme.headlineSmall,
        ),

        const SizedBox(height: 6),

        Text(
          user.email,
          textAlign: TextAlign.center,

          style: const TextStyle(color: AppColors.textSecondary),
        ),
      ],
    );
  }

  // Kişisel bilgilerin bulunduğu kart.
  Widget _buildPersonalInfo(UserModel user) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            Text(
              'Kişisel Bilgiler',
              style: Theme.of(context).textTheme.titleLarge,
            ),

            const SizedBox(height: 12),

            _buildInfoRow(
              icon: Icons.person_outline,
              title: 'Ad ve Soyad',
              value: user.fullName,
            ),

            const Divider(),

            _buildInfoRow(
              icon: Icons.cake_outlined,
              title: 'Yaş',
              value: user.age == null ? 'Belirtilmemiş' : '${user.age}',
            ),

            const Divider(),

            _buildInfoRow(
              icon: Icons.work_outline,
              title: 'Meslek',
              value: _displayValue(user.occupation),
            ),

            const Divider(),

            _buildInfoRow(
              icon: Icons.info_outline,
              title: 'Hakkımda',
              value: _displayValue(user.bio),
            ),

            const SizedBox(height: 16),

            ElevatedButton.icon(
              onPressed: () => _editProfile(user),

              icon: const Icon(Icons.edit_outlined),

              label: const Text('Bilgilerimi Düzenle'),

              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.all(14),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Kullanıcının uygulamadaki mevcut durumu.
  Widget _buildAccountInfo(UserModel user) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),

        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            Text(
              'Uygulama Bilgilerim',
              style: Theme.of(context).textTheme.titleLarge,
            ),

            const SizedBox(height: 12),

            _buildInfoRow(
              icon: Icons.home_outlined,
              title: 'Ev Üyeliği',
              value: user.hasHouse
                  ? 'Bir ortak eve üyeyim'
                  : 'Henüz bir eve üye değilim',
            ),

            const Divider(),

            _buildInfoRow(
              icon: Icons.checklist,
              title: 'Yaşam Tarzı Tercihleri',
              value: user.hasCompletePreferences
                  ? 'Tamamlandı'
                  : 'Henüz tamamlanmadı',
            ),

            const Divider(),

            _buildInfoRow(
              icon: Icons.calendar_today_outlined,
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
      appBar: AppBar(
        title: const Text('Profil'),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Çıkış Yap',
            onPressed: _logout,
          ),
        ],
      ),

      body: SafeArea(
        child: _profileStream == null
            ? _buildError()
            : StreamBuilder<UserModel>(
                stream: _profileStream,

                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return _buildError();
                  }

                  if (!snapshot.hasData) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final user = snapshot.data!;

                  return SingleChildScrollView(
                    padding: const EdgeInsets.all(20),

                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,

                      children: [
                        Text(
                          'Profilim',
                          textAlign: TextAlign.center,

                          style: Theme.of(context).textTheme.headlineMedium,
                        ),

                        const SizedBox(height: 24),

                        _buildProfileHeader(user),

                        const SizedBox(height: 24),

                        _buildPersonalInfo(user),

                        const SizedBox(height: 12),

                        _buildAccountInfo(user),

                        const SizedBox(height: 12),

                        Card(
                          child: ListTile(
                            leading: const Icon(
                              Icons.lock_outline,
                              color: AppColors.primary,
                            ),

                            title: const Text('Şifremi Değiştir'),

                            subtitle: const Text('Hesap güvenliğini yönet'),

                            trailing: const Icon(Icons.chevron_right),

                            onTap: () async {
                              final result = await Navigator.push<bool>(
                                context,
                                MaterialPageRoute(
                                  builder: (context) =>
                                      const ChangePasswordScreen(),
                                ),
                              );

                              if (!context.mounted) return;

                              if (result == true) {
                                ScaffoldMessenger.of(context).showSnackBar(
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

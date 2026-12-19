import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/theme/app_colors.dart';

import '../../models/user_model.dart';
import '../../models/house_model.dart';
import '../../models/house_member_model.dart';
import '../../models/task_model.dart';

import '../../services/auth_service.dart';
import '../../services/user_service.dart';
import '../../services/house_service.dart';
import '../../services/task_service.dart';

import '../../algorithms/weekly_workload.dart';

import '../../widgets/app_card.dart';
import '../../widgets/section_header.dart';

import '../house/house_screen.dart';
import '../profile/profile_screen.dart';
import '../../widgets/notification_bell.dart';
import '../roommate/roommate_inbox_screen.dart';
class HomeScreen extends StatefulWidget {
  final Widget houseScreen;
  final Widget profileScreen;
  final String? Function()? currentUserIdProvider;
  final Widget notificationBell;

  const HomeScreen({
    super.key,
    this.houseScreen = const HouseScreen(),
    this.profileScreen = const ProfileScreen(),
    this.currentUserIdProvider,
    this.notificationBell = const NotificationBell(),
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Stream<UserModel>? _userStream;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  // Kullanıcı profilini Firebase üzerinden dinle.
  // Oturumdaki kullanıcının profilini dinler.
  void _loadUser() {
    _userStream = null;

    try {
      final provider = widget.currentUserIdProvider;

      final uid = provider != null
          ? provider()
          : FirebaseAuth.instance.currentUser?.uid;

      if (uid != null) {
        _userStream = UserService().watchUserDetails(uid);
      }
    } catch (e) {
      debugPrint('Ana sayfa profil hatası: $e');
    }
  }

  // Ortak ev yönetimi ekranını aç.
  void _openHouseScreen() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (context) => widget.houseScreen));
  }

  // Profil ekranını aç.
  void _openProfileScreen() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (context) => widget.profileScreen));
  }
  // Mesaj kutusunu aç.
    void _openInboxScreen() {
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => const RoommateInboxScreen(),
        ),
      );
    }
  // Kullanıcıyı ismiyle karşıla.
  Widget _buildWelcome(UserModel user) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Merhaba, ${user.firstName}!',
          style: Theme.of(context).textTheme.headlineLarge,
        ),

        const SizedBox(height: 8),

        const Text(
          'Birlikte yaşamı kolaylaştıralım.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ],
    );
  }

  // Bir ortak eve üye olmayan kullanıcılar için.
  Widget _buildNoHouse() {
    return AppCard(
      backgroundColor: AppColors.lightLavender,
      showBorder: false,
      padding: const EdgeInsets.all(24),

      child: Column(
        children: [
          const Icon(
            Icons.home_work_outlined,
            size: 48,
            color: AppColors.primary,
          ),

          const SizedBox(height: 16),

          Text(
            'Ortak evini oluştur!',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),

          const SizedBox(height: 8),

          const Text(
            'Yeni bir ortak ev oluşturabilir veya davet '
            'koduyla mevcut bir eve katılabilirsin.',
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 16),

          ElevatedButton.icon(
            onPressed: _openHouseScreen,
            icon: const Icon(Icons.home_outlined),
            label: const Text('Ortak Evim'),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileError() {
    return AppCard(
      child: Column(
        children: [
          const Text('Kullanıcı bilgileri yüklenemedi.'),

          TextButton(
            onPressed: () {
              setState(_loadUser);
            },
            child: const Text('Tekrar Dene'),
          ),
        ],
      ),
    );
  }

  // Kullanıcıya özel ana sayfa içeriği.
  Widget _buildDashboard() {
    if (_userStream == null) {
      return _buildProfileError();
    }

    return StreamBuilder<UserModel>(
      stream: _userStream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildProfileError();
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final user = snapshot.data!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            _buildWelcome(user),

            const SizedBox(height: 24),

            if (user.hasHouse)
              _HouseDashboard(
                key: ValueKey('${user.uid}:${user.houseId}'),
                houseId: user.houseId!,
                userId: user.uid,
                onOpenHouse: _openHouseScreen,
              )
            else
              _buildNoHouse(),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FridgeMate'),
        centerTitle: true,

        actions: [
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            tooltip: 'Mesajlar',
            onPressed: _openInboxScreen,
          ),

          widget.notificationBell,

          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Çıkış Yap',
            onPressed: () async {
              await AuthService().logout();
            },
          ),
        ],
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,

            children: [
              _buildDashboard(),

              const SizedBox(height: 24),

              const SectionHeader(title: 'Hızlı Erişim'),

              const SizedBox(height: 8),

              _QuickAccessCard(
                title: 'Ortak Evim',
                description: 'Ev ve üye yönetimi',
                icon: Icons.home_work_outlined,
                onTap: _openHouseScreen,
              ),

              _QuickAccessCard(
                title: 'Profilim',
                description: 'Kişisel bilgiler ve tercihler',
                icon: Icons.person_outline,
                onTap: _openProfileScreen,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// =========================================
// ORTAK EV YÖNETİM PANELİ
// =========================================

class _HouseDashboard extends StatefulWidget {
  final String houseId;
  final String userId;
  final VoidCallback onOpenHouse;

  const _HouseDashboard({
    super.key,
    required this.houseId,
    required this.userId,
    required this.onOpenHouse,
  });

  @override
  State<_HouseDashboard> createState() => _HouseDashboardState();
}

class _HouseDashboardState extends State<_HouseDashboard> {
  late final Stream<HouseModel?> _houseStream;
  late final Stream<List<HouseMemberModel>> _membersStream;
  late final Stream<List<TaskModel>> _tasksStream;

  Timer? _timer;

  @override
  void initState() {
    super.initState();

    final houseService = HouseService();
    final taskService = TaskService();

    // Stream'ler yalnızca bir kez oluşturulur.
    _houseStream = houseService.watchHouse(widget.houseId);

    _membersStream = houseService.watchMembers(widget.houseId);

    _tasksStream = taskService.watchTasks(widget.houseId);

    // Geciken görevler ve haftalık hesaplamalar
    // zaman geçtikçe de güncellenir.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  // Tarih gösterimini düzenle.
  String _formatDate(DateTime date) {
    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');

    return '$day.$month.${local.year}';
  }

  // Ortak ev bilgileri.
  Widget _buildHouseCard(List<HouseMemberModel>? members) {
    return StreamBuilder<HouseModel?>(
      stream: _houseStream,

      builder: (context, snapshot) {
        String houseName = 'Ev bilgisi yükleniyor...';

        if (snapshot.hasError) {
          houseName = 'Ev bilgisi alınamadı';
        } else if (snapshot.connectionState != ConnectionState.waiting) {
          houseName = snapshot.data?.name ?? 'Ev bulunamadı';
        }

        return AppCard(
          backgroundColor: AppColors.lightLavender,
          showBorder: false,
          padding: const EdgeInsets.all(20),
          onTap: widget.onOpenHouse,

          child: Row(
            children: [
              const Icon(
                Icons.home_work_outlined,
                color: AppColors.primary,
                size: 42,
              ),

              const SizedBox(width: 16),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,

                  children: [
                    const Text(
                      'Ortak Evim',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),

                    const SizedBox(height: 6),

                    Text(
                      houseName,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),

                    const SizedBox(height: 6),

                    Text(
                      members == null
                          ? 'Üye bilgisi bekleniyor...'
                          : '${members.length} ev üyesi',
                    ),
                  ],
                ),
              ),

              const Icon(Icons.chevron_right, color: AppColors.primary),
            ],
          ),
        );
      },
    );
  }

  // Görev sayılarını hesapla.
  Widget _buildTaskSummary(List<TaskModel> tasks) {
    final now = DateTime.now();

    final pending = tasks.where((task) => task.isPending).length;

    final completed = tasks.where((task) => task.isCompleted).length;

    final assignedToMe = tasks
        .where((task) => task.isPending && task.assignedTo == widget.userId)
        .length;

    final overdue = tasks
        .where((task) => task.isPending && task.dueDate.isBefore(now))
        .length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        const SectionHeader(title: 'Görev Özeti'),

        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: _SummaryCard(
                title: 'Bekleyen',
                value: pending.toString(),
                icon: Icons.assignment_outlined,
                color: AppColors.primary,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: _SummaryCard(
                title: 'Tamamlanan',
                value: completed.toString(),
                icon: Icons.check_circle_outline,
                color: Colors.green,
              ),
            ),
          ],
        ),

        const SizedBox(height: 12),

        Row(
          children: [
            Expanded(
              child: _SummaryCard(
                title: 'Bana Atanan',
                value: assignedToMe.toString(),
                icon: Icons.person_outline,
                color: AppColors.primary,
              ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: _SummaryCard(
                title: 'Geciken',
                value: overdue.toString(),
                icon: Icons.schedule,
                color: Colors.red,
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Son teslim tarihi en yakın üç görev.
  Widget _buildUpcomingTasks(
    List<TaskModel> tasks,
    List<HouseMemberModel>? members,
  ) {
    final now = DateTime.now();

    final upcoming = tasks
        .where((task) => task.isPending && !task.dueDate.isBefore(now))
        .toList();

    upcoming.sort((first, second) => first.dueDate.compareTo(second.dueDate));

    final memberNames = <String, String>{
      for (final member in members ?? <HouseMemberModel>[])
        member.userId: member.displayName,
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        const SectionHeader(title: 'Yaklaşan Görevler'),

        const SizedBox(height: 8),

        if (upcoming.isEmpty)
          const AppCard(
            child: Text(
              'Yaklaşan görev bulunmuyor.',
              textAlign: TextAlign.center,
            ),
          )
        else
          for (final task in upcoming.take(3))
            AppCard(
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    color: AppColors.primary,
                  ),

                  const SizedBox(width: 12),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,

                      children: [
                        Text(
                          task.title,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),

                        const SizedBox(height: 4),

                        Text(
                          task.assignedTo == null
                              ? 'Atanmamış'
                              : memberNames[task.assignedTo] ?? 'Ev üyesi',

                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(width: 8),

                  Text(
                    _formatDate(task.dueDate),
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  // Mevcut haftalık iş yükü algoritmasını kullan.
  Widget _buildWeeklyWorkload(
    List<HouseMemberModel> members,
    List<TaskModel> tasks,
  ) {
    final workloads = WeeklyWorkloadCalculator.calculate(
      houseId: widget.houseId,
      members: members,
      tasks: tasks,
      referenceTime: DateTime.now(),
    );

    int maxWeight = 0;

    for (final workload in workloads.values) {
      if (workload.totalWeight > maxWeight) {
        maxWeight = workload.totalWeight;
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,

      children: [
        const SectionHeader(title: 'Haftalık İş Yükü'),

        const SizedBox(height: 8),

        AppCard(
          padding: const EdgeInsets.all(20),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,

            children: [
              const Text(
                'Bu haftanın bekleyen ve tamamlanan '
                'görev ağırlıkları.',
                style: TextStyle(color: AppColors.textSecondary),
              ),

              const SizedBox(height: 20),

              if (maxWeight == 0)
                const Padding(
                  padding: EdgeInsets.only(bottom: 16),

                  child: Text('Bu hafta henüz iş yükü oluşmadı.'),
                ),

              for (final member in members)
                Padding(
                  padding: const EdgeInsets.only(bottom: 20),

                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,

                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              member.displayName,

                              style: const TextStyle(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),

                          Text(
                            '${workloads[member.userId]?.totalWeight ?? 0} puan',
                          ),
                        ],
                      ),

                      const SizedBox(height: 8),

                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),

                        child: LinearProgressIndicator(
                          minHeight: 9,

                          backgroundColor: AppColors.lightLavender,

                          valueColor: const AlwaysStoppedAnimation(
                            AppColors.primary,
                          ),

                          value: maxWeight == 0
                              ? 0.0
                              : (workloads[member.userId]?.totalWeight ?? 0) /
                                    maxWeight,
                        ),
                      ),

                      const SizedBox(height: 6),

                      Text(
                        'Bekleyen: '
                        '${workloads[member.userId]?.pendingWeight ?? 0}'
                        '  •  Tamamlanan: '
                        '${workloads[member.userId]?.completedWeight ?? 0}',

                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<HouseMemberModel>>(
      stream: _membersStream,

      builder: (context, memberSnapshot) {
        final members = memberSnapshot.data;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,

          children: [
            _buildHouseCard(members),

            if (memberSnapshot.hasError) const Text('Ev üyeleri yüklenemedi.'),

            const SizedBox(height: 24),

            StreamBuilder<List<TaskModel>>(
              stream: _tasksStream,

              builder: (context, taskSnapshot) {
                if (taskSnapshot.hasError) {
                  return const AppCard(
                    child: Text('Görev bilgileri yüklenemedi.'),
                  );
                }

                if (!taskSnapshot.hasData) {
                  return const Column(
                    children: [
                      CircularProgressIndicator(),

                      SizedBox(height: 12),

                      Text('Görev bilgileri bekleniyor...'),
                    ],
                  );
                }

                final tasks = taskSnapshot.data!;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,

                  children: [
                    _buildTaskSummary(tasks),

                    const SizedBox(height: 24),

                    _buildUpcomingTasks(tasks, members),

                    const SizedBox(height: 24),

                    if (members != null && !memberSnapshot.hasError)
                      _buildWeeklyWorkload(members, tasks),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }
}

// =========================================
// GÖREV ÖZET KARTI
// =========================================

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: EdgeInsets.zero,
      padding: const EdgeInsets.all(16),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Icon(icon, color: color, size: 26),

          const SizedBox(height: 12),

          Text(
            value,
            style: TextStyle(
              fontSize: 30,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),

          const SizedBox(height: 4),

          Text(title, style: const TextStyle(color: AppColors.textSecondary)),
        ],
      ),
    );
  }
}

// =========================================
// HIZLI ERİŞİM KARTI
// =========================================

class _QuickAccessCard extends StatelessWidget {
  final String title;
  final String description;
  final IconData icon;
  final VoidCallback onTap;

  const _QuickAccessCard({
    required this.title,
    required this.description,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppCard(
      onTap: onTap,

      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,

            decoration: BoxDecoration(
              color: AppColors.softLavender,
              borderRadius: BorderRadius.circular(12),
            ),

            child: Icon(icon, size: 26, color: AppColors.primary),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(title, style: theme.textTheme.titleMedium),

                const SizedBox(height: 4),

                Text(
                  description,

                  style: theme.textTheme.bodySmall?.copyWith(
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 8),

          const Icon(Icons.chevron_right, color: AppColors.primary),
        ],
      ),
    );
  }
}

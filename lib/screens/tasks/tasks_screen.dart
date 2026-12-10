import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/house_model.dart';
import '../../models/house_member_model.dart';
import '../../models/task_model.dart';

import '../../services/house_service.dart';
import '../../services/task_service.dart';

import '../house/house_screen.dart';

import 'task_form_screen.dart';
import 'task_assignment_dialog.dart';
import 'smart_assignment_dialog.dart';
import 'task_list_view.dart';

// ==================================================
// 1. ANA GOREV EKRANI
// ==================================================

class TasksScreen extends StatefulWidget {
  final HouseService? houseService;
  final TaskService? taskService;

  // Widget testlerinde Firebase olmadan kullanilabilir.
  final String? currentUserId;

  const TasksScreen({
    super.key,
    this.houseService,
    this.taskService,
    this.currentUserId,
  });

  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  Stream<User?>? _authStream;

  @override
  void initState() {
    super.initState();

    if (widget.currentUserId == null) {
      _authStream = FirebaseAuth.instance.authStateChanges();
    }
  }

  Widget _buildMembership(String userId) {
    return _TaskMembershipView(
      key: ValueKey(userId),
      currentUserId: userId,
      houseService: widget.houseService,
      taskService: widget.taskService,
    );
  }

  @override
  Widget build(BuildContext context) {
    final injectedUserId = widget.currentUserId;

    if (injectedUserId != null) {
      return _buildMembership(injectedUserId);
    }

    return StreamBuilder<User?>(
      stream: _authStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return const _TaskPage(
            body: _TaskMessageView(
              title: 'Oturum hatası',
              message: 'Oturum bilgisi alınamadı.',
              icon: Icons.error_outline,
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const _TaskPage(
            body: _TaskLoadingView(message: 'Oturum kontrol ediliyor...'),
          );
        }

        final user = snapshot.data;

        if (user == null) {
          return const _TaskPage(
            body: _TaskMessageView(
              title: 'Oturum açmanız gerekiyor',
              message:
                  'Görev yönetimini kullanmak için '
                  'giriş yapmalısınız.',
              icon: Icons.lock_outline,
            ),
          );
        }

        return _buildMembership(user.uid);
      },
    );
  }
}

// ==================================================
// 2. EV UYELIGI KONTROLU
// ==================================================

class _TaskMembershipView extends StatefulWidget {
  final String currentUserId;
  final HouseService? houseService;
  final TaskService? taskService;

  const _TaskMembershipView({
    super.key,
    required this.currentUserId,
    this.houseService,
    this.taskService,
  });

  @override
  State<_TaskMembershipView> createState() => _TaskMembershipViewState();
}

class _TaskMembershipViewState extends State<_TaskMembershipView> {
  late final HouseService _houseService;

  late Stream<String?> _houseIdStream;

  @override
  void initState() {
    super.initState();

    _houseService = widget.houseService ?? HouseService();

    _houseIdStream = _houseService.watchCurrentHouseId();
  }

  void _retry() {
    setState(() {
      _houseIdStream = _houseService.watchCurrentHouseId();
    });
  }

  Future<void> _openHouseManagement() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => HouseScreen(
          houseService: _houseService,
          currentUserId: widget.currentUserId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: _houseIdStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _TaskPage(
            body: _TaskMessageView(
              title: 'Ev üyeliği alınamadı',
              message:
                  'Ev üyeliği bilgileriniz yüklenirken '
                  'bir sorun oluştu.',
              icon: Icons.error_outline,
              actionLabel: 'Tekrar Dene',
              actionIcon: Icons.refresh,
              onAction: _retry,
            ),
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting ||
            snapshot.connectionState == ConnectionState.none) {
          return const _TaskPage(
            body: _TaskLoadingView(message: 'Ev üyeliği kontrol ediliyor...'),
          );
        }

        final houseId = snapshot.data;

        if (houseId == null || houseId.isEmpty) {
          return _TaskPage(
            body: _TaskMessageView(
              title: 'Henüz bir eviniz yok',
              message:
                  'Görev oluşturmak ve ev işlerini '
                  'paylaşmak için önce bir ev oluşturun '
                  'veya mevcut bir eve katılın.',
              icon: Icons.home_outlined,
              actionLabel: 'Ev Yönetimine Git',
              actionIcon: Icons.home_outlined,
              onAction: _openHouseManagement,
            ),
          );
        }

        return _TaskHouseView(
          key: ValueKey('${widget.currentUserId}/$houseId'),
          houseId: houseId,
          currentUserId: widget.currentUserId,
          houseService: _houseService,
          taskService: widget.taskService,
        );
      },
    );
  }
}

// ==================================================
// 3. EVE AIT GOREV YONETIMI
// ==================================================

class _TaskHouseView extends StatefulWidget {
  final String houseId;
  final String currentUserId;

  final HouseService houseService;
  final TaskService? taskService;

  const _TaskHouseView({
    super.key,
    required this.houseId,
    required this.currentUserId,
    required this.houseService,
    this.taskService,
  });

  @override
  State<_TaskHouseView> createState() => _TaskHouseViewState();
}

class _TaskHouseViewState extends State<_TaskHouseView> {
  late final TaskService _taskService;

  late Stream<HouseModel?> _houseStream;

  late Stream<List<HouseMemberModel>> _membersStream;

  late Stream<List<TaskModel>> _tasksStream;

  final Set<String> _busyTaskIds = <String>{};

  bool _isModalOpen = false;

  @override
  void initState() {
    super.initState();

    _taskService = widget.taskService ?? TaskService();

    _initializeStreams();
  }

  void _initializeStreams() {
    _houseStream = widget.houseService.watchHouse(widget.houseId);

    _membersStream = widget.houseService.watchMembers(widget.houseId);

    _tasksStream = _taskService.watchTasks(widget.houseId);
  }

  void _retry() {
    setState(() {
      _initializeStreams();
    });
  }

  // ==================================================
  // 4. ORTAK ISLEM VE YETKI KONTROLLERI
  // ==================================================

  bool _canManageTask(TaskModel task, HouseModel house) {
    return task.houseId == widget.houseId &&
        task.isPending &&
        (house.isOwner(widget.currentUserId) ||
            task.isCreatedBy(widget.currentUserId));
  }

  bool _canCompleteTask(TaskModel task) {
    return task.houseId == widget.houseId &&
        task.isPending &&
        task.isAssignedTo(widget.currentUserId);
  }

  bool _containsCurrentMember(List<HouseMemberModel> members) {
    return members.any(
      (member) =>
          member.houseId == widget.houseId &&
          member.userId == widget.currentUserId,
    );
  }

  void _ensureActiveScreen() {
    if (!mounted) {
      throw const TaskServiceException('Görev ekranı artık aktif değil.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  String _errorMessage(Object error) {
    if (error is TaskServiceException) {
      return error.message;
    }

    if (error is FormatException) {
      return error.message;
    }

    return 'İşlem gerçekleştirilemedi. '
        'Lütfen tekrar deneyin.';
  }

  bool _beginModal() {
    if (!mounted || _isModalOpen) {
      return false;
    }

    setState(() {
      _isModalOpen = true;
    });

    return true;
  }

  void _endModal() {
    if (!mounted) return;

    setState(() {
      _isModalOpen = false;
    });
  }

  // ==================================================
  // 5. YENI GOREV OLUSTURMA
  // ==================================================

  Future<void> _openCreateTask(List<HouseMemberModel> members) async {
    if (!_beginModal()) return;

    try {
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => TaskFormScreen(
            members: members,
            currentUserId: widget.currentUserId,
            onSave: (data) async {
              _ensureActiveScreen();

              await _taskService.createTask(
                houseId: widget.houseId,
                title: data.title,
                description: data.description,
                weight: data.weight,
                dueDate: data.dueDate,
                assignedTo: data.assignedTo,
              );
            },
          ),
        ),
      );

      if (saved == true) {
        _showMessage('Yeni görev oluşturuldu.');
      }
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      _endModal();
    }
  }

  // ==================================================
  // 6. GOREV DUZENLEME
  // ==================================================

  Future<void> _openEditTask(
    TaskModel task,
    HouseModel house,
    List<HouseMemberModel> members,
  ) async {
    if (!_canManageTask(task, house) ||
        _busyTaskIds.contains(task.id) ||
        !_beginModal()) {
      return;
    }

    try {
      final saved = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => TaskFormScreen(
            initialTask: task,
            members: members,
            currentUserId: widget.currentUserId,
            onSave: (data) async {
              _ensureActiveScreen();

              await _taskService.updateTask(
                houseId: widget.houseId,
                taskId: task.id,
                title: data.title,
                description: data.description,
                weight: data.weight,
                dueDate: data.dueDate,
              );
            },
          ),
        ),
      );

      if (saved == true) {
        _showMessage('Görev bilgileri güncellendi.');
      }
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      _endModal();
    }
  }

  // ==================================================
  // 7. GOREV ATAMA VE ATAMAYI KALDIRMA
  // ==================================================

  Future<void> _openAssignment(
    TaskModel task,
    HouseModel house,
    List<HouseMemberModel> members,
  ) async {
    if (!_canManageTask(task, house) ||
        _busyTaskIds.contains(task.id) ||
        !_beginModal()) {
      return;
    }

    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => TaskAssignmentDialog(
          task: task,
          members: members,
          currentUserId: widget.currentUserId,
          onSave: (userId) async {
            _ensureActiveScreen();

            if (userId == null) {
              await _taskService.unassignTask(
                houseId: widget.houseId,
                taskId: task.id,
              );
            } else {
              await _taskService.assignTask(
                houseId: widget.houseId,
                taskId: task.id,
                userId: userId,
              );
            }
          },
        ),
      );

      if (saved == true) {
        _showMessage('Görev ataması güncellendi.');
      }
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      _endModal();
    }
  }

  // ==================================================
  // AKILLI GOREV ATAMA
  // ==================================================

  Future<void> _openSmartAssignment(TaskModel task, HouseModel house) async {
    if (!_canManageTask(task, house) ||
        !task.isUnassigned ||
        !task.dueDate.isAfter(DateTime.now()) ||
        _busyTaskIds.contains(task.id) ||
        !_beginModal()) {
      return;
    }

    try {
      final saved = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (_) => SmartAssignmentDialog(
          currentUserId: widget.currentUserId,

          onLoad: () async {
            _ensureActiveScreen();

            return _taskService.previewSmartAssignment(
              houseId: widget.houseId,
              taskId: task.id,
            );
          },

          onConfirm: (preview) async {
            _ensureActiveScreen();

            await _taskService.confirmSmartAssignment(preview: preview);
          },
        ),
      );

      if (saved == true) {
        _showMessage('Görev akıllı atama ile başarıyla atandı.');
      }
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      _endModal();
    }
  }

  // ==================================================
  // 8. ISLEM ONAY PENCERESI
  // ==================================================

  Future<bool> _confirmAction({
    required String title,
    required String message,
    required String confirmLabel,
    bool destructive = false,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        final colors = Theme.of(dialogContext).colorScheme;

        return AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('İptal'),
            ),
            FilledButton(
              style: destructive
                  ? FilledButton.styleFrom(
                      backgroundColor: colors.error,
                      foregroundColor: colors.onError,
                    )
                  : null,
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              child: Text(confirmLabel),
            ),
          ],
        );
      },
    );

    return result == true;
  }

  // ==================================================
  // 9. GOREV ISLEMLERININ YURUTULMESI
  // ==================================================

  Future<void> _performTaskAction({
    required TaskModel task,
    required Future<void> Function() action,
    required String successMessage,
  }) async {
    if (!mounted || _busyTaskIds.contains(task.id)) {
      return;
    }

    setState(() {
      _busyTaskIds.add(task.id);
    });

    try {
      await action();

      _showMessage(successMessage);
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      if (mounted) {
        setState(() {
          _busyTaskIds.remove(task.id);
        });
      }
    }
  }

  // ==================================================
  // 10. GOREV SILME
  // ==================================================

  Future<void> _deleteTask(TaskModel task, HouseModel house) async {
    if (!_canManageTask(task, house) ||
        _busyTaskIds.contains(task.id) ||
        !_beginModal()) {
      return;
    }

    try {
      final confirmed = await _confirmAction(
        title: 'Görevi Sil',
        message:
            '"${task.title}" görevini silmek '
            'istediğinizden emin misiniz?\n\n'
            'Bu işlem geri alınamaz.',
        confirmLabel: 'Sil',
        destructive: true,
      );

      if (!mounted || !confirmed) return;

      await _performTaskAction(
        task: task,
        action: () =>
            _taskService.deleteTask(houseId: widget.houseId, taskId: task.id),
        successMessage: 'Görev silindi.',
      );
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      _endModal();
    }
  }

  // ==================================================
  // 11. GOREV TAMAMLAMA
  // ==================================================

  Future<void> _completeTask(TaskModel task) async {
    if (!_canCompleteTask(task) ||
        _busyTaskIds.contains(task.id) ||
        !_beginModal()) {
      return;
    }

    try {
      final confirmed = await _confirmAction(
        title: 'Görevi Tamamla',
        message:
            '"${task.title}" görevini tamamlandı '
            'olarak işaretlemek istiyor musunuz?\n\n'
            'Tamamlanan görevler daha sonra '
            'değiştirilemez veya silinemez.',
        confirmLabel: 'Tamamla',
      );

      if (!mounted || !confirmed) return;

      await _performTaskAction(
        task: task,
        action: () =>
            _taskService.completeTask(houseId: widget.houseId, taskId: task.id),
        successMessage: 'Tebrikler! Görev tamamlandı.',
      );
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      _endModal();
    }
  }

  // ==================================================
  // 12. YUKLENME VE HATA EKRANLARI
  // ==================================================

  bool _isWaiting<T>(AsyncSnapshot<T> snapshot) {
    return snapshot.connectionState == ConnectionState.waiting ||
        snapshot.connectionState == ConnectionState.none;
  }

  Widget _loadingPage(String message) {
    return _TaskPage(body: _TaskLoadingView(message: message));
  }

  Widget _errorPage(String message) {
    return _TaskPage(
      body: _TaskMessageView(
        title: 'Bir sorun oluştu',
        message: message,
        icon: Icons.error_outline,
        actionLabel: 'Tekrar Dene',
        actionIcon: Icons.refresh,
        onAction: _retry,
      ),
    );
  }

  // ==================================================
  // 13. GOREVLERIN LISTELENMESI
  // ==================================================

  Widget _buildTasksView(HouseModel house, List<HouseMemberModel> members) {
    return StreamBuilder<List<TaskModel>>(
      stream: _tasksStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _errorPage('Görevler yüklenemedi.');
        }

        if (_isWaiting(snapshot)) {
          return _loadingPage('Görevler yükleniyor...');
        }

        final tasks = snapshot.data ?? <TaskModel>[];

        return _TaskPage(
          body: TaskListView(
            tasks: tasks,
            members: members,
            currentUserId: widget.currentUserId,
            isHouseOwner: house.isOwner(widget.currentUserId),
            busyTaskIds: Set<String>.unmodifiable(_busyTaskIds),
            onCreateTask: () {
              _openCreateTask(members);
            },
            onEditTask: (task) {
              _openEditTask(task, house, members);
            },
            onAssignTask: (task) {
              _openAssignment(task, house, members);
            },
            onSmartAssignTask: (task) {
              _openSmartAssignment(task, house);
            },
            onDeleteTask: (task) {
              _deleteTask(task, house);
            },
            onCompleteTask: (task) {
              _completeTask(task);
            },
          ),

          floatingActionButton: FloatingActionButton.extended(
            heroTag: 'create-task-fab',
            onPressed: _isModalOpen
                ? null
                : () {
                    _openCreateTask(members);
                  },
            icon: const Icon(Icons.add),
            label: const Text('Yeni Görev'),
          ),
        );
      },
    );
  }

  // ==================================================
  // 14. EV UYELERININ YUKLENMESI
  // ==================================================

  Widget _buildMembersView(HouseModel house) {
    return StreamBuilder<List<HouseMemberModel>>(
      stream: _membersStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _errorPage('Ev üyeleri yüklenemedi.');
        }

        if (_isWaiting(snapshot)) {
          return _loadingPage('Ev üyeleri yükleniyor...');
        }

        final members = snapshot.data ?? <HouseMemberModel>[];

        if (!_containsCurrentMember(members)) {
          return _errorPage('Ev üyeliğiniz doğrulanamadı.');
        }

        return _buildTasksView(house, members);
      },
    );
  }

  // ==================================================
  // 15. EV BILGILERININ YUKLENMESI
  // ==================================================

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<HouseModel?>(
      stream: _houseStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _errorPage('Ev bilgileri yüklenemedi.');
        }

        if (_isWaiting(snapshot)) {
          return _loadingPage('Ev bilgileri yükleniyor...');
        }

        final house = snapshot.data;

        if (house == null) {
          return _errorPage('Ev bilgileri bulunamadı.');
        }

        return _buildMembersView(house);
      },
    );
  }
}

// ==================================================
// 16. ORTAK GOREV SAYFASI
// ==================================================

class _TaskPage extends StatelessWidget {
  final Widget body;
  final Widget? floatingActionButton;

  const _TaskPage({required this.body, this.floatingActionButton});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Görevler'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(child: body),
      floatingActionButton: floatingActionButton,
    );
  }
}

// ==================================================
// 17. YUKLENME BILESENI
// ==================================================

class _TaskLoadingView extends StatelessWidget {
  final String message;

  const _TaskLoadingView({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 20),
            Text(
              message,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

// ==================================================
// 18. BILGILENDIRME VE HATA BILESENI
// ==================================================

class _TaskMessageView extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;

  final String? actionLabel;
  final IconData? actionIcon;
  final VoidCallback? onAction;

  const _TaskMessageView({
    required this.title,
    required this.message,
    required this.icon,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: colors.primary.withValues(alpha: 0.10),
                borderRadius: BorderRadius.circular(28),
              ),
              child: Icon(icon, size: 44, color: colors.primary),
            ),

            const SizedBox(height: 24),

            Text(
              title,
              style: theme.textTheme.titleLarge,
              textAlign: TextAlign.center,
            ),

            const SizedBox(height: 12),

            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),

            if (onAction != null && actionLabel != null) ...[
              const SizedBox(height: 24),

              ElevatedButton.icon(
                onPressed: onAction,
                icon: Icon(actionIcon ?? Icons.arrow_forward),
                label: Text(actionLabel!),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

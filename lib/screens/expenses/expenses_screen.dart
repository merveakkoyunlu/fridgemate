import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../models/expense_model.dart';
import '../../models/house_member_model.dart';

import '../../services/expense_service.dart';
import '../../services/house_service.dart';

import '../../widgets/module_placeholder.dart';

import 'expense_list_view.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  Stream<User?>? _authStream;

  @override
  void initState() {
    super.initState();

    if (Firebase.apps.isNotEmpty) {
      _authStream = FirebaseAuth.instance.authStateChanges();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Firebase olmayan mevcut navigasyon testlerini korur.
    if (_authStream == null) {
      return const ModulePlaceholder(
        title: 'Giderler',
        heading: 'Gider Yönetimi',
        description: 'Ortak harcamaları ve borçları takip edin.',
        icon: Icons.account_balance_wallet_outlined,
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Gider Yönetimi')),
      body: StreamBuilder<User?>(
        stream: _authStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const _ExpenseMessage(
              icon: Icons.error_outline,
              message: 'Oturum bilgisi alınamadı.',
            );
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final user = snapshot.data;

          if (user == null) {
            return const _ExpenseMessage(
              icon: Icons.lock_outline,
              message: 'Giderleri görmek için giriş yapmalısınız.',
            );
          }

          return _ExpenseMembershipView(
            key: ValueKey(user.uid),
            userId: user.uid,
          );
        },
      ),
    );
  }
}

class _ExpenseMembershipView extends StatefulWidget {
  final String userId;

  const _ExpenseMembershipView({super.key, required this.userId});

  @override
  State<_ExpenseMembershipView> createState() => _ExpenseMembershipViewState();
}

class _ExpenseMembershipViewState extends State<_ExpenseMembershipView> {
  late final HouseService _houseService;
  late Stream<String?> _houseIdStream;

  @override
  void initState() {
    super.initState();

    _houseService = HouseService();
    _houseIdStream = _houseService.watchCurrentHouseId();
  }

  void _retry() {
    setState(() {
      _houseIdStream = _houseService.watchCurrentHouseId();
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: _houseIdStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ExpenseMessage(
            icon: Icons.error_outline,
            message: 'Ev üyeliği bilgisi alınamadı.',
            onRetry: _retry,
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final houseId = snapshot.data;

        if (houseId == null || houseId.isEmpty) {
          return const _ExpenseMessage(
            icon: Icons.home_outlined,
            message:
                'Gider yönetimini kullanmak için '
                'bir ortak eve katılmalısınız.',
          );
        }

        return _ExpenseHouseView(
          key: ValueKey('${widget.userId}:$houseId'),
          userId: widget.userId,
          houseId: houseId,
          houseService: _houseService,
        );
      },
    );
  }
}

class _ExpenseHouseView extends StatefulWidget {
  final String userId;
  final String houseId;
  final HouseService houseService;

  const _ExpenseHouseView({
    super.key,
    required this.userId,
    required this.houseId,
    required this.houseService,
  });

  @override
  State<_ExpenseHouseView> createState() => _ExpenseHouseViewState();
}

class _ExpenseHouseViewState extends State<_ExpenseHouseView> {
  late final ExpenseService _expenseService;

  late Stream<List<HouseMemberModel>> _membersStream;
  late Stream<List<ExpenseModel>> _expensesStream;

  @override
  void initState() {
    super.initState();

    _expenseService = ExpenseService();

    _membersStream = widget.houseService.watchMembers(widget.houseId);

    _expensesStream = _expenseService.watchExpenses(widget.houseId);
  }

  void _retryMembers() {
    setState(() {
      _membersStream = widget.houseService.watchMembers(widget.houseId);

      _expensesStream = _expenseService.watchExpenses(widget.houseId);
    });
  }

  void _retryExpenses() {
    setState(() {
      _expensesStream = _expenseService.watchExpenses(widget.houseId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<HouseMemberModel>>(
      stream: _membersStream,
      builder: (context, membersSnapshot) {
        if (membersSnapshot.hasError) {
          return _ExpenseMessage(
            icon: Icons.error_outline,
            message: 'Ev üyeleri yüklenemedi.',
            onRetry: _retryMembers,
          );
        }

        if (membersSnapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final members = membersSnapshot.data ?? [];

        final isMember = members.any(
          (member) => member.userId == widget.userId,
        );

        if (!isMember) {
          return const _ExpenseMessage(
            icon: Icons.lock_outline,
            message: 'Bu evin giderlerine erişim yetkiniz yok.',
          );
        }

        return StreamBuilder<List<ExpenseModel>>(
          stream: _expensesStream,
          builder: (context, expensesSnapshot) {
            if (expensesSnapshot.hasError) {
              return _ExpenseMessage(
                icon: Icons.error_outline,
                message: 'Giderler yüklenemedi.',
                onRetry: _retryExpenses,
              );
            }

            if (expensesSnapshot.connectionState == ConnectionState.waiting ||
                !expensesSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }

            return ExpenseListView(
              expenses: expensesSnapshot.data!,
              members: members,
            );
          },
        );
      },
    );
  }
}

class _ExpenseMessage extends StatelessWidget {
  final IconData icon;
  final String message;
  final VoidCallback? onRetry;

  const _ExpenseMessage({
    required this.icon,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: theme.colorScheme.primary),
            const SizedBox(height: 16),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar Dene'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../models/expense_model.dart';
import '../../models/house_member_model.dart';

import '../../services/expense_service.dart';
import '../../services/house_service.dart';

import '../../widgets/module_placeholder.dart';

import 'expense_list_view.dart';
import 'expense_form_dialog.dart';
import 'settlement_debt_view.dart';
import 'expense_analysis_view.dart';
import 'upcoming_bill_view.dart';
import '../../core/theme/app_colors.dart';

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
      backgroundColor: const Color(0xFFF8F6FC),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF8F6FC),
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'Gider Yönetimi',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
            color: Color(0xFF29106A),
          ),
        ),
      ),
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
  int _selectedTab = 0;
  bool _showUpcomingBills = false;

  late final ExpenseService _expenseService;

  late Stream<List<HouseMemberModel>> _membersStream;
  late Stream<List<ExpenseModel>> _expensesStream;

  bool _deleting = false;

  // Yeni gider ekleme formunu açar.
  Future<void> _addExpense(
    List<HouseMemberModel> members,
    ExpenseCategory? category,
  ) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return ExpenseFormDialog(
          members: members,
          currentUserId: widget.userId,
          initialCategory: category,
          onSave: (data) async {
            await _expenseService.addExpense(
              houseId: widget.houseId,
              title: data.title,
              category: data.category,
              billType: data.billType,
              amountKurus: data.amountKurus,
              paidBy: data.paidBy,
              participantIds: data.participantIds,
              expenseDate: data.expenseDate,
              dueDate: data.dueDate,
            );
          },
        );
      },
    );
  }

  // Mevcut gideri düzenleme formunu açar.
  Future<void> _editExpense(
    List<HouseMemberModel> members,
    ExpenseModel expense,
  ) async {
    final memberIds = members.map((member) => member.userId).toSet();

    if (!memberIds.contains(expense.paidBy) ||
        !memberIds.containsAll(expense.participantIds)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Eski ev üyelerine ait giderler şu anda düzenlenemez.'),
        ),
      );

      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) {
        return ExpenseFormDialog(
          members: members,
          currentUserId: widget.userId,
          expense: expense,
          onSave: (data) async {
            await _expenseService.updateExpense(
              houseId: widget.houseId,
              expenseId: expense.id,
              title: data.title,
              category: data.category,
              billType: data.billType,
              amountKurus: data.amountKurus,
              paidBy: data.paidBy,
              participantIds: data.participantIds,
              expenseDate: data.expenseDate,
              dueDate: data.dueDate,
            );
          },
        );
      },
    );
  }

  // Kullanıcı onayıyla gideri siler.
  Future<void> _deleteExpense(ExpenseModel expense) async {
    if (_deleting) return;

    setState(() {
      _deleting = true;
    });

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Gideri Sil'),
            content: Text(
              '"${expense.title}" adlı gideri silmek '
              'istediğinizden emin misiniz?\n\n'
              'Bu işlem borç ve alacak hesaplarını '
              'değiştirecektir.',
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.of(context).pop(false);
                },
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop(true);
                },
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                child: const Text('Sil'),
              ),
            ],
          );
        },
      );

      if (!mounted || confirmed != true) return;

      await _expenseService.deleteExpense(
        houseId: widget.houseId,
        expenseId: expense.id,
      );

      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Gider başarıyla silindi.')));
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            error is ExpenseServiceException
                ? error.message
                : 'Gider silinemedi. Lütfen tekrar deneyin.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _deleting = false;
        });
      }
    }
  }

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

  // Gider yönetimi sekmelerini oluşturur.
  Widget _buildTab({required String label, required int index}) {
    final selected = _selectedTab == index;

    return Expanded(
      child: ChoiceChip(
        label: Center(
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(label)),
        ),
        selected: selected,
        showCheckmark: false,
        selectedColor: AppColors.primary,
        backgroundColor: Colors.transparent,
        disabledColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        pressElevation: 0,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: BorderSide.none,
        ),
        side: BorderSide.none,
        labelStyle: TextStyle(
          color: selected ? Colors.white : AppColors.primaryDark,
          fontSize: 14,
          fontWeight: FontWeight.w600,
        ),
        onSelected: (_) {
          setState(() {
            _selectedTab = index;
          });
        },
      ),
    );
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

            final expenses = expensesSnapshot.data!;

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.softLavender,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Row(
                      children: [
                        _buildTab(label: 'Harcamalar', index: 0),

                        const SizedBox(width: 4),

                        _buildTab(label: 'Borçlar', index: 1),

                        const SizedBox(width: 4),

                        _buildTab(label: 'Analiz', index: 2),
                      ],
                    ),
                  ),
                ),

                Expanded(
                  child: IndexedStack(
                    index: _selectedTab,
                    children: [
                      Column(
                        children: [
                          if (_showUpcomingBills)
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 4,
                              ),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: TextButton.icon(
                                  onPressed: () {
                                    setState(() {
                                      _showUpcomingBills = false;
                                    });
                                  },
                                  icon: const Icon(Icons.arrow_back, size: 20),
                                  label: const Text('Harcamalara Dön'),
                                  style: TextButton.styleFrom(
                                    foregroundColor: AppColors.primaryDark,
                                  ),
                                ),
                              ),
                            ),

                          Expanded(
                            child: _showUpcomingBills
                                ? UpcomingBillView(
                                    houseId: widget.houseId,
                                    currentUserId: widget.userId,
                                    members: members,
                                  )
                                : ExpenseListView(
                                    expenses: expenses,
                                    members: members,
                                    currentUserId: widget.userId,
                                    onShowUpcomingBills: () {
                                      setState(() {
                                        _showUpcomingBills = true;
                                      });
                                    },
                                    onAdd: (category) {
                                      if (!_deleting) {
                                        _addExpense(members, category);
                                      }
                                    },
                                    onEdit: (expense) {
                                      if (!_deleting) {
                                        _editExpense(members, expense);
                                      }
                                    },
                                    onDelete: _deleteExpense,
                                  ),
                          ),
                        ],
                      ),

                      SettlementDebtView(
                        houseId: widget.houseId,
                        currentUserId: widget.userId,
                        expenses: expenses,
                        members: members,
                      ),

                      ExpenseAnalysisView(
                        houseId: widget.houseId,
                        currentUserId: widget.userId,
                        expenses: expenses,
                        members: members,
                      ),
                    ],
                  ),
                ),
              ],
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

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../../models/house_member_model.dart';
import '../../models/shopping_item_model.dart';
import '../../services/house_service.dart';
import '../../services/shopping_service.dart';
import 'shopping_item_form.dart';

enum _ShoppingFilter { all, pending, purchased }

enum _ItemAction { edit, delete }

class ShoppingScreen extends StatefulWidget {
  const ShoppingScreen({super.key});

  @override
  State<ShoppingScreen> createState() => _ShoppingScreenState();
}

class _ShoppingScreenState extends State<ShoppingScreen> {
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
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Alışveriş'), centerTitle: true),
      body: _authStream == null
          ? const _ShoppingMessage(
              icon: Icons.shopping_cart_outlined,
              title: 'Alışveriş Listesi',
              message: 'Ortak alışveriş listeniz için giriş yapın.',
            )
          : StreamBuilder<User?>(
              stream: _authStream,
              initialData: FirebaseAuth.instance.currentUser,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return const _ShoppingMessage(
                    icon: Icons.error_outline,
                    title: 'Bir Sorun Oluştu',
                    message: 'Oturum bilgisi alınamadı.',
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting &&
                    snapshot.data == null) {
                  return const Center(child: CircularProgressIndicator());
                }

                final user = snapshot.data;

                if (user == null) {
                  return const _ShoppingMessage(
                    icon: Icons.login,
                    title: 'Giriş Yapmalısınız',
                    message:
                        'Alışveriş listenizi görüntülemek için giriş yapın.',
                  );
                }

                return _ShoppingMembership(
                  key: ValueKey(user.uid),
                  userId: user.uid,
                );
              },
            ),
    );
  }
}

class _ShoppingMembership extends StatefulWidget {
  final String userId;

  const _ShoppingMembership({super.key, required this.userId});

  @override
  State<_ShoppingMembership> createState() => _ShoppingMembershipState();
}

class _ShoppingMembershipState extends State<_ShoppingMembership> {
  late final HouseService _houseService;
  late Stream<String?> _houseStream;

  @override
  void initState() {
    super.initState();

    _houseService = HouseService();
    _houseStream = _watchHouse();
  }

  Stream<String?> _watchHouse() async* {
    yield* _houseService.watchCurrentHouseId();
  }

  void _retry() {
    setState(() {
      _houseStream = _watchHouse();
    });
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<String?>(
      stream: _houseStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ShoppingMessage(
            icon: Icons.cloud_off_outlined,
            title: 'Ev Bilgisi Alınamadı',
            message: 'Bağlantınızı kontrol edip tekrar deneyin.',
            onRetry: _retry,
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final houseId = snapshot.data;

        if (houseId == null) {
          return const _ShoppingMessage(
            icon: Icons.home_outlined,
            title: 'Henüz Bir Eviniz Yok',
            message: 'Ortak alışveriş listesi oluşturmak için Ana Sayfa üzerinden bir ev oluşturun veya mevcut bir eve katılın.',
          );
        }

        return _ShoppingHouseView(
          key: ValueKey('${widget.userId}-$houseId'),
          houseId: houseId,
          userId: widget.userId,
          houseService: _houseService,
        );
      },
    );
  }
}

class _ShoppingHouseView extends StatefulWidget {
  final String houseId;
  final String userId;
  final HouseService houseService;

  const _ShoppingHouseView({
    super.key,
    required this.houseId,
    required this.userId,
    required this.houseService,
  });

  @override
  State<_ShoppingHouseView> createState() => _ShoppingHouseViewState();
}

class _ShoppingHouseViewState extends State<_ShoppingHouseView> {
  late final ShoppingService _shoppingService;

  late Stream<List<ShoppingItemModel>> _itemsStream;

  late final Stream<List<HouseMemberModel>> _membersStream;

  final _searchController = TextEditingController();

  _ShoppingFilter _filter = _ShoppingFilter.all;

  String _search = '';
  bool _busy = false;

  @override
  void initState() {
    super.initState();

    _shoppingService = ShoppingService();

    _itemsStream = _watchItems();

    _membersStream = widget.houseService.watchMembers(widget.houseId);
  }

  @override
  void dispose() {
    _searchController.dispose();

    super.dispose();
  }

  Stream<List<ShoppingItemModel>> _watchItems() async* {
    yield* _shoppingService.watchItems(widget.houseId);
  }

  void _retry() {
    setState(() {
      _itemsStream = _watchItems();
    });
  }

  String _normalize(String value) {
    return value.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase().trim();
  }

  List<ShoppingItemModel> _filterItems(List<ShoppingItemModel> items) {
    final query = _normalize(_search);

    return items.where((item) {
      if (_filter == _ShoppingFilter.pending && item.purchased) {
        return false;
      }

      if (_filter == _ShoppingFilter.purchased && !item.purchased) {
        return false;
      }

      if (query.isEmpty) {
        return true;
      }

      return _normalize(item.name).contains(query) ||
          _normalize(item.quantity).contains(query);
    }).toList();
  }

  void _showMessage(String message) {
    if (!mounted) {
      return;
    }

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _errorMessage(Object error) {
    if (error is ShoppingServiceException) {
      return error.message;
    }

    if (error is FormatException) {
      return error.message.toString();
    }

    if (error is FirebaseException) {
      switch (error.code) {
        case 'permission-denied':
          return 'Bu alışveriş işlemi için yetkiniz yok.';
        case 'unavailable':
          return 'Bağlantı sağlanamadı. Tekrar deneyin.';
        case 'not-found':
          return 'Ürün artık listede bulunmuyor.';
      }
    }

    return 'İşlem gerçekleştirilemedi. Lütfen tekrar deneyin.';
  }

  // Ayni anda birden fazla yazma islemini engeller.
  Future<void> _runWrite(
    Future<void> Function() operation,
    String successMessage,
  ) async {
    if (!mounted || _busy) {
      return;
    }

    if (FirebaseAuth.instance.currentUser?.uid != widget.userId) {
      _showMessage('Kullanıcı oturumu değişti.');
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      await operation();

      _showMessage(successMessage);
    } catch (error) {
      _showMessage(_errorMessage(error));
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // Ekleme ve duzenleme formunu acar.
  Future<void> _openForm({ShoppingItemModel? item}) async {
    if (_busy) {
      return;
    }

    final result = await showDialog<ShoppingItemInput>(
      context: context,
      builder: (_) => ShoppingItemForm(item: item),
    );

    if (!mounted || result == null) {
      return;
    }

    if (item == null) {
      await _runWrite(() async {
        await _shoppingService.addItem(
          houseId: widget.houseId,
          name: result.name,
          quantity: result.quantity,
        );
      }, 'Ürün alışveriş listesine eklendi.');
    } else {
      await _runWrite(
        () => _shoppingService.updateItem(
          houseId: widget.houseId,
          itemId: item.id,
          name: result.name,
          quantity: result.quantity,
        ),
        'Ürün bilgileri güncellendi.',
      );
    }
  }

  Future<void> _setPurchased(ShoppingItemModel item, bool purchased) async {
    await _runWrite(
      () => _shoppingService.setPurchased(
        houseId: widget.houseId,
        itemId: item.id,
        purchased: purchased,
      ),
      purchased
          ? '${item.name} alındı olarak işaretlendi.'
          : '${item.name} tekrar alışveriş listesine alındı.',
    );
  }

  Future<void> _deleteItem(ShoppingItemModel item) async {
    if (_busy) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Ürünü Sil'),
          content: Text(
            '${item.name} ortak alışveriş listesinden silinsin mi?',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Vazgeç'),
            ),
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              style: TextButton.styleFrom(foregroundColor: AppColors.error),
              child: const Text('Sil'),
            ),
          ],
        );
      },
    );

    if (!mounted || confirmed != true) {
      return;
    }

    await _runWrite(
      () =>
          _shoppingService.deleteItem(houseId: widget.houseId, itemId: item.id),
      'Ürün alışveriş listesinden silindi.',
    );
  }

  Widget _buildSummary(List<ShoppingItemModel> items) {
    final total = items.length;

    final purchased = items.where((item) => item.purchased).length;

    final pending = total - purchased;

    final progress = total == 0 ? 0.0 : purchased / total;

    final percentage = (progress * 100).round();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'ORTAK ALIŞVERİŞ LİSTESİ',
                      style: TextStyle(
                        color: AppColors.textOnPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      total == 0
                          ? 'Listeniz hazır'
                          : pending == 0
                          ? 'Alışveriş tamamlandı!'
                          : '$pending ürün kaldı',
                      style: const TextStyle(
                        color: AppColors.textOnPrimary,
                        fontSize: 25,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Evinizin ihtiyaçlarını birlikte yönetin.',
                      style: TextStyle(
                        color: AppColors.softLavender,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: AppColors.secondary,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Icon(
                  Icons.shopping_basket_outlined,
                  color: Colors.white,
                  size: 32,
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(child: _buildStat('Toplam', total)),
              const SizedBox(width: 8),
              Expanded(child: _buildStat('Bekleyen', pending)),
              const SizedBox(width: 8),
              Expanded(child: _buildStat('Alındı', purchased)),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Alışveriş ilerlemesi',
                  style: TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
              Text(
                '%$percentage',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(20),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: AppColors.secondary,
              color: Colors.white,
              semanticsLabel: 'Alışveriş ilerlemesi',
              semanticsValue: (progress * 100).toStringAsFixed(1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStat(String label, int value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 13),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            '$value',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(color: Colors.white, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildSearch() {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() {
          _search = value;
        });
      },
      decoration: InputDecoration(
        hintText: 'Listede ürün ara...',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: _search.isEmpty
            ? null
            : IconButton(
                tooltip: 'Aramayı temizle',
                onPressed: () {
                  _searchController.clear();

                  setState(() {
                    _search = '';
                  });
                },
                icon: const Icon(Icons.close),
              ),
      ),
    );
  }

  Widget _buildFilters(List<ShoppingItemModel> items) {
    final purchased = items.where((item) => item.purchased).length;

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _buildFilterChip('Tümü (${items.length})', _ShoppingFilter.all),
        _buildFilterChip(
          'Bekleyen (${items.length - purchased})',
          _ShoppingFilter.pending,
        ),
        _buildFilterChip('Alındı ($purchased)', _ShoppingFilter.purchased),
      ],
    );
  }

  Widget _buildFilterChip(String label, _ShoppingFilter filter) {
    final selected = _filter == filter;

    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      selectedColor: AppColors.lightLavender,
      backgroundColor: AppColors.surface,
      labelStyle: TextStyle(
        color: selected ? AppColors.primaryDark : AppColors.textSecondary,
        fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
      ),
      side: const BorderSide(color: AppColors.border),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      onSelected: (_) {
        setState(() {
          _filter = filter;
        });
      },
    );
  }

  String _creatorName(ShoppingItemModel item, Map<String, String> memberNames) {
    final name = memberNames[item.createdBy] ?? 'Ev üyesi';

    if (item.createdBy == widget.userId) {
      return '$name (Siz)';
    }

    return name;
  }

  Widget _buildItemCard(
    ShoppingItemModel item,
    Map<String, String> memberNames,
  ) {
    return Card(
      key: ValueKey('shopping-item-${item.id}'),
      color: item.purchased ? AppColors.softLavender : AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: AppColors.lightLavender,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    item.purchased
                        ? Icons.check_circle_outline
                        : Icons.shopping_basket_outlined,
                    color: AppColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: item.purchased
                              ? AppColors.textSecondary
                              : AppColors.textPrimary,
                          decoration: item.purchased
                              ? TextDecoration.lineThrough
                              : TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.quantity,
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ),
                Checkbox(
                  value: item.purchased,
                  activeColor: AppColors.primary,
                  onChanged: _busy
                      ? null
                      : (value) {
                          if (value != null) {
                            _setPurchased(item, value);
                          }
                        },
                ),
                PopupMenuButton<_ItemAction>(
                  enabled: !_busy,
                  tooltip: 'Ürün işlemleri',
                  onSelected: (action) {
                    switch (action) {
                      case _ItemAction.edit:
                        _openForm(item: item);
                        break;
                      case _ItemAction.delete:
                        _deleteItem(item);
                        break;
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: _ItemAction.edit,
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, color: AppColors.primary),
                          SizedBox(width: 10),
                          Text('Düzenle'),
                        ],
                      ),
                    ),
                    PopupMenuItem(
                      value: _ItemAction.delete,
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, color: AppColors.error),
                          SizedBox(width: 10),
                          Text('Sil', style: TextStyle(color: AppColors.error)),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const Divider(height: 24),
            Row(
              children: [
                const Icon(
                  Icons.person_outline,
                  size: 16,
                  color: AppColors.textHint,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Ekleyen: ${_creatorName(item, memberNames)}',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: item.purchased
                        ? AppColors.successLight
                        : AppColors.softLavender,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    item.statusLabel,
                    style: TextStyle(
                      color: item.purchased
                          ? AppColors.success
                          : AppColors.primaryDark,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title, int count) {
    return Padding(
      padding: const EdgeInsets.only(top: 12, bottom: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          Text(
            '$count ürün',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyList(bool listIsEmpty) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: AppColors.softLavender,
              shape: BoxShape.circle,
            ),
            child: Icon(
              listIsEmpty ? Icons.shopping_cart_outlined : Icons.search_off,
              size: 42,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            listIsEmpty ? 'Alışveriş Listeniz Boş' : 'Ürün Bulunamadı',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Text(
            listIsEmpty
                ? 'İlk ürünü ekleyerek ortak alışveriş listenizi oluşturmaya başlayın.'
                : 'Arama veya filtre seçiminizi değiştirebilirsiniz.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _buildList(
    List<ShoppingItemModel> items,
    Map<String, String> memberNames,
  ) {
    final filteredItems = _filterItems(items);

    final pendingItems = filteredItems
        .where((item) => !item.purchased)
        .toList();

    final purchasedItems = filteredItems
        .where((item) => item.purchased)
        .toList();

    return Column(
      children: [
        if (_busy) const LinearProgressIndicator(minHeight: 3),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            children: [
              _buildSummary(items),
              const SizedBox(height: 18),
              _buildSearch(),
              const SizedBox(height: 12),
              _buildFilters(items),
              const SizedBox(height: 8),
              if (filteredItems.isEmpty) _buildEmptyList(items.isEmpty),
              if (pendingItems.isNotEmpty) ...[
                _buildSectionTitle('Alınacak Ürünler', pendingItems.length),
                ...pendingItems.map(
                  (item) => _buildItemCard(item, memberNames),
                ),
              ],
              if (purchasedItems.isNotEmpty) ...[
                _buildSectionTitle('Alınan Ürünler', purchasedItems.length),
                ...purchasedItems.map(
                  (item) => _buildItemCard(item, memberNames),
                ),
              ],
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _busy ? null : () => _openForm(),
              icon: const Icon(Icons.add),
              label: const Text('Yeni Ürün Ekle'),
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ShoppingItemModel>>(
      stream: _itemsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _ShoppingMessage(
            icon: Icons.cloud_off_outlined,
            title: 'Alışveriş Listesi Yüklenemedi',
            message: _errorMessage(snapshot.error!),
            onRetry: _retry,
          );
        }

        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (!snapshot.hasData) {
          return _ShoppingMessage(
            icon: Icons.error_outline,
            title: 'Liste Alınamadı',
            message: 'Alışveriş bilgileri alınamadı.',
            onRetry: _retry,
          );
        }

        final items = snapshot.data!;

        return StreamBuilder<List<HouseMemberModel>>(
          stream: _membersStream,
          builder: (context, memberSnapshot) {
            final members = memberSnapshot.data ?? <HouseMemberModel>[];

            final memberNames = {
              for (final member in members) member.userId: member.displayName,
            };

            return _buildList(items, memberNames);
          },
        );
      },
    );
  }
}

class _ShoppingMessage extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;
  final VoidCallback? onRetry;

  const _ShoppingMessage({
    required this.icon,
    required this.title,
    required this.message,
    this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(26),
              decoration: const BoxDecoration(
                color: AppColors.lightLavender,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 50, color: AppColors.primary),
            ),
            const SizedBox(height: 24),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 24),
              ElevatedButton.icon(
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

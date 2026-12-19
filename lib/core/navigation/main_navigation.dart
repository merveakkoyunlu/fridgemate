import 'package:material_ui/material_ui.dart';

class MainNavigation extends StatefulWidget {
  final Widget homeScreen;
  final Widget tasksScreen;
  final Widget shoppingScreen;
  final Widget expensesScreen;
  final Widget roommateScreen;

  // Görevler sekmesine geçiş yap.
  static void openTasks(BuildContext context) {
    final state =
    context.findAncestorStateOfType<_MainNavigationState>();

    state?._onDestinationSelected(1);
  }

  const MainNavigation({
    super.key,
    required this.homeScreen,
    required this.tasksScreen,
    required this.shoppingScreen,
    required this.expensesScreen,
    required this.roommateScreen,
  });

  @override
  State<MainNavigation> createState() => _MainNavigationState();
}

class _MainNavigationState extends State<MainNavigation> {
  // Baslangicta ana sayfa secili olacak.
  int _selectedIndex = 0;

  // Alt menu secimini guncelleme
  void _onDestinationSelected(int index) {
    if (_selectedIndex == index) return;

    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // Ekranlar arasinda gecis yaparken
      // ekran durumlarini koru.
      body: IndexedStack(
        index: _selectedIndex,
        children: [
          widget.homeScreen,
          widget.tasksScreen,
          widget.shoppingScreen,
          widget.expensesScreen,
          widget.roommateScreen,
        ],
      ),

      // Merkezi alt navigasyon menusu
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _onDestinationSelected,

        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Ana Sayfa',
          ),

          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Görevler',
          ),

          NavigationDestination(
            icon: Icon(Icons.shopping_cart_outlined),
            selectedIcon: Icon(Icons.shopping_cart),
            label: 'Alışveriş',
          ),

          NavigationDestination(
            icon: Icon(Icons.account_balance_wallet_outlined),
            selectedIcon: Icon(Icons.account_balance_wallet),
            label: 'Giderler',
          ),

          NavigationDestination(
            icon: Icon(Icons.people_outline),
            selectedIcon: Icon(Icons.people),
            label: 'Ev Arkadaşı',
          ),
        ],
      ),
    );
  }
}
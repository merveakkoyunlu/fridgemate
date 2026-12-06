import 'package:material_ui/material_ui.dart';

import '../../core/navigation/main_navigation.dart';

import '../tasks/tasks_screen.dart';
import '../shopping/shopping_screen.dart';
import '../expenses/expenses_screen.dart';
import '../roommate/roommate_screen.dart';

import 'home_screen.dart';

class MainScreen extends StatelessWidget {
  final Widget roommateScreen;

  const MainScreen({super.key, this.roommateScreen = const RoommateScreen()});

  @override
  Widget build(BuildContext context) {
    return MainNavigation(
      // Ana sayfa
      homeScreen: const HomeScreen(),

      // Gorev yonetimi
      tasksScreen: const TasksScreen(),

      // Alisveris yonetimi
      shoppingScreen: const ShoppingScreen(),

      // Gider yonetimi
      expensesScreen: const ExpensesScreen(),

      // Ev arkadasi yonetimi
      roommateScreen: roommateScreen,
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../core/navigation/main_navigation.dart';

import '../tasks/tasks_screen.dart';
import '../shopping/shopping_screen.dart';
import '../expenses/expenses_screen.dart';
import '../roommate/roommate_screen.dart';

import 'home_screen.dart';

class MainScreen extends StatelessWidget {
  const MainScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const MainNavigation(
      // Ana sayfa
      homeScreen: HomeScreen(),

      // Gorev yonetimi
      tasksScreen: TasksScreen(),

      // Alisveris yonetimi
      shoppingScreen: ShoppingScreen(),

      // Gider yonetimi
      expensesScreen: ExpensesScreen(),

      // Ev arkadasi yonetimi
      roommateScreen: RoommateScreen(),
    );
  }
}

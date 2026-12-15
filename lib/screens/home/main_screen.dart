import 'package:material_ui/material_ui.dart';

import '../../core/navigation/main_navigation.dart';

import '../tasks/tasks_screen.dart';
import '../shopping/shopping_screen.dart';
import '../expenses/expenses_screen.dart';
import '../roommate/roommate_screen.dart';
import '../house/house_screen.dart';
import '../profile/profile_screen.dart';

import '../../widgets/notification_bell.dart';

import 'home_screen.dart';

class MainScreen extends StatelessWidget {
  final Widget roommateScreen;
  final Widget houseScreen;
  final Widget profileScreen;
  final Widget tasksScreen;
  final String? Function()? currentUserIdProvider;
  final Widget notificationBell;

  const MainScreen({
    super.key,
    this.roommateScreen = const RoommateScreen(),
    this.houseScreen = const HouseScreen(),
    this.profileScreen = const ProfileScreen(),
    this.tasksScreen = const TasksScreen(),
    this.currentUserIdProvider,
    this.notificationBell = const NotificationBell(),
  });

  @override
  Widget build(BuildContext context) {
    return MainNavigation(
      // Ana sayfa
      homeScreen: HomeScreen(
        houseScreen: houseScreen,
        profileScreen: profileScreen,
        currentUserIdProvider: currentUserIdProvider,
        notificationBell: notificationBell,
      ),

      // Görev yönetimi
      tasksScreen: tasksScreen,

      // Alışveriş yönetimi
      shoppingScreen: const ShoppingScreen(),

      // Gider yönetimi
      expensesScreen: const ExpensesScreen(),

      // Ev arkadaşı yönetimi
      roommateScreen: roommateScreen,
    );
  }
}

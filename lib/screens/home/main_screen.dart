import 'package:material_ui/material_ui.dart';

import '../../core/navigation/main_navigation.dart';
import '../../models/user_model.dart';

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
  final Stream<UserModel>? userStream;
  final Widget notificationBell;

  const MainScreen({
    super.key,
    this.roommateScreen = const RoommateScreen(),
    this.houseScreen = const HouseScreen(),
    this.profileScreen = const ProfileScreen(),
    this.tasksScreen = const TasksScreen(),
    this.currentUserIdProvider,
    this.userStream,
    this.notificationBell = const NotificationBell(),
  });

  @override
  Widget build(BuildContext context) {
    return MainNavigation(
      homeScreen: HomeScreen(
        houseScreen: houseScreen,
        profileScreen: profileScreen,
        currentUserIdProvider: currentUserIdProvider,
        userStream: userStream,
        notificationBell: notificationBell,
      ),

      tasksScreen: tasksScreen,

      shoppingScreen: const ShoppingScreen(),

      expensesScreen: const ExpensesScreen(),

      roommateScreen: roommateScreen,
    );
  }
}

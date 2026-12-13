import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../services/notification_feed.dart';
import '../screens/notifications/notification_screen.dart';

class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  Stream<User?>? _authStream;
  User? _initialUser;

  @override
  void initState() {
    super.initState();

    try {
      final auth = FirebaseAuth.instance;

      _initialUser = auth.currentUser;
      _authStream = auth.authStateChanges();
    } catch (e) {
      debugPrint('Bildirim oturum hatası: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_authStream == null) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<User?>(
      stream: _authStream,
      initialData: _initialUser,

      builder: (context, snapshot) {
        final user = snapshot.data;

        if (snapshot.hasError || user == null) {
          return const SizedBox.shrink();
        }

        return _UserNotificationBell(key: ValueKey(user.uid), userId: user.uid);
      },
    );
  }
}

// Oturum açmış kullanıcıya ait bildirim zili.
class _UserNotificationBell extends StatefulWidget {
  final String userId;

  const _UserNotificationBell({super.key, required this.userId});

  @override
  State<_UserNotificationBell> createState() => _UserNotificationBellState();
}

class _UserNotificationBellState extends State<_UserNotificationBell> {
  late final NotificationFeed _feed;

  @override
  void initState() {
    super.initState();

    _feed = NotificationFeed(userId: widget.userId);

    _feed.start();
  }

  @override
  void dispose() {
    _feed.dispose();

    super.dispose();
  }

  // Bildirim ekranına geçiş.
  void _openNotifications() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (context) => NotificationScreen(feed: _feed),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _feed,

      builder: (context, child) {
        final count = _feed.unreadCount;

        final showCount =
            _feed.readStateAvailable && !_feed.isLoading && count > 0;

        return Stack(
          clipBehavior: Clip.none,

          children: [
            IconButton(
              tooltip: 'Bildirimler',

              icon: const Icon(Icons.notifications_none_outlined),

              onPressed: _openNotifications,
            ),

            if (showCount)
              Positioned(
                right: 2,
                top: 2,

                child: IgnorePointer(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 2,
                    ),

                    decoration: BoxDecoration(
                      color: Colors.red,
                      borderRadius: BorderRadius.circular(12),
                    ),

                    constraints: const BoxConstraints(minWidth: 18),

                    child: Text(
                      count > 99 ? '99+' : '$count',

                      textAlign: TextAlign.center,

                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

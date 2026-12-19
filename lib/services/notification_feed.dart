import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../models/app_notification.dart';
import '../models/task_model.dart';
import '../models/roommate_request.dart';
import '../models/roommate_message.dart';
import '../models/upcoming_bill_model.dart';

import 'notification_service.dart';
import 'house_service.dart';
import 'task_service.dart';
import 'roommate_request_service.dart';
import 'roommate_chat_service.dart';
import 'upcoming_bill_service.dart';
import '../models/expense_model.dart';
import 'expense_service.dart';

class NotificationFeed extends ChangeNotifier {
  final String userId;

  final _notificationService = NotificationService();
  final _houseService = HouseService();
  final _taskService = TaskService();
  final _requestService = RoommateRequestService();
  final _chatService = RoommateChatService();
  final _billService = UpcomingBillService();
  final _expenseService = ExpenseService();

  NotificationFeed({required this.userId});

  String? _houseId;

  List<TaskModel> _tasks = [];
  List<UpcomingBillModel> _bills = [];
  List<ExpenseModel> _expenses = [];

  List<RoommateRequest> _incomingRequests = [];
  List<RoommateRequest> _outgoingRequests = [];

  final Map<String, List<RoommateMessage>> _messages = {};

  final Set<String> _activeChatIds = {};

  Set<String> _readIds = {};

  List<AppNotification> _notifications = [];

  bool _started = false;
  bool _disposed = false;

  Timer? _timer;

  final Map<String, StreamSubscription<dynamic>> _subscriptions = {};

  final Map<String, Object> _tokens = {};

  final Set<String> _waiting = {};

  final Map<String, Object> _errors = {};

  List<AppNotification> get notifications => List.unmodifiable(_notifications);

  bool get isLoading => !_started || _waiting.isNotEmpty;

  String? get errorMessage =>
      _errors.isEmpty ? null : 'Bazı bildirimler yüklenemedi.';

  bool isRead(String notificationId) {
    return _readIds.contains(notificationId);
  }

  int get unreadCount {
    return _notifications
        .where((notification) => !isRead(notification.id))
        .length;
  }

  RoommateRequest? findRequest(String requestId) {
    return _allRequests[requestId];
  }

  Map<String, RoommateRequest> get _allRequests => {
    for (final request in _incomingRequests) request.id: request,
    for (final request in _outgoingRequests) request.id: request,
  };

  // Bildirim dinleyicilerini başlatır.
  void start() {
    if (_started || _disposed) return;

    _started = true;

    _waiting.addAll(['house', 'incoming', 'outgoing', 'readIds']);

    _listen<String?>(
      'house',
      _houseService.watchCurrentHouseId,
      _onHouseChanged,
    );

    _listen<List<RoommateRequest>>(
      'incoming',
      _requestService.watchIncomingRequests,
      (requests) {
        _incomingRequests = requests;
        _syncChats();
      },
    );

    _listen<List<RoommateRequest>>(
      'outgoing',
      _requestService.watchOutgoingRequests,
      (requests) {
        _outgoingRequests = requests;
        _syncChats();
      },
    );

    _listen<Set<String>>('readIds', _notificationService.watchReadIds, (ids) {
      _readIds = ids;
    });

    // Görev ve fatura hatırlatmalarını düzenli günceller.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _publish());

    _publish();
  }

  // Ev değiştiğinde görev ve fatura dinleyicilerini yeniler.
  void _onHouseChanged(String? houseId) {
    if (_houseId == houseId) return;

    _stop('tasks');
    _stop('bills');
    _stop('expenses');

    _houseId = houseId;

    _tasks = [];
    _bills = [];
    _expenses = [];

    if (houseId == null || houseId.isEmpty) {
      return;
    }

    _listen<List<TaskModel>>('tasks', () => _taskService.watchTasks(houseId), (
      tasks,
    ) {
      _tasks = tasks;
    });

    _listen<List<UpcomingBillModel>>(
      'bills',
      () => _billService.watchBills(houseId),
      (bills) {
        _bills = bills;
      },
    );

    _listen<List<ExpenseModel>>(
      'expenses',
      () => _expenseService.watchExpenses(houseId),
      (expenses) {
        _expenses = expenses;
      },
    );
  }

  // Aktif sohbetleri takip eder.
  void _syncChats() {
    final acceptedRequests = <String, RoommateRequest>{
      for (final request in _allRequests.values)
        if (request.isAccepted &&
            (request.senderId == userId || request.receiverId == userId))
          request.id: request,
    };

    final removedIds = _activeChatIds.difference(acceptedRequests.keys.toSet());

    for (final requestId in removedIds) {
      _stop('chat:$requestId');

      _messages.remove(requestId);
      _activeChatIds.remove(requestId);
    }

    for (final request in acceptedRequests.values) {
      if (!_activeChatIds.add(request.id)) {
        continue;
      }

      _listen<List<RoommateMessage>>(
        'chat:${request.id}',
        () => _chatService.watchMessages(request),
        (messages) {
          _messages[request.id] = messages;
        },
      );
    }
  }

  // Bildirimleri yeniden hesaplar.
  void _publish() {
    if (_disposed) return;

    final now = DateTime.now();

    final taskNotifications = NotificationService.buildTaskNotifications(
      tasks: _tasks,
      userId: userId,
      referenceTime: now,
    );

    final requestNotifications = NotificationService.buildRequestNotifications(
      requests: _allRequests.values,
      userId: userId,
    );

    final messageNotifications = <AppNotification>[];

    for (final request in _allRequests.values) {
      if (!request.isAccepted) continue;

      final messages = _messages[request.id] ?? <RoommateMessage>[];

      messageNotifications.addAll(
        NotificationService.buildMessageNotifications(
          request: request,
          messages: messages,
          userId: userId,
        ),
      );
    }

    final billNotifications = NotificationService.buildBillNotifications(
      bills: _bills,
      userId: userId,
      referenceTime: now,
    );

    final expenseNotifications = NotificationService.buildExpenseNotifications(
      expenses: _expenses,
      userId: userId,
      referenceTime: now,
    );

    _notifications = NotificationService.mergeNotifications(
      taskNotifications: taskNotifications,
      requestNotifications: requestNotifications,
      messageNotifications: messageNotifications,
      billNotifications: billNotifications,
      expenseNotifications: expenseNotifications,
    );

    notifyListeners();
  }

  bool get readStateAvailable =>
      _started &&
      !_disposed &&
      !_waiting.contains('readIds') &&
      !_errors.containsKey('readIds');

  void _ensureCurrentUser() {
    if (FirebaseAuth.instance.currentUser?.uid != userId) {
      throw StateError('Kullanıcı oturumu değişti.');
    }
  }

  // Tek bir bildirimi okundu olarak işaretler.
  Future<void> markAsRead(String notificationId) async {
    if (_disposed || isRead(notificationId)) {
      return;
    }

    _ensureCurrentUser();

    await _notificationService.markAsRead(notificationId);
  }

  // Bütün okunmamış bildirimleri okundu işaretler.
  Future<void> markAllAsRead() async {
    if (_disposed) return;

    _ensureCurrentUser();

    final unreadIds = _notifications
        .where((notification) => !isRead(notification.id))
        .map((notification) => notification.id)
        .toList();

    await _notificationService.markAllAsRead(unreadIds);
  }

  // Firebase stream dinleyicilerini yönetir.
  void _listen<T>(
    String key,
    Stream<T> Function() streamFactory,
    void Function(T) onData,
  ) {
    _stop(key);

    final token = Object();

    _tokens[key] = token;
    _waiting.add(key);

    try {
      _subscriptions[key] = streamFactory().listen(
        (data) {
          if (_disposed || _tokens[key] != token) {
            return;
          }

          _waiting.remove(key);
          _errors.remove(key);

          onData(data);

          _publish();
        },
        onError: (Object error, StackTrace stackTrace) {
          if (_disposed || _tokens[key] != token) {
            return;
          }

          _waiting.remove(key);
          _errors[key] = error;

          if (key == 'bills') {
            _bills = [];
          }
          if (key == 'expenses') {
            _expenses = [];
          }

          debugPrint('Bildirim dinleme hatası ($key): $error');

          _publish();
        },
      );
    } catch (error) {
      _waiting.remove(key);
      _errors[key] = error;

      if (key == 'bills') {
        _bills = [];
      }
      if (key == 'expenses') {
        _expenses = [];
      }

      debugPrint('Bildirim başlatma hatası ($key): $error');
    }
  }

  // Artık kullanılmayan dinleyiciyi kapatır.
  void _stop(String key) {
    _tokens.remove(key);
    _waiting.remove(key);
    _errors.remove(key);

    final subscription = _subscriptions.remove(key);

    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  @override
  void dispose() {
    _disposed = true;

    _timer?.cancel();

    for (final key in _subscriptions.keys.toList()) {
      _stop(key);
    }

    super.dispose();
  }
}

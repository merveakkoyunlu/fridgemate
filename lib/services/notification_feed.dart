import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/app_notification.dart';
import '../models/task_model.dart';
import '../models/roommate_request.dart';
import '../models/roommate_message.dart';

import 'notification_service.dart';
import 'house_service.dart';
import 'task_service.dart';
import 'roommate_request_service.dart';
import 'roommate_chat_service.dart';

import 'package:firebase_auth/firebase_auth.dart';

class NotificationFeed extends ChangeNotifier {
  final String userId;

  final _notificationService = NotificationService();
  final _houseService = HouseService();
  final _taskService = TaskService();
  final _requestService = RoommateRequestService();
  final _chatService = RoommateChatService();

  NotificationFeed({required this.userId});

  String? _houseId;

  List<TaskModel> _tasks = [];
  List<RoommateRequest> _incomingRequests = [];
  List<RoommateRequest> _outgoingRequests = [];

  final Map<String, List<RoommateMessage>> _messages = {};

  final Set<String> _activeChatIds = {};

  Set<String> _readIds = {};

  List<AppNotification> _notifications = [];

  bool _started = false;
  bool _disposed = false;

  Timer? _timer;

  // Aktif Firebase dinleyicileri.
  final Map<String, StreamSubscription<dynamic>> _subscriptions = {};

  // İptal edilen dinleyicilerden gelen eski verileri önler.
  final Map<String, Object> _tokens = {};

  final Set<String> _waiting = {};
  final Map<String, Object> _errors = {};

  // =========================================
  // 1. EKRANLARIN KULLANACAGI BILGILER
  // =========================================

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

  // Bildirimin ilişkili olduğu tanışma isteğini getirir.
  RoommateRequest? findRequest(String requestId) {
    return _allRequests[requestId];
  }

  Map<String, RoommateRequest> get _allRequests => {
    for (final request in _incomingRequests) request.id: request,
    for (final request in _outgoingRequests) request.id: request,
  };

  // =========================================
  // 2. BILDIRIM SISTEMINI BASLATMA
  // =========================================

  void start() {
    if (_started || _disposed) return;

    _started = true;

    _waiting.addAll(['house', 'incoming', 'outgoing', 'readIds']);

    // Kullanıcının mevcut evini dinle.
    _listen<String?>(
      'house',
      _houseService.watchCurrentHouseId,
      _onHouseChanged,
    );

    // Gelen tanışma isteklerini dinle.
    _listen<List<RoommateRequest>>(
      'incoming',
      _requestService.watchIncomingRequests,
      (requests) {
        _incomingRequests = requests;
        _syncChats();
      },
    );

    // Gönderilen tanışma isteklerini dinle.
    _listen<List<RoommateRequest>>(
      'outgoing',
      _requestService.watchOutgoingRequests,
      (requests) {
        _outgoingRequests = requests;
        _syncChats();
      },
    );

    // Okunmuş bildirimlerin kimliklerini dinle.
    _listen<Set<String>>('readIds', _notificationService.watchReadIds, (ids) {
      _readIds = ids;
    });

    // Görev hatırlatmalarını her dakika yeniden hesapla.
    _timer = Timer.periodic(const Duration(minutes: 1), (_) => _publish());

    _publish();
  }

  // =========================================
  // 3. EV VE GOREV DINLEME
  // =========================================

  void _onHouseChanged(String? houseId) {
    if (_houseId == houseId) return;

    // Önceki eve ait dinleyiciyi kapat.
    _stop('tasks');

    _houseId = houseId;
    _tasks = [];

    if (houseId == null || houseId.isEmpty) {
      return;
    }

    // Yeni eve ait görevleri dinle.
    _listen<List<TaskModel>>('tasks', () => _taskService.watchTasks(houseId), (
      tasks,
    ) {
      _tasks = tasks;
    });
  }

  // =========================================
  // 4. AKTIF SOHBETLERI DINLEME
  // =========================================

  void _syncChats() {
    final acceptedRequests = <String, RoommateRequest>{
      for (final request in _allRequests.values)
        if (request.isAccepted &&
            (request.senderId == userId || request.receiverId == userId))
          request.id: request,
    };

    // Artık geçerli olmayan sohbetleri dinlemeyi bırak.
    final removedIds = _activeChatIds.difference(acceptedRequests.keys.toSet());

    for (final requestId in removedIds) {
      _stop('chat:$requestId');

      _messages.remove(requestId);
      _activeChatIds.remove(requestId);
    }

    // Yeni kabul edilen sohbetleri dinle.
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

  // =========================================
  // 5. BILDIRIMLERI HESAPLAMA
  // =========================================

  void _publish() {
    if (_disposed) return;

    final taskNotifications = NotificationService.buildTaskNotifications(
      tasks: _tasks,
      userId: userId,
      referenceTime: DateTime.now(),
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

    // Bütün bildirimleri tek listede birleştir.
    _notifications = NotificationService.mergeNotifications(
      taskNotifications: taskNotifications,
      requestNotifications: requestNotifications,
      messageNotifications: messageNotifications,
    );

    // Ana sayfa ve bildirim ekranını güncelle.
    notifyListeners();
  }

  // =========================================
  // 6. BILDIRIMI OKUNDU ISARETLEME
  // =========================================

  // Okundu bilgilerinin yüklenip yüklenmediği.
  bool get readStateAvailable =>
      _started &&
      !_disposed &&
      !_waiting.contains('readIds') &&
      !_errors.containsKey('readIds');

  // Oturumun değişmediğinden emin ol.
  void _ensureCurrentUser() {
    if (FirebaseAuth.instance.currentUser?.uid != userId) {
      throw StateError('Kullanıcı oturumu değişti.');
    }
  }

  // Tek bir bildirimi okundu işaretle.
  Future<void> markAsRead(String notificationId) async {
    if (_disposed || isRead(notificationId)) return;

    _ensureCurrentUser();

    await _notificationService.markAsRead(notificationId);
  }

  // Ekrandaki tüm okunmamış bildirimleri okundu işaretle.
  Future<void> markAllAsRead() async {
    if (_disposed) return;

    _ensureCurrentUser();

    final unreadIds = _notifications
        .where((notification) => !isRead(notification.id))
        .map((notification) => notification.id)
        .toList();

    await _notificationService.markAllAsRead(unreadIds);
  }

  // =========================================
  // 7. STREAM DINLEYICI YONETIMI
  // =========================================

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

          debugPrint('Bildirim dinleme hatası ($key): $error');

          _publish();
        },
      );
    } catch (error) {
      _waiting.remove(key);
      _errors[key] = error;

      debugPrint('Bildirim başlatma hatası ($key): $error');
    }
  }

  // Bir dinleyiciyi güvenli şekilde kapat.
  void _stop(String key) {
    _tokens.remove(key);
    _waiting.remove(key);
    _errors.remove(key);

    final subscription = _subscriptions.remove(key);

    if (subscription != null) {
      unawaited(subscription.cancel());
    }
  }

  // =========================================
  // 8. KAYNAKLARI TEMIZLEME
  // =========================================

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

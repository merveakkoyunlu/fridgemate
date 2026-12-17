
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

import 'push_device_service.dart';

class PushNotificationService {
  static final FlutterLocalNotificationsPlugin _localNotifications =
  FlutterLocalNotificationsPlugin();

  static bool _initialized = false;

  // Cihaz kayıt işlemlerini yönetir.
  static final PushDeviceService _pushDeviceService =
  PushDeviceService();

  // Firebase tarafından verilen cihaz kayıt kimliği.
  static String? _installationId;

  // YENİ: Kullanıcı çıkış yapıyor mu?
  static bool _isLoggingOut = false;

  // YENİ: Devam eden cihaz eşleştirme işlemlerini takip eder.
  static Future<void> _deviceSync = Future<void>.value();

  static Future<void> initialize() async {
    if (_initialized) return;

    try {
      final messaging = FirebaseMessaging.instance;

      // Kullanıcıdan bildirim izni al.
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      debugPrint('Bildirim izni: ${settings.authorizationStatus}');

      if (settings.authorizationStatus != AuthorizationStatus.authorized) {
        return;
      }

      // Android yerel bildirim sistemini başlat.
      await _initializeLocalNotifications();

      // Uygulama açıkken gelen bildirimleri dinle.
      FirebaseMessaging.onMessage.listen(_showForegroundNotification);

      // Cihazın Firebase kayıt kimliğini dinle.
      messaging.onRegistered.listen(
            (installationId) async {
          _installationId = installationId;

          debugPrint('FCM cihaz kimliği alındı.');

          // Cihazı aktif kullanıcıyla eşleştir.
          await _syncDevice();
        },
        onError: (Object error) {
          debugPrint('FCM kayıt hatası: $error');
        },
      );

      // Kullanıcının oturum durumundaki değişiklikleri dinle.
      FirebaseAuth.instance.authStateChanges().listen((user) async {
        if (user != null) {
          await _syncDevice();
        }
      });

      _initialized = true;

      // Cihazı Firebase Messaging sistemine kaydet.
      await messaging.register();

      debugPrint('Push bildirim kaydı tamamlandı.');
    } catch (e) {
      debugPrint('Push bildirim hatası: $e');
    }
  }

  // GÜNCELLENDİ: Cihazı aktif kullanıcı hesabıyla eşleştirir.
  static Future<void> _syncDevice() {
    // Çıkış sırasında yeni cihaz kaydı yapılmasını engelle.
    if (_isLoggingOut) return Future<void>.value();

    // Cihaz kayıt işlemlerini sırayla gerçekleştir.
    _deviceSync = _deviceSync.then((_) async {
      final user = FirebaseAuth.instance.currentUser;
      final installationId = _installationId;

      // Gerekli bilgiler hazır değilse işlem yapma.
      if (_isLoggingOut ||
          user == null ||
          installationId == null) {
        return;
      }

      try {
        await _pushDeviceService.registerDevice(
          installationId: installationId,
        );

        debugPrint('Cihaz kullanıcı hesabıyla eşleştirildi.');
      } catch (e) {
        debugPrint('Cihaz eşleştirme hatası: $e');
      }
    });

    return _deviceSync;
  }

  // YENİ: Kullanıcı çıkış yapmadan önce cihaz bağlantısını kaldırır.
  static Future<void> prepareForLogout() async {
    _isLoggingOut = true;

    // Devam eden cihaz kayıt işlemlerinin tamamlanmasını bekle.
    await _deviceSync;

    final user = FirebaseAuth.instance.currentUser;
    final installationId = _installationId;

    if (user == null || installationId == null) {
      return;
    }

    // Firestore'daki cihaz kaydını sil.
    await _pushDeviceService.removeDevice(
      installationId: installationId,
    );

    debugPrint('Cihazın kullanıcı bağlantısı kaldırıldı.');
  }

  // YENİ: Çıkış sonrasında eşleştirme kontrolünü sıfırlar.
  static void finishLogout() {
    _isLoggingOut = false;
  }

  // Yerel bildirim sistemini hazırlar.
  static Future<void> _initializeLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const initializationSettings = InitializationSettings(
      android: androidSettings,
    );

    await _localNotifications.initialize(
      settings: initializationSettings,
    );

    debugPrint('Yerel bildirim sistemi başlatıldı.');
  }

  // Uygulama açıkken sistem bildirimi gösterir.
  static Future<void> _showForegroundNotification(
      RemoteMessage message,
      ) async {
    final notification = message.notification;

    if (notification == null) return;

    const androidDetails = AndroidNotificationDetails(
      'fridgemate_high_importance',
      'FridgeMate Bildirimleri',
      channelDescription: 'Mesaj, görev ve tanışma bildirimleri',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
    );

    const details = NotificationDetails(android: androidDetails);

    try {
      await _localNotifications.show(
        id:
        (message.messageId ??
            DateTime.now().microsecondsSinceEpoch.toString())
            .hashCode &
        0x7fffffff,
        title: notification.title ?? 'FridgeMate',
        body: notification.body ?? 'Yeni bildiriminiz var.',
        notificationDetails: details,
      );

      debugPrint('Sistem bildirimi gösterildi.');
    } catch (e) {
      debugPrint('Bildirim gösterme hatası: $e');
    }
  }
}

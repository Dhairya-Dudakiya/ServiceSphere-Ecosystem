import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:servicesphere/features/jobs/screens/my_bookings_screen.dart';
import 'package:servicesphere/firebase_options.dart';
import 'package:servicesphere/main.dart';

const AndroidNotificationChannel _highImportanceChannel =
    AndroidNotificationChannel(
  'high_importance_channel',
  'High Importance Notifications',
  description: 'This channel is used for important job and quote notifications.',
  importance: Importance.max,
);

@pragma('vm:entry-point')
Future<void> _firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (e) {
    debugPrint('Background Firebase init error: $e');
  }
  debugPrint('Handling a background message: ${message.messageId}');
}

class NotificationService {
  static final NotificationService _instance = NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final _firebaseMessaging = FirebaseMessaging.instance;
  final _localNotifications = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initNotifications() async {
    if (_initialized) return;
    _initialized = true;

    FirebaseMessaging.onBackgroundMessage(_firebaseMessagingBackgroundHandler);
    await _initLocalNotifications();

    final NotificationSettings settings =
        await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (settings.authorizationStatus != AuthorizationStatus.authorized &&
        settings.authorizationStatus != AuthorizationStatus.provisional) {
      debugPrint('User declined or has not accepted notification permission');
      return;
    }

    await _firebaseMessaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    await _syncCurrentUserToken();
    _firebaseMessaging.onTokenRefresh.listen((token) {
      _saveTokenForCurrentUser(token);
    });
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _syncCurrentUserToken();
      }
    });

    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (message.notification != null) {
        showLocalNotification(message);
      }
    });

    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      _navigateToJob(message.data['jobId']?.toString());
    });

    final initialMessage = await _firebaseMessaging.getInitialMessage();
    if (initialMessage != null) {
      final jobId = initialMessage.data['jobId']?.toString();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _navigateToJob(jobId);
      });
    }
  }

  Future<void> _syncCurrentUserToken() async {
    try {
      final fcmToken = await _firebaseMessaging.getToken();
      debugPrint('🔥 Customer FCM TOKEN: $fcmToken');
      if (fcmToken != null && fcmToken.isNotEmpty) {
        await _saveTokenForCurrentUser(fcmToken);
      }
    } catch (e) {
      debugPrint('Failed to get/sync customer FCM token: $e');
    }
  }

  Future<void> _saveTokenForCurrentUser(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || token.isEmpty) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
        'fcmToken': token,
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('Failed to save customer FCM token: $e');
    }
  }

  Future<void> _initLocalNotifications() async {
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosSettings = DarwinInitializationSettings();

    const settings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );

    await _localNotifications.initialize(
      settings,
      onDidReceiveNotificationResponse: (NotificationResponse details) {
        _navigateToJob(details.payload);
      },
    );

    final androidPlugin =
        _localNotifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    await androidPlugin?.createNotificationChannel(_highImportanceChannel);
    await androidPlugin?.requestNotificationsPermission();
  }

  void _navigateToJob(String? jobId) {
    final trimmed = jobId?.trim() ?? '';
    if (trimmed.isEmpty) return;

    final navState = customerNavigatorKey.currentState;
    if (navState == null) {
      Future.delayed(const Duration(milliseconds: 500), () {
        customerNavigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => MyBookingsScreen(highlightJobId: trimmed),
          ),
        );
      });
      return;
    }

    navState.push(
      MaterialPageRoute(
        builder: (_) => MyBookingsScreen(highlightJobId: trimmed),
      ),
    );
  }

  Future<void> showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;

    await showSystemAlert(
      id: notification.hashCode,
      title: notification.title ?? 'ServiceSphere',
      body: notification.body ?? '',
      jobId: message.data['jobId']?.toString(),
    );
  }

  Future<void> showSystemAlert({
    required String title,
    required String body,
    String? jobId,
    int? id,
  }) async {
    await _localNotifications.show(
      id ?? DateTime.now().millisecondsSinceEpoch.remainder(1 << 30),
      title,
      body,
      NotificationDetails(
        android: AndroidNotificationDetails(
          _highImportanceChannel.id,
          _highImportanceChannel.name,
          channelDescription: _highImportanceChannel.description,
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/ic_launcher',
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: jobId,
    );
  }

  Future<String?> getToken() async {
    return await _firebaseMessaging.getToken();
  }
}

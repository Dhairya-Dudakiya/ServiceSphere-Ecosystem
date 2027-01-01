import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:servicesphere/core/services/payment_gateway_service.dart';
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

  FirebaseMessaging get _firebaseMessaging => FirebaseMessaging.instance;
  final _localNotifications = FlutterLocalNotificationsPlugin();
  final Map<String, int> _recentAlerts = <String, int>{};
  bool _initialized = false;

  Future<void> initNotifications() async {
    if (_initialized) {
      await syncToken();
      return;
    }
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

    await syncToken();
    _firebaseMessaging.onTokenRefresh.listen(_saveTokenForCurrentUser);
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        syncToken();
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

  /// Syncs the current device's FCM token to `users/{uid}.fcmToken`.
  Future<void> syncToken() async {
    if (Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null) {
      return;
    }
    try {
      final fcmToken = await _firebaseMessaging.getToken();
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

  /// Sends a server-triggered real FCM push via `servicesphere-payment-api`
  /// so background/closed apps receive notifications immediately.
  Future<void> dispatchEvent({
    required String event,
    String? jobId,
    double? amount,
    String? extraTitle,
    String? preview,
  }) async {
    if (Firebase.apps.isEmpty) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final config = await PaymentGatewayService().resolveConfig();
      if (config.apiBaseUrl.isEmpty) return;

      final idToken = await user.getIdToken();
      await http
          .post(
            Uri.parse('${config.apiBaseUrl}/notify-event'),
            headers: {
              'Content-Type': 'application/json',
              'Authorization': 'Bearer $idToken',
            },
            body: jsonEncode({
              'event': event,
              if (jobId != null && jobId.isNotEmpty) 'jobId': jobId,
              if (amount != null) 'amount': amount,
              if (extraTitle != null && extraTitle.isNotEmpty)
                'extraTitle': extraTitle,
              if (preview != null && preview.isNotEmpty) 'preview': preview,
            }),
          )
          .timeout(const Duration(seconds: 25));
    } catch (e) {
      debugPrint('Customer push dispatch skipped ($event): $e');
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
    final jobId = message.data['jobId']?.toString() ?? '';
    final type = message.data['type']?.toString() ?? '';
    final dedup = type.isNotEmpty ? '$jobId|$type' : null;

    await showSystemAlert(
      id: (dedup ?? notification.hashCode.toString()).hashCode & 0x7fffffff,
      title: notification.title ?? 'ServiceSphere',
      body: notification.body ?? '',
      jobId: jobId,
      dedupKey: dedup,
    );
  }

  Future<void> showSystemAlert({
    required String title,
    required String body,
    String? jobId,
    int? id,
    String? dedupKey,
  }) async {
    if (dedupKey != null && dedupKey.isNotEmpty) {
      final now = DateTime.now().millisecondsSinceEpoch;
      final lastShown = _recentAlerts[dedupKey];
      if (lastShown != null && (now - lastShown) < 15000) {
        return;
      }
      _recentAlerts[dedupKey] = now;
      _recentAlerts.removeWhere((_, ts) => (now - ts) > 60000);
    }

    final resolvedId =
        id ??
        (dedupKey ?? '$title|${jobId ?? ''}').hashCode & 0x7fffffff;

    await _localNotifications.show(
      resolvedId,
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

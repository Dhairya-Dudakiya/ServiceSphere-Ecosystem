import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:servicesphereagent/core/services/payment_gateway_service.dart';
import 'package:servicesphereagent/features/auth/screens/agent_profile_setup_screen.dart';
import 'package:servicesphereagent/features/jobs/screens/job_details_screen.dart';
import 'package:servicesphereagent/firebase_options.dart';
import 'package:servicesphereagent/main.dart';

const AndroidNotificationChannel _agentHighImportanceChannel =
    AndroidNotificationChannel(
  'high_importance_channel',
  'High Importance Notifications',
  description: 'Alerts for new service requests, accepted quotes, and payouts.',
  importance: Importance.max,
);

@pragma('vm:entry-point')
Future<void> _agentFirebaseMessagingBackgroundHandler(
  RemoteMessage message,
) async {
  try {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
  } catch (e) {
    debugPrint('Agent background Firebase init error: $e');
  }
  debugPrint('Agent background message: ${message.messageId}');
}

class AgentNotificationService {
  static final AgentNotificationService _instance =
      AgentNotificationService._internal();
  factory AgentNotificationService() => _instance;
  AgentNotificationService._internal();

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

    FirebaseMessaging.onBackgroundMessage(
      _agentFirebaseMessagingBackgroundHandler,
    );
    await _initLocalNotifications();

    final settings = await _firebaseMessaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
      provisional: false,
    );

    if (settings.authorizationStatus != AuthorizationStatus.authorized &&
        settings.authorizationStatus != AuthorizationStatus.provisional) {
      debugPrint('Agent notification permission declined');
      return;
    }

    await _firebaseMessaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );

    await syncToken();
    _firebaseMessaging.onTokenRefresh.listen(_saveTokenForCurrentAgent);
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

  /// Syncs the Partner device token to `agents/{uid}.fcmToken` whenever the
  /// profile document exists.
  Future<void> syncToken() async {
    if (Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null) {
      return;
    }
    try {
      final token = await _firebaseMessaging.getToken();
      if (token != null && token.isNotEmpty) {
        await _saveTokenForCurrentAgent(token);
      }
    } catch (e) {
      debugPrint('Failed to get/sync agent FCM token: $e');
    }
  }

  Future<void> _saveTokenForCurrentAgent(String token) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || token.isEmpty) return;
    try {
      final agentRef =
          FirebaseFirestore.instance.collection('agents').doc(user.uid);
      final snap = await agentRef.get();
      if (snap.exists) {
        await agentRef.update({'fcmToken': token});
      }
    } catch (e) {
      debugPrint('Failed to save agent FCM token: $e');
    }
  }

  /// Sends a server-triggered real FCM push via `servicesphere-payment-api`
  /// so background/closed customer apps receive notifications immediately.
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
      debugPrint('Agent push dispatch skipped ($event): $e');
    }
  }

  Future<void> _initLocalNotifications() async {
    const androidSettings = AndroidInitializationSettings(
      '@mipmap/launcher_icon',
    );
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

    final androidPlugin = _localNotifications
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    await androidPlugin?.createNotificationChannel(_agentHighImportanceChannel);
    await androidPlugin?.requestNotificationsPermission();
  }

  Future<void> _navigateToJob(String? jobId) async {
    final trimmed = jobId?.trim() ?? '';
    if (trimmed.isEmpty) return;

    if (trimmed == 'profile_setup') {
      void pushSetup() {
        agentNavigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => const AgentProfileSetupScreen(isPostSkipEdit: true),
          ),
        );
      }

      if (agentNavigatorKey.currentState == null) {
        Future.delayed(const Duration(milliseconds: 500), pushSetup);
      } else {
        pushSetup();
      }
      return;
    }

    try {
      final jobSnap = await FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(trimmed)
          .get();
      if (!jobSnap.exists) return;
      final data = jobSnap.data() ?? <String, dynamic>{};

      void pushJob() {
        agentNavigatorKey.currentState?.push(
          MaterialPageRoute(
            builder: (_) => JobDetailsScreen(jobId: trimmed, jobData: data),
          ),
        );
      }

      if (agentNavigatorKey.currentState == null) {
        Future.delayed(const Duration(milliseconds: 500), pushJob);
      } else {
        pushJob();
      }
    } catch (e) {
      debugPrint('Error navigating to agent notification job: $e');
    }
  }

  Future<void> showLocalNotification(RemoteMessage message) async {
    final notification = message.notification;
    if (notification == null) return;
    final jobId = message.data['jobId']?.toString() ?? '';
    final type = message.data['type']?.toString() ?? '';
    final dedup = type.isNotEmpty ? '$jobId|$type' : null;

    await showSystemAlert(
      id: (dedup ?? notification.hashCode.toString()).hashCode & 0x7fffffff,
      title: notification.title ?? 'ServiceSphere Agent',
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
          _agentHighImportanceChannel.id,
          _agentHighImportanceChannel.name,
          channelDescription: _agentHighImportanceChannel.description,
          importance: Importance.max,
          priority: Priority.high,
          icon: '@mipmap/launcher_icon',
        ),
        iOS: const DarwinNotificationDetails(),
      ),
      payload: jobId,
    );
  }
}

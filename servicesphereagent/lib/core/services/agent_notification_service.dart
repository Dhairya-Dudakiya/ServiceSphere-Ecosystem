import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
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

  final _firebaseMessaging = FirebaseMessaging.instance;
  final _localNotifications = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initNotifications() async {
    if (_initialized) return;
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

    await _syncCurrentAgentToken();
    _firebaseMessaging.onTokenRefresh.listen((token) {
      _saveTokenForCurrentAgent(token);
    });
    FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user != null) {
        _syncCurrentAgentToken();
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

  Future<void> _syncCurrentAgentToken() async {
    try {
      final token = await _firebaseMessaging.getToken();
      debugPrint('🔥 Agent FCM TOKEN: $token');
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

    await showSystemAlert(
      id: notification.hashCode,
      title: notification.title ?? 'ServiceSphere Agent',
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

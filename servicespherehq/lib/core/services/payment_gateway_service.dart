import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class PaymentGatewayConfig {
  final String apiBaseUrl;
  final String razorpayKeyId;

  const PaymentGatewayConfig({
    required this.apiBaseUrl,
    required this.razorpayKeyId,
  });
}

class CreatedPaymentOrder {
  final String orderId;
  final int amountInPaise;
  final double amountRupees;
  final String currency;
  final String keyId;

  const CreatedPaymentOrder({
    required this.orderId,
    required this.amountInPaise,
    required this.amountRupees,
    required this.currency,
    required this.keyId,
  });
}

/// Option A Razorpay Order + HMAC signature verification client for HQ
/// partner wallet recharges (`purpose: admin_agent_recharge`).
class PaymentGatewayService {
  static const String liveKeyId = 'rzp_live_UIktlQvqdyTrL7';
  static const String defaultApiBaseUrl =
      'https://servicesphere-payment-api.onrender.com';
  static const String compiledApiBaseUrl = String.fromEnvironment(
    'PAYMENT_API_URL',
    defaultValue: defaultApiBaseUrl,
  );

  /// `razorpay_flutter` native Checkout sheet runs on Android & iOS only.
  static bool get supportsNativeCheckout =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  /// Wakes up the Render free-tier backend silently when opening Recharge.
  Future<void> warmUp() async {
    try {
      final config = await resolveConfig();
      if (config.apiBaseUrl.isEmpty) return;
      await http
          .get(Uri.parse('${config.apiBaseUrl}/health'))
          .timeout(const Duration(seconds: 25));
    } catch (e) {
      debugPrint('HQ Payment API warm-up skipped: $e');
    }
  }

  Future<PaymentGatewayConfig> resolveConfig() async {
    String url = compiledApiBaseUrl.trim();
    String keyId = liveKeyId;

    if (Firebase.apps.isNotEmpty) {
      try {
        final snap = await FirebaseFirestore.instance
            .collection('appConfig')
            .doc('paymentGateway')
            .get()
            .timeout(const Duration(seconds: 4));

        if (snap.exists) {
          final data = snap.data() ?? <String, dynamic>{};
          final remoteUrl = (data['apiBaseUrl'] ?? '').toString().trim();
          final remoteKey = (data['razorpayKeyId'] ?? '').toString().trim();
          if (remoteUrl.isNotEmpty) url = remoteUrl;
          if (remoteKey.isNotEmpty) keyId = remoteKey;
        }
      } catch (e) {
        debugPrint('Remote payment config lookup skipped: $e');
      }
    }

    url = url.replaceAll(RegExp(r'/+$'), '');
    return PaymentGatewayConfig(apiBaseUrl: url, razorpayKeyId: keyId);
  }

  Future<CreatedPaymentOrder> createAdminRechargeOrder({
    required String targetAgentId,
    required double amount,
    String? note,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Please sign in again before starting payment.');
    }

    final config = await resolveConfig();
    if (config.apiBaseUrl.isEmpty) {
      throw Exception('Payment server URL is not configured.');
    }

    final idToken = await user.getIdToken();
    final response = await http
        .post(
          Uri.parse('${config.apiBaseUrl}/create-order'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $idToken',
          },
          body: jsonEncode({
            'purpose': 'admin_agent_recharge',
            'targetAgentId': targetAgentId,
            'amount': amount,
            if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
          }),
        )
        .timeout(const Duration(seconds: 60));

    final decoded = _decodeJson(response.body);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception(
        decoded['error']?.toString() ??
            'Could not initiate Razorpay order (${response.statusCode}).',
      );
    }

    return CreatedPaymentOrder(
      orderId: (decoded['orderId'] ?? '').toString(),
      amountInPaise: ((decoded['amountInPaise'] ?? 0) as num).toInt(),
      amountRupees: ((decoded['amountRupees'] ?? 0) as num).toDouble(),
      currency: (decoded['currency'] ?? 'INR').toString(),
      keyId: (decoded['keyId'] ?? config.razorpayKeyId).toString(),
    );
  }

  Future<void> verifyAdminRecharge({
    required String orderId,
    required String paymentId,
    required String signature,
    required String targetAgentId,
  }) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('User session expired during payment verification.');
    }

    final config = await resolveConfig();
    if (config.apiBaseUrl.isEmpty) {
      throw Exception('Payment server URL is not configured.');
    }

    final idToken = await user.getIdToken();
    final response = await http
        .post(
          Uri.parse('${config.apiBaseUrl}/verify-payment'),
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $idToken',
          },
          body: jsonEncode({
            'purpose': 'admin_agent_recharge',
            'targetAgentId': targetAgentId,
            'orderId': orderId,
            'paymentId': paymentId,
            'signature': signature,
          }),
        )
        .timeout(const Duration(seconds: 60));

    final decoded = _decodeJson(response.body);
    if (response.statusCode < 200 ||
        response.statusCode >= 300 ||
        decoded['ok'] != true) {
      throw Exception(
        decoded['error']?.toString() ??
            'Server could not verify Razorpay payment (${response.statusCode}).',
      );
    }
  }

  Future<void> notifyKycUpdated({
    required String targetAgentId,
    required bool verified,
  }) async {
    if (Firebase.apps.isEmpty) return;
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    try {
      final config = await resolveConfig();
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
              'event': 'kyc_updated',
              'targetAgentId': targetAgentId,
              'verified': verified,
            }),
          )
          .timeout(const Duration(seconds: 25));
    } catch (e) {
      debugPrint('KYC push dispatch skipped: $e');
    }
  }

  Map<String, dynamic> _decodeJson(String raw) {
    try {
      final parsed = jsonDecode(raw);
      if (parsed is Map<String, dynamic>) return parsed;
    } catch (_) {}
    return <String, dynamic>{};
  }
}

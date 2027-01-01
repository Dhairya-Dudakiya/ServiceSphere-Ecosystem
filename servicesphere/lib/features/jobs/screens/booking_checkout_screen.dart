import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:servicesphere/core/services/notification_service.dart';
import 'package:servicesphere/core/services/payment_gateway_service.dart';
import 'package:servicesphere/core/theme/app_theme.dart';
import 'package:servicesphere/core/utils/otp_helper.dart';
import 'package:servicesphere/features/jobs/models/job_bill_helper.dart';
import 'package:servicesphere/features/jobs/screens/service_bill_screen.dart';

/// Dedicated Customer Bill Breakdown, Extra-Work Approval & Live Checkout Screen.
class BookingCheckoutScreen extends StatefulWidget {
  final String jobId;
  final Map<String, dynamic>? initialData;
  final Stream<Map<String, dynamic>>? jobDataStreamOverride;
  final Future<void> Function(ExtraWorkItem item, bool approve)?
      onRespondExtraWorkOverride;
  final Future<void> Function(double totalAmount)? onPayOnlineOverride;
  final Future<void> Function(double totalAmount)? onPayCashOverride;

  const BookingCheckoutScreen({
    super.key,
    required this.jobId,
    this.initialData,
    this.jobDataStreamOverride,
    this.onRespondExtraWorkOverride,
    this.onPayOnlineOverride,
    this.onPayCashOverride,
  });

  @override
  State<BookingCheckoutScreen> createState() => _BookingCheckoutScreenState();
}

class _BookingCheckoutScreenState extends State<BookingCheckoutScreen>
    with WidgetsBindingObserver {
  final PaymentGatewayService _paymentGateway = PaymentGatewayService();
  Razorpay? _razorpay;

  bool _isBusy = false;
  bool _checkoutWentToBackground = false;
  Timer? _watchdogTimer;
  String? _activeOrderId;
  late Stream<Map<String, dynamic>> _jobDataStream;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _jobDataStream = _buildJobStream();
    if (widget.onPayOnlineOverride == null) {
      _razorpay = Razorpay()
        ..on(Razorpay.EVENT_PAYMENT_SUCCESS, _handleRazorpaySuccess)
        ..on(Razorpay.EVENT_PAYMENT_ERROR, _handleRazorpayError)
        ..on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
      _paymentGateway.warmUp();
    }
  }

  @override
  void didUpdateWidget(covariant BookingCheckoutScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.jobId != widget.jobId ||
        oldWidget.jobDataStreamOverride != widget.jobDataStreamOverride) {
      _jobDataStream = _buildJobStream();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _watchdogTimer?.cancel();
    _razorpay?.clear();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_isBusy || _activeOrderId == null) return;
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _checkoutWentToBackground = true;
      _watchdogTimer?.cancel();
    } else if (state == AppLifecycleState.resumed &&
        _checkoutWentToBackground) {
      _watchdogTimer?.cancel();
      _watchdogTimer = Timer(const Duration(seconds: 2), () {
        if (mounted && _isBusy) {
          setState(() {
            _isBusy = false;
            _checkoutWentToBackground = false;
          });
        }
      });
    }
  }

  Stream<Map<String, dynamic>> _buildJobStream() {
    if (widget.jobDataStreamOverride != null) {
      return widget.jobDataStreamOverride!;
    }
    if (Firebase.apps.isEmpty) {
      return Stream.value(widget.initialData ?? <String, dynamic>{});
    }
    return FirebaseFirestore.instance
        .collection('serviceRequests')
        .doc(widget.jobId)
        .snapshots()
        .map((snap) => snap.data() ?? widget.initialData ?? <String, dynamic>{});
  }

  Future<void> _respondToExtraWork(ExtraWorkItem item, bool approve) async {
    HapticFeedback.mediumImpact();
    setState(() => _isBusy = true);

    try {
      if (widget.onRespondExtraWorkOverride != null) {
        await widget.onRespondExtraWorkOverride!(item, approve);
      } else {
        final jobRef = FirebaseFirestore.instance
            .collection('serviceRequests')
            .doc(widget.jobId);

        await FirebaseFirestore.instance.runTransaction((transaction) async {
          final snap = await transaction.get(jobRef);
          if (!snap.exists) throw Exception('Booking not found.');
          final data = snap.data() ?? <String, dynamic>{};
          final breakdown = JobBillBreakdown.fromJobMap(data);

          final nextItems = breakdown.items
              .map(
                (entry) => entry.id == item.id
                    ? entry.copyWith(status: approve ? 'approved' : 'declined')
                    : entry,
              )
              .toList();

          final approvedTotal = nextItems
              .where((e) => e.isApproved)
              .fold<double>(0.0, (acc, e) => acc + e.amount);
          final hasPending = nextItems.any((e) => e.isPending);

          transaction.update(jobRef, {
            if ((data['basePrice'] ?? 0) == 0) 'basePrice': breakdown.basePrice,
            'extraWorkItems': nextItems.map((e) => e.toMap()).toList(),
            'price': breakdown.basePrice + approvedTotal,
            'hasPendingExtraWork': hasPending,
          });
        });
        unawaited(
          NotificationService().dispatchEvent(
            event: 'extra_work_responded',
            jobId: widget.jobId,
            extraTitle: item.title,
          ),
        );
      }

      if (mounted) {
        final c = ServiceSphereColors.of(context);
        _showSnack(
          approve
              ? 'Approved "${item.title}" (+₹${item.amount.toStringAsFixed(0)}).'
              : 'Declined "${item.title}". Original price unchanged.',
          approve ? c.emerald : c.amber,
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnack(
          'Could not update item: ${e.toString().replaceAll('Exception:', '').trim()}',
          ServiceSphereColors.of(context).red,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _payOnline(Map<String, dynamic> data, double totalAmount) async {
    if (_isBusy) return;
    HapticFeedback.mediumImpact();

    if (widget.onPayOnlineOverride != null) {
      setState(() => _isBusy = true);
      try {
        await widget.onPayOnlineOverride!(totalAmount);
      } finally {
        if (mounted) setState(() => _isBusy = false);
      }
      return;
    }

    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      _showSnack(
        'Online Razorpay checkout is supported on Android and iOS devices.',
        Colors.orange,
      );
      return;
    }

    if (totalAmount < 1) {
      _showSnack('Invalid payable amount (minimum ₹1).', Colors.red);
      return;
    }

    setState(() {
      _isBusy = true;
      _checkoutWentToBackground = false;
    });

    try {
      final order = await _paymentGateway.createOrder(
        purpose: 'job_payment',
        jobId: widget.jobId,
      );

      _activeOrderId = order.orderId;
      final user = FirebaseAuth.instance.currentUser;
      final rawPhone = user?.phoneNumber?.trim();
      final rawEmail = user?.email?.trim();
      final String userPhone =
          (rawPhone != null && rawPhone.isNotEmpty) ? rawPhone : '9999999999';
      final String userEmail = (rawEmail != null && rawEmail.isNotEmpty)
          ? rawEmail
          : 'customer@servicesphere.com';
      final String title = (data['title'] ?? 'Service Booking').toString().trim();

      _watchdogTimer?.cancel();
      _watchdogTimer = Timer(const Duration(seconds: 7), () {
        if (mounted && _isBusy && !_checkoutWentToBackground) {
          setState(() => _isBusy = false);
          _showSnack(
            'Could not launch payment gateway. Please try again.',
            Colors.red,
          );
        }
      });

      _razorpay?.open({
        'key': order.keyId,
        'order_id': order.orderId,
        'amount': order.amountInPaise,
        'currency': order.currency,
        'name': 'ServiceSphere',
        'description': 'Bill for ${title.isNotEmpty ? title : 'Service'}',
        'timeout': 180,
        'theme': {'color': '#0F172A'},
        'prefill': {'contact': userPhone, 'email': userEmail},
        'retry': {'enabled': true, 'max_count': 1},
        'modal': {'confirm_close': true, 'animation': true},
        'notes': {'jobId': widget.jobId},
      });
    } catch (e) {
      _watchdogTimer?.cancel();
      _activeOrderId = null;
      if (mounted) {
        setState(() => _isBusy = false);
        _showSnack(
          e.toString().replaceAll('Exception:', '').trim(),
          ServiceSphereColors.of(context).red,
        );
      }
    }
  }

  Future<void> _handleRazorpaySuccess(PaymentSuccessResponse response) async {
    _watchdogTimer?.cancel();
    final String orderId = (response.orderId ?? _activeOrderId ?? '').trim();
    final String paymentId = (response.paymentId ?? '').trim();
    final String signature = (response.signature ?? '').trim();
    _activeOrderId = null;

    if (orderId.isEmpty || paymentId.isEmpty || signature.isEmpty) {
      if (mounted) {
        setState(() => _isBusy = false);
        _showSnack(
          'Missing Razorpay verification details. Contact support if debited.',
          Colors.orange,
        );
      }
      return;
    }

    try {
      await _paymentGateway.verifyPayment(
        purpose: 'job_payment',
        orderId: orderId,
        paymentId: paymentId,
        signature: signature,
        jobId: widget.jobId,
      );
      if (mounted) {
        _showSnack(
          'Payment Verified! Share your Completion Code below.',
          ServiceSphereColors.of(context).emerald,
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnack(
          'Payment captured ($paymentId), verification pending: '
          '${e.toString().replaceAll('Exception:', '').trim()}',
          Colors.orange,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _handleRazorpayError(PaymentFailureResponse response) {
    _watchdogTimer?.cancel();
    _activeOrderId = null;
    if (mounted) {
      setState(() => _isBusy = false);
      final msg = (response.message ?? '').trim();
      _showSnack(
        msg.isNotEmpty ? 'Payment Failed: $msg' : 'Payment cancelled.',
        ServiceSphereColors.of(context).red,
      );
    }
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    _watchdogTimer?.cancel();
    _activeOrderId = null;
    if (mounted) {
      setState(() => _isBusy = false);
      _showSnack(
        'Processing via ${response.walletName ?? 'External Wallet'}...',
        ServiceSphereColors.of(context).accentBlue,
      );
    }
  }

  Future<void> _payCash(Map<String, dynamic> data, double totalAmount) async {
    if (_isBusy) return;
    HapticFeedback.mediumImpact();
    setState(() => _isBusy = true);

    try {
      if (widget.onPayCashOverride != null) {
        await widget.onPayCashOverride!(totalAmount);
      } else {
        final existingEndOtp = (data['endOtp'] ?? '').toString().trim();
        await FirebaseFirestore.instance
            .collection('serviceRequests')
            .doc(widget.jobId)
            .update({
          'paymentStatus': 'paid',
          'paymentMethod': 'cash',
          'price': totalAmount,
          if (existingEndOtp.isEmpty) 'endOtp': generateSixDigitOtp(),
        });
        unawaited(
          NotificationService().dispatchEvent(
            event: 'payment_cash_selected',
            jobId: widget.jobId,
            amount: totalAmount,
          ),
        );
      }

      if (mounted) {
        _showSnack(
          'Cash payment selected! Share your Completion Code after inspecting work.',
          ServiceSphereColors.of(context).emerald,
        );
      }
    } catch (e) {
      if (mounted) {
        _showSnack(
          'Could not confirm cash payment: $e',
          ServiceSphereColors.of(context).red,
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _showSnack(String message, Color color) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.surface,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Review Bill & Checkout',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
      ),
      body: StreamBuilder<Map<String, dynamic>>(
        stream: _jobDataStream,
        initialData: widget.initialData,
        builder: (context, snapshot) {
          final data = snapshot.data ?? <String, dynamic>{};
          final bill = JobBillBreakdown.fromJobMap(data);
          final String title = (data['title'] ?? 'Service Booking').toString();
          final String category = (data['category'] ?? 'Service').toString();
          final String agentName = (data['agentName'] ?? 'Service Partner').toString();
          final double? agentRating = (data['agentRating'] as num?)?.toDouble();
          final String paymentStatus = (data['paymentStatus'] ?? 'pending').toString();
          final String paymentMethod = (data['paymentMethod'] ?? '').toString();
          final String paymentId = (data['razorpayPaymentId'] ?? '').toString();
          final String endOtp = (data['endOtp'] ?? '').toString();
          final String? proofUrl = data['completionImageUrl']?.toString();

          final bool isPaid = paymentStatus == 'paid';

          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _HeaderSummaryCard(
                      c: c,
                      title: title,
                      category: category,
                      agentName: agentName,
                      agentRating: agentRating,
                      proofUrl: proofUrl,
                    ),
                    if (bill.hasPendingApprovals) ...[
                      const SizedBox(height: 14),
                      _PendingApprovalsCard(
                        c: c,
                        pendingItems: bill.pendingItems,
                        isBusy: _isBusy,
                        onRespond: _respondToExtraWork,
                      ),
                    ],
                    const SizedBox(height: 14),
                    _ExpenseBreakdownCard(
                      c: c,
                      serviceTitle: title,
                      bill: bill,
                    ),
                    const SizedBox(height: 16),
                    if (isPaid)
                      _PaidConfirmationCard(
                        c: c,
                        total: bill.grandTotal,
                        paymentMethod: paymentMethod,
                        paymentId: paymentId,
                        endOtp: endOtp,
                        onOpenBillPdf: () {
                          HapticFeedback.lightImpact();
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ServiceBillScreen(
                                jobId: widget.jobId,
                                jobData: data,
                              ),
                            ),
                          );
                        },
                      )
                    else
                      _CheckoutActionsCard(
                        c: c,
                        total: bill.grandTotal,
                        hasPendingApprovals: bill.hasPendingApprovals,
                        isBusy: _isBusy,
                        onPayOnline: () => _payOnline(data, bill.grandTotal),
                        onPayCash: () => _payCash(data, bill.grandTotal),
                      ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _HeaderSummaryCard extends StatelessWidget {
  final ServiceSphereColors c;
  final String title;
  final String category;
  final String agentName;
  final double? agentRating;
  final String? proofUrl;

  const _HeaderSummaryCard({
    required this.c,
    required this.title,
    required this.category,
    required this.agentName,
    required this.agentRating,
    required this.proofUrl,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: c.primary.withValues(alpha: 0.14),
                child: Text(
                  agentName.isNotEmpty ? agentName[0].toUpperCase() : 'P',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: c.primary,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.toUpperCase(),
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: c.accentBlue,
                      ),
                    ),
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Text(
                          agentName,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: c.textSecondary,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(Icons.star_rounded, size: 14, color: c.amber),
                        const SizedBox(width: 2),
                        Text(
                          agentRating != null && agentRating! > 0
                              ? agentRating!.toStringAsFixed(1)
                              : 'New',
                          style: TextStyle(
                            fontSize: 12,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (proofUrl != null && proofUrl!.isNotEmpty) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => showDialog(
                context: context,
                builder: (_) => Dialog(
                  backgroundColor: Colors.transparent,
                  child: InteractiveViewer(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Image.network(proofUrl!),
                    ),
                  ),
                ),
              ),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.surfaceElevated,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: c.teal.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.network(
                        proofUrl!,
                        width: 46,
                        height: 46,
                        fit: BoxFit.cover,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Work completion photo attached — tap to zoom',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: c.teal,
                        ),
                      ),
                    ),
                    Icon(Icons.open_in_full_rounded, size: 16, color: c.teal),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PendingApprovalsCard extends StatelessWidget {
  final ServiceSphereColors c;
  final List<ExtraWorkItem> pendingItems;
  final bool isBusy;
  final Future<void> Function(ExtraWorkItem item, bool approve) onRespond;

  const _PendingApprovalsCard({
    required this.c,
    required this.pendingItems,
    required this.isBusy,
    required this.onRespond,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.amber.withValues(alpha: c.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.amber.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.add_task_rounded, color: c.amber, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Approve Extra Work Requested (${pendingItems.length})',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
                    color: c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Your partner logged extra repairs or materials on-site. Review each item below before paying:',
            style: TextStyle(fontSize: 12.5, color: c.textSecondary, height: 1.35),
          ),
          const SizedBox(height: 12),
          ...pendingItems.map((item) {
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: c.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: c.textPrimary,
                          ),
                        ),
                      ),
                      Text(
                        '+₹${item.amount.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 15,
                          color: c.amber,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.notes.isNotEmpty
                        ? '${item.category} · ${item.notes}'
                        : item.category,
                    style: TextStyle(fontSize: 12, color: c.textSecondary),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: isBusy ? null : () => onRespond(item, false),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.red,
                            side: BorderSide(color: c.red.withValues(alpha: 0.45)),
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            'Decline',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: isBusy ? null : () => onRespond(item, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: c.emerald,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: Text(
                            'Approve (+₹${item.amount.toStringAsFixed(0)})',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _ExpenseBreakdownCard extends StatelessWidget {
  final ServiceSphereColors c;
  final String serviceTitle;
  final JobBillBreakdown bill;

  const _ExpenseBreakdownCard({
    required this.c,
    required this.serviceTitle,
    required this.bill,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Expense Breakdown',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          _BillRow(
            label: 'Base Quote ($serviceTitle)',
            value: '₹${bill.basePrice.toStringAsFixed(0)}',
            c: c,
          ),
          ...bill.approvedItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(top: 10),
              child: _BillRow(
                label: '${item.title} (${item.category})',
                value: '+₹${item.amount.toStringAsFixed(0)}',
                valueColor: c.emerald,
                c: c,
              ),
            ),
          ),
          ...bill.declinedItems.map(
            (item) => Padding(
              padding: const EdgeInsets.only(top: 8),
              child: _BillRow(
                label: '${item.title} (Declined)',
                value: '₹0',
                valueColor: c.textMuted,
                c: c,
                muted: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: _BillRow(
              label: 'OTP Warranty & Platform Fee',
              value: 'FREE',
              valueColor: c.teal,
              c: c,
            ),
          ),
          Divider(height: 24, color: c.border),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Payable',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 16,
                  color: c.textPrimary,
                ),
              ),
              Text(
                '₹${bill.grandTotal.toStringAsFixed(0)}',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 21,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: c.teal.withValues(alpha: c.isDark ? 0.12 : 0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.teal.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                Icon(Icons.verified_user_outlined, size: 17, color: c.teal),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'All itemized work billed in-app stays protected by your Completion OTP and digital receipt.',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BillRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final ServiceSphereColors c;
  final bool muted;

  const _BillRow({
    required this.label,
    required this.value,
    required this.c,
    this.valueColor,
    this.muted = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: muted ? c.textMuted : c.textSecondary,
              decoration: muted ? TextDecoration.lineThrough : null,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: valueColor ?? c.textPrimary,
          ),
        ),
      ],
    );
  }
}

class _CheckoutActionsCard extends StatelessWidget {
  final ServiceSphereColors c;
  final double total;
  final bool hasPendingApprovals;
  final bool isBusy;
  final VoidCallback onPayOnline;
  final VoidCallback onPayCash;

  const _CheckoutActionsCard({
    required this.c,
    required this.total,
    required this.hasPendingApprovals,
    required this.isBusy,
    required this.onPayOnline,
    required this.onPayCash,
  });

  @override
  Widget build(BuildContext context) {
    final bool blocked = isBusy || hasPendingApprovals;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (hasPendingApprovals) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: c.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.amber.withValues(alpha: 0.35)),
              ),
              child: Text(
                'Please Approve or Decline the requested extra work item(s) above before selecting a payment method.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: c.amber,
                ),
              ),
            ),
          ],
          SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: blocked ? null : onPayOnline,
              style: ElevatedButton.styleFrom(
                backgroundColor: c.teal,
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: isBusy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.security_rounded, size: 19),
              label: Text(
                'Pay ₹${total.toStringAsFixed(0)} Online (Razorpay)',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 50,
            child: OutlinedButton.icon(
              onPressed: blocked ? null : onPayCash,
              style: OutlinedButton.styleFrom(
                foregroundColor: c.teal,
                side: BorderSide(color: c.teal, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.payments_rounded, size: 18),
              label: Text(
                'Pay ₹${total.toStringAsFixed(0)} with Cash',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PaidConfirmationCard extends StatelessWidget {
  final ServiceSphereColors c;
  final double total;
  final String paymentMethod;
  final String paymentId;
  final String endOtp;
  final VoidCallback onOpenBillPdf;

  const _PaidConfirmationCard({
    required this.c,
    required this.total,
    required this.paymentMethod,
    required this.paymentId,
    required this.endOtp,
    required this.onOpenBillPdf,
  });

  @override
  Widget build(BuildContext context) {
    final bool isOnline = paymentMethod.toLowerCase() == 'online';
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.emerald.withValues(alpha: c.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.emerald.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          Icon(Icons.check_circle_rounded, color: c.emerald, size: 40),
          const SizedBox(height: 8),
          Text(
            'Payment Confirmed · ₹${total.toStringAsFixed(0)}',
            style: TextStyle(
              fontWeight: FontWeight.w900,
              fontSize: 17,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isOnline
                ? 'Paid online via Razorpay${paymentId.isNotEmpty ? ' ($paymentId)' : ''}'
                : 'Cash payment selected — pay directly to your partner',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12.5, color: c.textSecondary),
          ),
          if (endOtp.isNotEmpty) ...[
            const SizedBox(height: 14),
            Text(
              'COMPLETION CODE',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.8,
                color: c.emerald,
              ),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.emerald.withValues(alpha: 0.35)),
              ),
              child: Text(
                endOtp,
                style: TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 6,
                  fontFamily: 'monospace',
                  color: c.textPrimary,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Share ONLY after inspecting completed work',
              style: TextStyle(fontSize: 11.5, color: c.textSecondary),
            ),
          ],
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: OutlinedButton.icon(
              onPressed: onOpenBillPdf,
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 19),
              label: const Text(
                'Download / View Bill (PDF)',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: c.primary,
                backgroundColor: c.surface,
                side: BorderSide(color: c.primary.withValues(alpha: 0.45)),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

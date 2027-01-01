import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:servicesphereagent/core/services/payment_gateway_service.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';
import 'package:servicesphereagent/core/widgets/shimmer_box.dart';

class WalletScreen extends StatefulWidget {
  const WalletScreen({super.key});

  @override
  State<WalletScreen> createState() => _WalletScreenState();
}

class _WalletScreenState extends State<WalletScreen> {
  final User? _user = FirebaseAuth.instance.currentUser;
  final PaymentGatewayService _paymentGateway = PaymentGatewayService();
  late Razorpay _razorpay;

  double _pendingAmount = 0;
  String? _activeOrderId;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
    _paymentGateway.warmUp();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _onPaymentSuccess(PaymentSuccessResponse response) async {
    final double chargedAmount = _pendingAmount;
    final String orderId =
        (response.orderId ?? _activeOrderId ?? '').trim();
    final String paymentId = (response.paymentId ?? '').trim();
    final String signature = (response.signature ?? '').trim();

    _pendingAmount = 0;
    _activeOrderId = null;

    if (orderId.isEmpty || paymentId.isEmpty || signature.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Missing Razorpay order verification details. Contact support if debited.',
            ),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return;
    }

    if (mounted) setState(() => _isBusy = true);
    try {
      await _paymentGateway.verifyPayment(
        purpose: 'wallet_recharge',
        orderId: orderId,
        paymentId: paymentId,
        signature: signature,
      );

      if (mounted) {
        _showSuccessSheet(chargedAmount, paymentId);
      }
    } catch (e) {
      debugPrint('Error verifying wallet recharge: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Payment captured ($paymentId) but server verification failed: '
              '${e.toString().replaceAll('Exception:', '').trim()}',
            ),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 6),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  void _onPaymentError(PaymentFailureResponse response) {
    _pendingAmount = 0;
    _activeOrderId = null;
    if (mounted) {
      setState(() => _isBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            response.message ?? 'Payment failed. Please try again.',
          ),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    _pendingAmount = 0;
    _activeOrderId = null;
    if (mounted) {
      setState(() => _isBusy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Processing via ${response.walletName}...')),
      );
    }
  }

  Future<void> _startPayment(double amount) async {
    final user = _user;
    if (user == null || _isBusy) return;

    setState(() => _isBusy = true);
    try {
      final order = await _paymentGateway.createOrder(
        purpose: 'wallet_recharge',
        amount: amount,
      );

      _pendingAmount = amount;
      _activeOrderId = order.orderId;

      final options = {
        'key': order.keyId,
        'order_id': order.orderId,
        'amount': order.amountInPaise,
        'currency': order.currency,
        'name': 'ServiceSphere',
        'description': 'Wallet Recharge ₹${amount.toInt()}',
        'prefill': {
          'email': user.email ?? '',
          'contact': user.phoneNumber ?? '',
        },
        'theme': {'color': '#059669'},
        'modal': {'confirm_close': true, 'animation': true},
      };

      _razorpay.open(options);
    } catch (e) {
      _pendingAmount = 0;
      _activeOrderId = null;
      debugPrint('Razorpay wallet payment error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.toString().replaceAll('Exception:', '').trim(),
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _showCustomAmountDialog() async {
    final amount = await showDialog<double>(
      context: context,
      builder: (_) => const _CustomAmountDialog(),
    );
    if (amount != null && mounted) {
      _startPayment(amount);
    }
  }

  void _showSuccessSheet(double amount, String paymentId) {
    final c = AgentColors.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: c.primary.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle_rounded,
                color: c.primary,
                size: 46,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Payment Successful!',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              '₹${amount.toStringAsFixed(0)} added to your wallet',
              style: TextStyle(color: c.textSecondary, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Text(
              'Payment ID: $paymentId',
              style: TextStyle(
                color: c.textMuted,
                fontSize: 11.5,
                fontFamily: 'monospace',
              ),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.pop(ctx),
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Done',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _showWithdrawDialog(
    double currentBalance,
    Map<String, dynamic> agentData,
  ) async {
    final c = AgentColors.of(context);
    final bankDetails = agentData['bankDetails'] is Map<String, dynamic>
        ? Map<String, dynamic>.from(agentData['bankDetails'] as Map)
        : null;
    final savedUpi =
        (agentData['upiId'] ?? bankDetails?['upiId'] ?? '').toString().trim();

    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _WithdrawBottomSheet(
        currentBalance: currentBalance,
        initialUpiId: savedUpi,
        bankDetails: bankDetails,
      ),
    );

    if (result != null && mounted) {
      await _processWithdrawal(
        result['amount'] as double,
        upiId: (result['upiId'] as String?) ?? '',
        bankDetails: bankDetails,
      );
    }
  }

  Future<void> _processWithdrawal(
    double amount, {
    required String upiId,
    Map<String, dynamic>? bankDetails,
  }) async {
    final user = _user;
    if (user == null) return;

    try {
      final agentRef = FirebaseFirestore.instance
          .collection('agents')
          .doc(user.uid);
      final sharedId = FirebaseFirestore.instance
          .collection('withdrawals')
          .doc()
          .id;
      final txRef = FirebaseFirestore.instance
          .collection('walletTransactions')
          .doc(sharedId);
      final withdrawRef = FirebaseFirestore.instance
          .collection('withdrawals')
          .doc(sharedId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final agentSnap = await transaction.get(agentRef);
        if (!agentSnap.exists) {
          throw Exception('Agent profile not found.');
        }

        final agentData = agentSnap.data() ?? {};
        final double currentBalance =
            (agentData['walletBalance'] ?? 0).toDouble();
        if (currentBalance < amount) {
          throw Exception('Insufficient wallet balance.');
        }

        final Map<String, dynamic> agentUpdates = {
          'walletBalance': currentBalance - amount,
        };
        if (upiId.isNotEmpty) {
          agentUpdates['upiId'] = upiId;
        }
        transaction.update(agentRef, agentUpdates);

        transaction.set(txRef, {
          'agentId': user.uid,
          'amount': amount,
          'type': 'debit',
          'description': 'Withdrawal Request',
          if (upiId.isNotEmpty) 'upiId': upiId,
          'timestamp': FieldValue.serverTimestamp(),
          'status': 'pending',
        });

        transaction.set(withdrawRef, {
          'agentId': user.uid,
          'agentName': agentData['name'] ?? user.displayName ?? 'Agent',
          'amount': amount,
          if (upiId.isNotEmpty) 'upiId': upiId,
          if (bankDetails != null) 'bankDetails': bankDetails,
          'status': 'pending',
          'requestedAt': FieldValue.serverTimestamp(),
        });
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              '₹${amount.toStringAsFixed(0)} withdrawal requested. '
              'Processing within 24 hours.',
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Withdrawal failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    final user = _user;

    if (user == null) {
      return const Scaffold(body: Center(child: Text('Login Required')));
    }

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        title: Text(
          'My Wallet',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
        backgroundColor: c.surface,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: c.textPrimary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('agents')
                .doc(user.uid)
                .snapshots(),
            builder: (context, snapshot) {
              final data = snapshot.hasData && snapshot.data!.exists
                  ? snapshot.data!.data() as Map<String, dynamic>
                  : <String, dynamic>{};

              final double balance = (data['walletBalance'] ?? 0.0).toDouble();
              final bool belowQuoteThreshold = balance < 500;

              return Container(
                width: double.infinity,
                margin: const EdgeInsets.fromLTRB(16, 16, 16, 12),
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF059669), Color(0xFF0D9488)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  children: [
                    const Text(
                      'Wallet Balance',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '₹${NumberFormat('#,##0.00').format(balance)}',
                      style: const TextStyle(
                        fontSize: 36,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.6,
                      ),
                    ),
                    if (belowQuoteThreshold) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Maintain ₹500+ to submit job quotes',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: _WalletActionButton(
                            icon: Icons.add_rounded,
                            label: 'Add Money',
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _showRechargeSheet();
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _WalletActionButton(
                            icon: Icons.arrow_upward_rounded,
                            label: 'Withdraw',
                            onTap: balance >= 100
                                ? () {
                                    HapticFeedback.selectionClick();
                                    _showWithdrawDialog(balance, data);
                                  }
                                : null,
                            disabled: balance < 100,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              children: [
                Text(
                  'Transaction History',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('walletTransactions')
                  .where('agentId', isEqualTo: user.uid)
                  .orderBy('timestamp', descending: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: Text(
                      'Could not load transactions.',
                      style: TextStyle(color: c.red),
                    ),
                  );
                }

                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: 4,
                    itemBuilder: (_, __) => const JobSkeletonCard(),
                  );
                }

                final docs = snapshot.data?.docs ?? [];

                if (docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(18),
                          decoration: BoxDecoration(
                            color: c.surface,
                            shape: BoxShape.circle,
                            border: Border.all(color: c.border),
                          ),
                          child: Icon(
                            Icons.receipt_long_outlined,
                            size: 40,
                            color: c.textMuted,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          'No transactions yet',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Recharge or complete jobs to build history',
                          style: TextStyle(color: c.textSecondary, fontSize: 12),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: docs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final data = docs[index].data() as Map<String, dynamic>;
                    return _TransactionTile(data: data);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showRechargeSheet() {
    final c = AgentColors.of(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Add Money',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Select an amount or enter custom',
              style: TextStyle(color: c.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 20),
            GridView.count(
              shrinkWrap: true,
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 2.2,
              physics: const NeverScrollableScrollPhysics(),
              children: [50, 100, 200, 500, 1000, 2000]
                  .map(
                    (amount) => _QuickAmountButton(
                      amount: amount.toDouble(),
                      onTap: () {
                        Navigator.pop(ctx);
                        _startPayment(amount.toDouble());
                      },
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  _showCustomAmountDialog();
                },
                icon: const Icon(Icons.edit_outlined, size: 18),
                label: const Text('Enter Custom Amount'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

class _WalletActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool disabled;

  const _WalletActionButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.disabled = false,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: disabled
          ? Colors.white.withValues(alpha: 0.1)
          : Colors.white.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            children: [
              Icon(
                icon,
                color: disabled ? Colors.white38 : Colors.white,
                size: 22,
              ),
              const SizedBox(height: 4),
              Text(
                label,
                style: TextStyle(
                  color: disabled ? Colors.white38 : Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAmountButton extends StatelessWidget {
  final double amount;
  final VoidCallback onTap;

  const _QuickAmountButton({required this.amount, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);

    return Material(
      color: c.primary.withValues(alpha: 0.1),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: c.primary.withValues(alpha: 0.3)),
          ),
          child: Text(
            '₹${amount.toInt()}',
            style: TextStyle(
              color: c.primary,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
        ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  final Map<String, dynamic> data;

  const _TransactionTile({required this.data});

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    final bool isCredit = data['type'] == 'credit';
    final double amount = (data['amount'] ?? 0).toDouble();
    final String desc = (data['description'] ?? 'Transaction').toString();
    final String status = (data['status'] ?? 'success').toString();
    final String upiId = (data['upiId'] ?? '').toString().trim();
    final Timestamp? ts = data['timestamp'] as Timestamp?;
    final String date = ts != null
        ? DateFormat('MMM d, h:mm a').format(ts.toDate())
        : 'Just now';

    final bool isWithdrawal = desc.toLowerCase().contains('withdrawal');
    Color statusColor = isCredit ? c.primary : c.red;
    IconData tileIcon =
        isCredit ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded;
    String? badgeLabel;
    Color? badgeColor;

    if (status == 'pending') {
      statusColor = c.amber;
      tileIcon = Icons.schedule_rounded;
      badgeLabel = 'PENDING';
      badgeColor = c.amber;
    } else if (status == 'completed' && isWithdrawal) {
      statusColor = c.primary;
      tileIcon = Icons.check_circle_outline_rounded;
      badgeLabel = 'PAID';
      badgeColor = c.primary;
    } else if (status == 'rejected') {
      statusColor = c.textMuted;
      tileIcon = Icons.replay_rounded;
      badgeLabel = 'REJECTED • REFUNDED';
      badgeColor = c.red;
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: statusColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(tileIcon, color: statusColor, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  upiId.isNotEmpty ? '$desc ($upiId)' : desc,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: c.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      date,
                      style: TextStyle(color: c.textSecondary, fontSize: 11.5),
                    ),
                    if (badgeLabel != null && badgeColor != null)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: badgeColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          badgeLabel,
                          style: TextStyle(
                            color: badgeColor,
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          Text(
            status == 'rejected'
                ? '₹${amount.abs().toStringAsFixed(0)}'
                : '${isCredit ? '+' : '-'} ₹${amount.abs().toStringAsFixed(0)}',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15,
              color: statusColor,
              decoration: status == 'rejected'
                  ? TextDecoration.lineThrough
                  : TextDecoration.none,
            ),
          ),
        ],
      ),
    );
  }
}

class _WithdrawBottomSheet extends StatefulWidget {
  final double currentBalance;
  final String initialUpiId;
  final Map<String, dynamic>? bankDetails;

  const _WithdrawBottomSheet({
    required this.currentBalance,
    required this.initialUpiId,
    required this.bankDetails,
  });

  @override
  State<_WithdrawBottomSheet> createState() => _WithdrawBottomSheetState();
}

class _WithdrawBottomSheetState extends State<_WithdrawBottomSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amountController;
  late final TextEditingController _upiController;

  @override
  void initState() {
    super.initState();
    _amountController = TextEditingController();
    _upiController = TextEditingController(text: widget.initialUpiId);
  }

  @override
  void dispose() {
    _amountController.dispose();
    _upiController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    final hasBankAccount =
        widget.bankDetails?['accountNumber']?.toString().trim().isNotEmpty ??
        false;

    return Padding(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Withdraw Earnings',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Available: ₹${widget.currentBalance.toStringAsFixed(0)}',
              style: TextStyle(color: c.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 20),
            TextFormField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Amount to withdraw',
                prefixText: '₹ ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Enter an amount';
                final amount = double.tryParse(v);
                if (amount == null) return 'Invalid amount';
                if (amount < 100) return 'Minimum withdrawal is ₹100';
                if (amount > widget.currentBalance) {
                  return 'Insufficient balance';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _upiController,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: hasBankAccount
                    ? 'UPI ID (optional if using saved bank)'
                    : 'UPI ID (e.g. name@okaxis)',
                prefixIcon: const Icon(Icons.alternate_email_rounded),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              validator: (v) {
                final upi = v?.trim() ?? '';
                if (upi.isEmpty && !hasBankAccount) {
                  return 'Enter your UPI ID or add Bank Details in profile';
                }
                if (upi.isNotEmpty && !upi.contains('@')) {
                  return 'Enter a valid UPI ID (e.g. name@upi)';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: c.amber.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.amber.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: c.amber, size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      hasBankAccount
                          ? 'Payouts are processed within 24 hours via UPI or ${widget.bankDetails?['bankName'] ?? 'your saved bank'}.'
                          : 'Withdrawals are processed within 24 hours to your UPI ID.',
                      style: TextStyle(color: c.amber, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  if (_formKey.currentState!.validate()) {
                    final amount = double.parse(_amountController.text.trim());
                    final upiId = _upiController.text.trim();
                    FocusScope.of(context).unfocus();
                    Navigator.pop(context, <String, dynamic>{
                      'amount': amount,
                      'upiId': upiId,
                    });
                  }
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Request Withdrawal',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomAmountDialog extends StatefulWidget {
  const _CustomAmountDialog();

  @override
  State<_CustomAmountDialog> createState() => _CustomAmountDialogState();
}

class _CustomAmountDialogState extends State<_CustomAmountDialog> {
  final TextEditingController _controller = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    return AlertDialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.border),
      ),
      title: Text(
        'Enter Amount',
        style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
      ),
      content: Form(
        key: _formKey,
        child: TextFormField(
          controller: _controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            prefixText: '₹ ',
            hintText: 'Enter amount',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          validator: (v) {
            if (v == null || v.isEmpty) return 'Enter an amount';
            final amount = double.tryParse(v);
            if (amount == null) return 'Invalid amount';
            if (amount < 10) return 'Minimum recharge is ₹10';
            if (amount > 50000) return 'Maximum recharge is ₹50,000';
            return null;
          },
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            FocusManager.instance.primaryFocus?.unfocus();
            Navigator.of(context).pop();
          },
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              final amount = double.parse(_controller.text.trim());
              FocusManager.instance.primaryFocus?.unfocus();
              Navigator.of(context).pop(amount);
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: c.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: const Text('Proceed'),
        ),
      ],
    );
  }
}

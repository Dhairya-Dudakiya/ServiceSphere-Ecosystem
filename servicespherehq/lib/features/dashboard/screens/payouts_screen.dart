import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';

class PayoutsScreen extends StatelessWidget {
  final VoidCallback? onBack;
  final bool embedded;

  const PayoutsScreen({
    super.key,
    this.onBack,
    this.embedded = false,
  });

  // --- FUNCTION: APPROVE & MARK PAID ---
  static Future<void> handleApprove(
    BuildContext context,
    String withdrawalId,
  ) async {
    final c = AdminColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Confirm Payment',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
        content: Text(
          'Have you successfully transferred the money to the partner via UPI or Bank Transfer?',
          style: TextStyle(color: c.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: c.emerald),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, Mark Paid'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final withdrawalRef = FirebaseFirestore.instance
          .collection('withdrawals')
          .doc(withdrawalId);
      final txRef = FirebaseFirestore.instance
          .collection('walletTransactions')
          .doc(withdrawalId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        // Firestore requires all reads before any writes inside a transaction.
        final withdrawalSnap = await transaction.get(withdrawalRef);
        final txSnap = await transaction.get(txRef);

        if (!withdrawalSnap.exists) {
          throw Exception('Withdrawal request not found.');
        }
        if (withdrawalSnap.data()?['status'] != 'pending') {
          throw Exception('This payout request has already been processed.');
        }

        transaction.update(withdrawalRef, {
          'status': 'completed',
          'processedAt': FieldValue.serverTimestamp(),
        });

        if (txSnap.exists) {
          transaction.update(txRef, {'status': 'completed'});
        }
      });

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Payout marked as completed!'),
            backgroundColor: c.emerald,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: c.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  // --- FUNCTION: REJECT & REFUND ---
  static Future<void> handleReject(
    BuildContext context,
    String withdrawalId,
    String agentId,
    double amount,
  ) async {
    final c = AdminColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Reject & Refund',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.red),
        ),
        content: Text(
          'This will reject the payout and instantly refund ${formatHqCurrency(amount)} back to the partner wallet. Continue?',
          style: TextStyle(color: c.textSecondary, height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: c.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Reject & Refund'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final agentRef = FirebaseFirestore.instance
          .collection('agents')
          .doc(agentId);
      final withdrawalRef = FirebaseFirestore.instance
          .collection('withdrawals')
          .doc(withdrawalId);
      final txRef = FirebaseFirestore.instance
          .collection('walletTransactions')
          .doc(withdrawalId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        // Firestore requires all reads before any writes inside a transaction.
        final withdrawalSnap = await transaction.get(withdrawalRef);
        final agentSnapshot = await transaction.get(agentRef);
        final txSnap = await transaction.get(txRef);

        if (!withdrawalSnap.exists) {
          throw Exception('Withdrawal request not found.');
        }
        if (withdrawalSnap.data()?['status'] != 'pending') {
          throw Exception('This payout request has already been processed.');
        }
        if (!agentSnapshot.exists) {
          throw Exception('Agent not found in database.');
        }

        final double currentBalance =
            (agentSnapshot.data()?['walletBalance'] ?? 0).toDouble();

        transaction.update(agentRef, {
          'walletBalance': currentBalance + amount,
        });

        transaction.update(withdrawalRef, {
          'status': 'rejected',
          'processedAt': FieldValue.serverTimestamp(),
        });

        if (txSnap.exists) {
          transaction.update(txRef, {'status': 'rejected'});
        }
      });

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Request rejected and wallet refunded.'),
            backgroundColor: c.amber,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: c.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    final content = DefaultTabController(
      length: 2,
      child: Column(
        children: [
          if (!embedded)
            HqPageHeader(
              title: 'Partner Payouts',
              subtitle: 'Review withdrawal requests & transfer status',
              onBack: onBack ?? () => Navigator.of(context).maybePop(),
              bottom: TabBar(
                labelColor: c.primary,
                unselectedLabelColor: c.textSecondary,
                indicatorColor: c.primary,
                labelStyle: const TextStyle(fontWeight: FontWeight.w800),
                tabs: const [
                  Tab(text: 'Pending'),
                  Tab(text: 'History'),
                ],
              ),
            ),
          const Expanded(
            child: TabBarView(
              children: [
                PayoutsListView(isPendingTab: true),
                PayoutsListView(isPendingTab: false),
              ],
            ),
          ),
        ],
      ),
    );

    if (embedded) return Container(color: c.bg, child: content);
    return Scaffold(backgroundColor: c.bg, body: content);
  }
}

class PayoutsListView extends StatelessWidget {
  final bool isPendingTab;

  const PayoutsListView({super.key, required this.isPendingTab});

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    final Query query = isPendingTab
        ? FirebaseFirestore.instance
              .collection('withdrawals')
              .where('status', isEqualTo: 'pending')
        : FirebaseFirestore.instance
              .collection('withdrawals')
              .where('status', whereIn: const ['completed', 'rejected']);

    return StreamBuilder<QuerySnapshot>(
      stream: query.snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return const HqEmptyState(
            icon: Icons.error_outline_rounded,
            title: 'Could not load payouts',
            subtitle: 'Check connection and permissions, then retry.',
          );
        }

        final requests = List<QueryDocumentSnapshot>.from(
          snapshot.data?.docs ?? [],
        );

        requests.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>;
          final bData = b.data() as Map<String, dynamic>;
          final aTs = parseHqTimestamp(
            aData['processedAt'] ?? aData['requestedAt'] ?? aData['timestamp'],
          );
          final bTs = parseHqTimestamp(
            bData['processedAt'] ?? bData['requestedAt'] ?? bData['timestamp'],
          );
          return (bTs?.millisecondsSinceEpoch ?? 0).compareTo(
            aTs?.millisecondsSinceEpoch ?? 0,
          );
        });

        if (requests.isEmpty) {
          return HqEmptyState(
            icon: isPendingTab
                ? Icons.account_balance_wallet_outlined
                : Icons.history_rounded,
            title: isPendingTab
                ? 'No pending payouts'
                : 'No processed payouts yet',
            subtitle: isPendingTab
                ? 'New partner withdrawal requests will appear here.'
                : 'Approved and rejected payouts are logged here.',
            accent: isPendingTab ? c.emerald : c.indigo,
          );
        }

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('agents').snapshots(),
          builder: (context, agentSnap) {
            final Map<String, Map<String, dynamic>> agentMap = {
              for (final aDoc in (agentSnap.data?.docs ?? const []))
                aDoc.id: aDoc.data() as Map<String, dynamic>,
            };

            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
              itemCount: requests.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final requestDoc = requests[index];
                final requestData =
                    requestDoc.data() as Map<String, dynamic>;
                final agentId = (requestData['agentId'] ?? '').toString();
                final agentData = agentMap[agentId] ?? <String, dynamic>{};

                return _PayoutRequestCard(
                  withdrawalId: requestDoc.id,
                  isPendingTab: isPendingTab,
                  requestData: requestData,
                  agentData: agentData,
                  onApprove: () =>
                      PayoutsScreen.handleApprove(context, requestDoc.id),
                  onReject: () => PayoutsScreen.handleReject(
                    context,
                    requestDoc.id,
                    agentId,
                    (requestData['amount'] as num?)?.toDouble() ?? 0.0,
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}

class _PayoutRequestCard extends StatelessWidget {
  final String withdrawalId;
  final bool isPendingTab;
  final Map<String, dynamic> requestData;
  final Map<String, dynamic> agentData;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _PayoutRequestCard({
    required this.withdrawalId,
    required this.isPendingTab,
    required this.requestData,
    required this.agentData,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final double amount = (requestData['amount'] as num?)?.toDouble() ?? 0.0;
    final String status = (requestData['status'] ?? 'pending').toString();

    final DateTime? displayDt = parseHqTimestamp(
      isPendingTab
          ? (requestData['requestedAt'] ?? requestData['timestamp'])
          : (requestData['processedAt'] ??
                requestData['requestedAt'] ??
                requestData['timestamp']),
    );
    final String timeStr = displayDt != null
        ? DateFormat('MMM d, h:mm a').format(displayDt)
        : 'Just now';

    final String agentName =
        (agentData['name'] ?? requestData['agentName'] ?? 'Partner').toString();
    final double currentBalance =
        (agentData['walletBalance'] as num?)?.toDouble() ?? 0.0;

    final bankDetails = (requestData['bankDetails'] is Map)
        ? Map<String, dynamic>.from(requestData['bankDetails'] as Map)
        : (agentData['bankDetails'] is Map
              ? Map<String, dynamic>.from(agentData['bankDetails'] as Map)
              : <String, dynamic>{});

    final String resolvedUpi =
        (requestData['upiId'] ??
                agentData['upiId'] ??
                bankDetails['upiId'] ??
                '')
            .toString()
            .trim();
    final String bankSummary =
        (bankDetails['accountNumber']?.toString().isNotEmpty ?? false)
        ? '${bankDetails['bankName'] ?? 'Bank'} • ${bankDetails['accountNumber']} (${bankDetails['ifscCode'] ?? ''})'
        : 'Not added';

    final bool isRejected = status == 'rejected';
    final Color accentColor = isRejected ? c.red : c.emerald;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          leading: CircleAvatar(
            backgroundColor: accentColor.withValues(alpha: 0.14),
            radius: 22,
            child: Icon(
              isRejected
                  ? Icons.replay_rounded
                  : Icons.currency_rupee_rounded,
              color: accentColor,
            ),
          ),
          title: Row(
            children: [
              Expanded(
                child: Text(
                  agentName,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15.5,
                    color: c.textPrimary,
                  ),
                ),
              ),
              if (!isPendingTab)
                HqStatusBadge.forStatus(c, status, compact: true),
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 4),
              Text(
                formatHqCurrency(amount),
                style: TextStyle(
                  color: accentColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                isPendingTab
                    ? 'Requested • $timeStr'
                    : '${isRejected ? 'Rejected' : 'Paid'} • $timeStr',
                style: TextStyle(color: c.textSecondary, fontSize: 11.5),
              ),
            ],
          ),
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.surfaceElevated,
                borderRadius: const BorderRadius.vertical(
                  bottom: Radius.circular(18),
                ),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'UPI ID',
                        style: TextStyle(
                          color: c.textSecondary,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            resolvedUpi.isNotEmpty
                                ? resolvedUpi
                                : 'Not provided',
                            style: TextStyle(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          if (resolvedUpi.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            InkWell(
                              onTap: () {
                                Clipboard.setData(
                                  ClipboardData(text: resolvedUpi),
                                );
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('UPI ID copied!'),
                                    duration: Duration(seconds: 2),
                                  ),
                                );
                              },
                              child: Icon(
                                Icons.copy_rounded,
                                size: 16,
                                color: c.accentBlue,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _kvRow(c, 'Bank', bankSummary),
                  const SizedBox(height: 10),
                  _kvRow(
                    c,
                    'Phone',
                    (agentData['phone'] ?? 'N/A').toString(),
                  ),
                  const SizedBox(height: 10),
                  _kvRow(c, 'Current Wallet', formatHqCurrency(currentBalance)),
                  if (isPendingTab) ...[
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: onReject,
                            style: OutlinedButton.styleFrom(
                              foregroundColor: c.red,
                              side: BorderSide(color: c.red),
                            ),
                            child: const Text('Reject & Refund'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: onApprove,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: c.emerald,
                              foregroundColor: Colors.white,
                            ),
                            child: const Text('Mark Paid'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _kvRow(AdminColors c, String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: c.textSecondary,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(
              color: c.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
        ),
      ],
    );
  }
}

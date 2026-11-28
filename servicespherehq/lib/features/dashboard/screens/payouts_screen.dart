import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class PayoutsScreen extends StatelessWidget {
  final VoidCallback? onBack;

  const PayoutsScreen({super.key, this.onBack});

  void _handleBack(BuildContext context) {
    if (onBack != null) {
      onBack!();
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  // --- FUNCTION: APPROVE & MARK PAID ---
  Future<void> _handleApprove(BuildContext context, String withdrawalId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Confirm Payment',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        content: const Text(
          'Have you successfully transferred the money to the agent via UPI or Bank Transfer?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Yes, Mark Paid',
              style: TextStyle(color: Colors.white),
            ),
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
        final withdrawalSnap = await transaction.get(withdrawalRef);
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

        final txSnap = await transaction.get(txRef);
        if (txSnap.exists) {
          transaction.update(txRef, {'status': 'completed'});
        }
      });

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Payout marked as completed!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  // --- FUNCTION: REJECT & REFUND ---
  Future<void> _handleReject(
    BuildContext context,
    String withdrawalId,
    String agentId,
    double amount,
  ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Reject & Refund',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
        ),
        content: Text(
          'This will reject the payout and instantly refund ₹${NumberFormat('#,##0').format(amount)} back to the agent\'s in-app wallet. Continue?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel', style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Reject & Refund',
              style: TextStyle(color: Colors.white),
            ),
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
        final withdrawalSnap = await transaction.get(withdrawalRef);
        if (!withdrawalSnap.exists) {
          throw Exception('Withdrawal request not found.');
        }
        if (withdrawalSnap.data()?['status'] != 'pending') {
          throw Exception('This payout request has already been processed.');
        }

        final agentSnapshot = await transaction.get(agentRef);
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

        final txSnap = await transaction.get(txRef);
        if (txSnap.exists) {
          transaction.update(txRef, {'status': 'rejected'});
        }
      });

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Request rejected and wallet refunded.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF4F7FC);

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 20,
            ),
            onPressed: () => _handleBack(context),
          ),
          title: const Text(
            'Agent Payouts',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5),
          ),
          backgroundColor: isDark
              ? const Color(0xFF0F172A)
              : Colors.green.shade600,
          elevation: 0,
          foregroundColor: Colors.white,
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            labelStyle: TextStyle(fontWeight: FontWeight.bold),
            tabs: [
              Tab(text: 'Pending'),
              Tab(text: 'History'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _PayoutsList(
              isPendingTab: true,
              onApprove: (id) => _handleApprove(context, id),
              onReject: (id, agentId, amount) =>
                  _handleReject(context, id, agentId, amount),
            ),
            const _PayoutsList(isPendingTab: false),
          ],
        ),
      ),
    );
  }
}

class _PayoutsList extends StatelessWidget {
  final bool isPendingTab;
  final Future<void> Function(String withdrawalId)? onApprove;
  final Future<void> Function(
    String withdrawalId,
    String agentId,
    double amount,
  )? onReject;

  const _PayoutsList({
    required this.isPendingTab,
    this.onApprove,
    this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final subTextColor =
        isDark ? Colors.grey[400]! : const Color(0xFF64748B);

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
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Center(
            child: CircularProgressIndicator(
              color: isDark ? Colors.blueAccent : Colors.green,
            ),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              'Error loading requests',
              style: TextStyle(color: textColor),
            ),
          );
        }

        final requests = List<QueryDocumentSnapshot>.from(
          snapshot.data?.docs ?? [],
        );

        requests.sort((a, b) {
          final aData = a.data() as Map<String, dynamic>;
          final bData = b.data() as Map<String, dynamic>;
          final aTs =
              (aData['processedAt'] ??
                      aData['requestedAt'] ??
                      aData['timestamp'])
                  as Timestamp?;
          final bTs =
              (bData['processedAt'] ??
                      bData['requestedAt'] ??
                      bData['timestamp'])
                  as Timestamp?;
          final aMs = aTs?.millisecondsSinceEpoch ?? 0;
          final bMs = bTs?.millisecondsSinceEpoch ?? 0;
          return bMs.compareTo(aMs);
        });

        if (requests.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  isPendingTab
                      ? Icons.account_balance_wallet_outlined
                      : Icons.history_rounded,
                  size: 64,
                  color: isDark ? Colors.white24 : Colors.grey.shade400,
                ),
                const SizedBox(height: 16),
                Text(
                  isPendingTab
                      ? 'No pending withdrawal requests.'
                      : 'No processed payout history yet.',
                  style: TextStyle(
                    color: subTextColor,
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: requests.length,
          itemBuilder: (context, index) {
            final requestDoc = requests[index];
            final requestData = requestDoc.data() as Map<String, dynamic>;
            final agentId = (requestData['agentId'] ?? '').toString();
            final amount = (requestData['amount'] ?? 0).toDouble();
            final status = (requestData['status'] ?? 'pending').toString();

            final Timestamp? displayTs =
                (isPendingTab
                        ? (requestData['requestedAt'] ??
                              requestData['timestamp'])
                        : (requestData['processedAt'] ??
                              requestData['requestedAt'] ??
                              requestData['timestamp']))
                    as Timestamp?;
            final String timeStr = displayTs != null
                ? DateFormat('MMM d, h:mm a').format(displayTs.toDate())
                : 'Just now';

            return FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance
                  .collection('agents')
                  .doc(agentId)
                  .get(),
              builder: (context, agentSnapshot) {
                if (agentSnapshot.connectionState == ConnectionState.waiting) {
                  return Card(
                    color: cardColor,
                    margin: const EdgeInsets.only(bottom: 16.0),
                    child: const Padding(
                      padding: EdgeInsets.all(24.0),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  );
                }

                final agentData =
                    (agentSnapshot.hasData && agentSnapshot.data!.exists)
                    ? agentSnapshot.data!.data() as Map<String, dynamic>
                    : <String, dynamic>{};
                final agentName =
                    (agentData['name'] ??
                            requestData['agentName'] ??
                            'Unknown Agent')
                        .toString();
                final currentBalance =
                    (agentData['walletBalance'] ?? 0).toDouble();
                final bankDetails =
                    (requestData['bankDetails'] is Map
                            ? Map<String, dynamic>.from(
                                requestData['bankDetails'] as Map,
                              )
                            : (agentData['bankDetails'] is Map
                                  ? Map<String, dynamic>.from(
                                      agentData['bankDetails'] as Map,
                                    )
                                  : <String, dynamic>{}));

                final resolvedUpi =
                    (requestData['upiId'] ??
                            agentData['upiId'] ??
                            bankDetails['upiId'] ??
                            '')
                        .toString()
                        .trim();
                final bankSummary =
                    (bankDetails['accountNumber']?.toString().isNotEmpty ??
                        false)
                    ? '${bankDetails['bankName'] ?? 'Bank'} • ${bankDetails['accountNumber']} (${bankDetails['ifscCode'] ?? ''})'
                    : 'Not added';

                final bool isCompleted = status == 'completed';
                final bool isRejected = status == 'rejected';
                final Color accentColor = isRejected
                    ? Colors.redAccent
                    : Colors.green;

                return Container(
                  margin: const EdgeInsets.only(bottom: 16.0),
                  decoration: BoxDecoration(
                    color: cardColor,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: isDark ? 0.3 : 0.05,
                        ),
                        blurRadius: 15,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Theme(
                    data: Theme.of(
                      context,
                    ).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 8,
                      ),
                      leading: CircleAvatar(
                        backgroundColor: accentColor.withValues(alpha: 0.15),
                        radius: 24,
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
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: textColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (!isPendingTab)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: accentColor.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                isCompleted ? 'PAID' : 'REJECTED',
                                style: TextStyle(
                                  color: accentColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            'Amount: ₹${NumberFormat('#,##0').format(amount)}',
                            style: TextStyle(
                              color: isRejected
                                  ? Colors.redAccent
                                  : (isDark
                                        ? Colors.greenAccent
                                        : Colors.green.shade700),
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isPendingTab
                                ? 'Requested • $timeStr'
                                : '${isCompleted ? 'Paid' : 'Rejected'} • $timeStr',
                            style: TextStyle(color: subTextColor, fontSize: 11),
                          ),
                        ],
                      ),
                      children: [
                        Container(
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0F172A).withValues(alpha: 0.5)
                                : Colors.grey.shade50,
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(20),
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'UPI ID',
                                    style: TextStyle(
                                      color: subTextColor,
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
                                          color: textColor,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      if (resolvedUpi.isNotEmpty) ...[
                                        const SizedBox(width: 6),
                                        InkWell(
                                          onTap: () {
                                            Clipboard.setData(
                                              ClipboardData(text: resolvedUpi),
                                            );
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text('UPI ID copied!'),
                                                duration: Duration(seconds: 2),
                                              ),
                                            );
                                          },
                                          child: Icon(
                                            Icons.copy_rounded,
                                            size: 16,
                                            color: isDark
                                                ? Colors.blueAccent
                                                : Colors.green.shade700,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              _buildDetailRow(
                                'Bank',
                                bankSummary,
                                textColor,
                                subTextColor,
                              ),
                              const SizedBox(height: 12),
                              _buildDetailRow(
                                'Phone',
                                (agentData['phone'] ?? 'N/A').toString(),
                                textColor,
                                subTextColor,
                              ),
                              const SizedBox(height: 12),
                              _buildDetailRow(
                                'Current Wallet',
                                '₹${NumberFormat('#,##0').format(currentBalance)}',
                                textColor,
                                subTextColor,
                              ),
                              if (isPendingTab &&
                                  onReject != null &&
                                  onApprove != null) ...[
                                const SizedBox(height: 24),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: Colors.redAccent,
                                          side: const BorderSide(
                                            color: Colors.redAccent,
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                        ),
                                        onPressed: () => onReject!(
                                          requestDoc.id,
                                          agentId,
                                          amount,
                                        ),
                                        child: const Text(
                                          'Reject',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: ElevatedButton(
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.green,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 14,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              12,
                                            ),
                                          ),
                                          elevation: 0,
                                        ),
                                        onPressed: () =>
                                            onApprove!(requestDoc.id),
                                        child: const Text(
                                          'Mark Paid',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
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
              },
            );
          },
        );
      },
    );
  }

  Widget _buildDetailRow(
    String label,
    String value,
    Color textColor,
    Color subTextColor,
  ) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            color: subTextColor,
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
              color: textColor,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ),
      ],
    );
  }
}

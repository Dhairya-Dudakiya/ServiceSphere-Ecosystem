import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class PayoutsScreen extends StatelessWidget {
  const PayoutsScreen({super.key});

  // --- FUNCTION: APPROVE & MARK PAID ---
  Future<void> _handleApprove(BuildContext context, String withdrawalId) async {
    // 1. Show Confirmation Dialog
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

    // 2. Execute Firestore Updates (Batch)
    if (confirm == true) {
      try {
        final batch = FirebaseFirestore.instance.batch();

        // Update Admin Request
        batch.update(
          FirebaseFirestore.instance
              .collection('withdrawals')
              .doc(withdrawalId),
          {'status': 'completed', 'processedAt': FieldValue.serverTimestamp()},
        );

        // Update Agent's Wallet History UI
        batch.update(
          FirebaseFirestore.instance
              .collection('walletTransactions')
              .doc(withdrawalId),
          {'status': 'completed'},
        );

        await batch.commit();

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
  }

  // --- FUNCTION: REJECT & REFUND ---
  Future<void> _handleReject(
    BuildContext context,
    String withdrawalId,
    String agentId,
    double amount,
  ) async {
    // 1. Show Confirmation Dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text(
          'Reject & Refund',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.red),
        ),
        content: Text(
          'This will reject the payout and instantly refund ₹$amount back to the agent\'s in-app wallet. Continue?',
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

    // 2. Execute Secure Firestore Transaction
    if (confirm == true) {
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

        // A transaction ensures both the refund and the status updates happen exactly at the same time.
        await FirebaseFirestore.instance.runTransaction((transaction) async {
          final agentSnapshot = await transaction.get(agentRef);
          if (!agentSnapshot.exists)
            throw Exception("Agent not found in database.");

          double currentBalance = (agentSnapshot.data()?['walletBalance'] ?? 0)
              .toDouble();

          // Step A: Refund the wallet
          transaction.update(agentRef, {
            'walletBalance': currentBalance + amount,
          });

          // Step B: Mark request as rejected
          transaction.update(withdrawalRef, {
            'status': 'rejected',
            'processedAt': FieldValue.serverTimestamp(),
          });

          // Step C: Update Agent's Wallet History UI
          transaction.update(txRef, {'status': 'rejected'});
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
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Matching your dashboard color scheme
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF4F7FC);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final subTextColor = isDark ? Colors.grey[400] : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: const Text(
          'Pending Payouts',
          style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5),
        ),
        backgroundColor: isDark
            ? const Color(0xFF0F172A)
            : Colors.green.shade600,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('withdrawals')
            .where('status', isEqualTo: 'pending')
            .snapshots(),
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

          final requests = snapshot.data?.docs ?? [];

          if (requests.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.account_balance_wallet_outlined,
                    size: 64,
                    color: isDark ? Colors.white24 : Colors.grey.shade400,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'No pending withdrawal requests.',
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
              final agentId = requestData['agentId'] ?? '';
              final amount = (requestData['amount'] ?? 0).toDouble();

              // Handle optional timestamp safely
              String timeStr = 'Just now';
              if (requestData['requestedAt'] != null) {
                final timestamp = requestData['requestedAt'] as Timestamp;
                timeStr = DateFormat(
                  'MMM d, h:mm a',
                ).format(timestamp.toDate());
              } else if (requestData['timestamp'] != null) {
                final timestamp = requestData['timestamp'] as Timestamp;
                timeStr = DateFormat(
                  'MMM d, h:mm a',
                ).format(timestamp.toDate());
              }

              return FutureBuilder<DocumentSnapshot>(
                future: FirebaseFirestore.instance
                    .collection('agents')
                    .doc(agentId)
                    .get(),
                builder: (context, agentSnapshot) {
                  // Proper loading state handling
                  if (agentSnapshot.connectionState ==
                      ConnectionState.waiting) {
                    return Card(
                      color: cardColor,
                      margin: const EdgeInsets.only(bottom: 16.0),
                      child: const Padding(
                        padding: EdgeInsets.all(24.0),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                    );
                  }

                  // Proper error/missing data handling
                  if (agentSnapshot.hasError ||
                      !agentSnapshot.hasData ||
                      !agentSnapshot.data!.exists) {
                    return Card(
                      color: cardColor,
                      margin: const EdgeInsets.only(bottom: 16.0),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Text(
                          'Agent data missing for ID: $agentId',
                          style: const TextStyle(color: Colors.redAccent),
                        ),
                      ),
                    );
                  }

                  final agentData =
                      agentSnapshot.data!.data() as Map<String, dynamic>;
                  final currentBalance = (agentData['walletBalance'] ?? 0)
                      .toDouble();

                  // PREMIUM UI CARD
                  return Container(
                    margin: const EdgeInsets.only(bottom: 16.0),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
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
                          backgroundColor: Colors.green.withOpacity(0.15),
                          radius: 24,
                          child: const Icon(
                            Icons.currency_rupee_rounded,
                            color: Colors.green,
                          ),
                        ),
                        title: Text(
                          '${agentData['name']}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: textColor,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            Text(
                              'Requested: ₹${NumberFormat('#,##0').format(amount)}',
                              style: TextStyle(
                                color: isDark
                                    ? Colors.greenAccent
                                    : Colors.green.shade700,
                                fontWeight: FontWeight.w700,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              timeStr,
                              style: TextStyle(
                                color: subTextColor,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                        children: [
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF0F172A).withOpacity(0.5)
                                  : Colors.grey.shade50,
                              borderRadius: const BorderRadius.vertical(
                                bottom: Radius.circular(20),
                              ),
                            ),
                            child: Column(
                              children: [
                                _buildDetailRow(
                                  'UPI ID',
                                  requestData['upiId'] ?? 'Not provided',
                                  textColor,
                                  subTextColor!,
                                ),
                                const SizedBox(height: 12),
                                _buildDetailRow(
                                  'Phone',
                                  agentData['phone'] ?? 'N/A',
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
                                        onPressed: () => _handleReject(
                                          context,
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
                                        onPressed: () => _handleApprove(
                                          context,
                                          requestDoc.id,
                                        ),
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
      ),
    );
  }

  // Helper method for clean detail rows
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
        Text(
          value,
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.bold,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}

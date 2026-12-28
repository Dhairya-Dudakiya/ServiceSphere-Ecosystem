import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';
import 'package:servicespherehq/features/job/widgets/job_inspector_sheet.dart';

class RevenueDetailsScreen extends StatelessWidget {
  final bool embedded;
  final VoidCallback? onBack;

  const RevenueDetailsScreen({
    super.key,
    this.embedded = false,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    final body = StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .where('status', isEqualTo: 'completed')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = List<QueryDocumentSnapshot>.from(
          snapshot.data?.docs ?? [],
        );
        docs.sort((a, b) {
          final aMs =
              parseHqTimestamp(
                (a.data() as Map<String, dynamic>)['completedAt'] ??
                    (a.data() as Map<String, dynamic>)['createdAt'],
              )?.millisecondsSinceEpoch ??
              0;
          final bMs =
              parseHqTimestamp(
                (b.data() as Map<String, dynamic>)['completedAt'] ??
                    (b.data() as Map<String, dynamic>)['createdAt'],
              )?.millisecondsSinceEpoch ??
              0;
          return bMs.compareTo(aMs);
        });

        double totalCommission = 0;
        double grossGmv = 0;
        for (final doc in docs) {
          final d = doc.data() as Map<String, dynamic>;
          final double price = (d['price'] as num?)?.toDouble() ?? 0.0;
          grossGmv += price;
          totalCommission += price * 0.10;
        }

        return Column(
          children: [
            if (!embedded)
              HqPageHeader(
                title: 'Revenue Ledger',
                subtitle: '${docs.length} completed bookings • 10% platform fee',
                onBack: onBack ?? () => Navigator.of(context).maybePop(),
              ),
            Expanded(
              child: docs.isEmpty
                  ? HqEmptyState(
                      icon: Icons.receipt_long_rounded,
                      title: 'No revenue generated yet',
                      subtitle:
                          'Completed service transactions and 10% commission splits will log here.',
                      accent: c.emerald,
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                      itemCount: docs.length + 1,
                      itemBuilder: (context, index) {
                        if (index == 0) {
                          return Container(
                            margin: const EdgeInsets.only(bottom: 16),
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              gradient: const LinearGradient(
                                colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'NET PLATFORM COMMISSION',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.7,
                                        ),
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        formatHqCurrency(
                                          totalCommission,
                                          withSpace: true,
                                        ),
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 28,
                                          fontWeight: FontWeight.w900,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        'Gross GMV ${formatHqCurrency(grossGmv)} across ${docs.length} orders',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  child: const Icon(
                                    Icons.trending_up_rounded,
                                    color: Colors.white,
                                    size: 26,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }

                        final doc = docs[index - 1];
                        final data = doc.data() as Map<String, dynamic>;
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: _RevenueEntryCard(jobId: doc.id, data: data),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );

    if (embedded) return Container(color: c.bg, child: body);
    return Scaffold(backgroundColor: c.bg, body: body);
  }
}

class _RevenueEntryCard extends StatelessWidget {
  final String jobId;
  final Map<String, dynamic> data;

  const _RevenueEntryCard({required this.jobId, required this.data});

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final String title = (data['title'] ?? 'Service').toString();
    final String agentName = (data['agentName'] ?? 'Partner').toString();
    final double jobPrice = (data['price'] as num?)?.toDouble() ?? 0.0;
    final double commission = jobPrice * 0.10;
    final DateTime? completedAt =
        parseHqTimestamp(data['completedAt'] ?? data['createdAt']);
    final String dateStr = completedAt != null
        ? DateFormat('MMM d • h:mm a').format(completedAt)
        : 'Unknown';

    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => showJobInspectorSheet(
          context,
          jobId: jobId,
          initialData: data,
        ),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: c.emerald.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: Icon(
                  Icons.call_received_rounded,
                  color: c.emerald,
                  size: 20,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$agentName • $dateStr',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '+ ${formatHqCurrency(commission)}',
                    style: TextStyle(
                      color: c.emerald,
                      fontWeight: FontWeight.w800,
                      fontSize: 15.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '10% of ${formatHqCurrency(jobPrice)}',
                    style: TextStyle(
                      color: c.textMuted,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

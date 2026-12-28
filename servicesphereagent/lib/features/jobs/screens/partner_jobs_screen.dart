import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';
import 'package:servicesphereagent/core/widgets/shimmer_box.dart';
import 'package:servicesphereagent/features/jobs/screens/job_details_screen.dart';
import 'package:servicesphereagent/features/jobs/widgets/partner_job_timeline.dart';

/// Tabbed My Jobs hub embedded cleanly in Partner Bottom Nav (mirroring Customer's
/// MyBookingsScreen) covering Active (accepted + in_progress) and Completed tasks.
class PartnerJobsScreen extends StatelessWidget {
  final bool showBackButton;
  final int initialTabIndex;

  const PartnerJobsScreen({
    super.key,
    this.showBackButton = false,
    this.initialTabIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final c = AgentColors.of(context);

    return DefaultTabController(
      length: 2,
      initialIndex: initialTabIndex,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: AppBar(
          automaticallyImplyLeading: showBackButton,
          title: Text(
            'My Jobs',
            style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
          ),
          backgroundColor: c.surface,
          foregroundColor: c.textPrimary,
          elevation: 0,
          centerTitle: true,
          bottom: TabBar(
            labelColor: c.primary,
            unselectedLabelColor: c.textMuted,
            indicatorColor: c.primary,
            indicatorWeight: 2.5,
            labelStyle: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13.5,
            ),
            tabs: const [
              Tab(text: 'Active'),
              Tab(text: 'Completed'),
            ],
          ),
        ),
        body: user == null
            ? const Center(child: Text('Please log in to view your jobs.'))
            : StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('serviceRequests')
                    .where('agentId', isEqualTo: user.uid)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: 3,
                      itemBuilder: (_, __) => const JobSkeletonCard(),
                    );
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Could not load jobs right now.',
                        style: TextStyle(color: c.textSecondary),
                      ),
                    );
                  }

                  final allDocs = List<QueryDocumentSnapshot>.from(
                    snapshot.data?.docs ?? [],
                  );
                  allDocs.sort((a, b) {
                    final aTs = ((a.data() as Map)['updatedAt'] ??
                        (a.data() as Map)['acceptedAt'] ??
                        (a.data() as Map)['createdAt']) as Timestamp?;
                    final bTs = ((b.data() as Map)['updatedAt'] ??
                        (b.data() as Map)['acceptedAt'] ??
                        (b.data() as Map)['createdAt']) as Timestamp?;
                    if (aTs == null && bTs == null) return 0;
                    if (aTs == null) return 1;
                    if (bTs == null) return -1;
                    return bTs.compareTo(aTs);
                  });

                  final activeDocs = allDocs.where((doc) {
                    final s = ((doc.data() as Map)['status'] ?? '').toString();
                    return s == 'accepted' || s == 'in_progress';
                  }).toList();
                  final completedDocs = allDocs.where((doc) {
                    final s = ((doc.data() as Map)['status'] ?? '').toString();
                    return s == 'completed';
                  }).toList();

                  return TabBarView(
                    children: [
                      _PartnerJobsList(
                        docs: activeDocs,
                        emptyIcon: Icons.assignment_turned_in_outlined,
                        emptyMessage:
                            'No active jobs right now.\nExplore Marketplace to submit quotes!',
                      ),
                      _PartnerJobsList(
                        docs: completedDocs,
                        emptyIcon: Icons.history_rounded,
                        emptyMessage: 'No completed jobs yet.',
                        isCompletedTab: true,
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _PartnerJobsList extends StatelessWidget {
  final List<QueryDocumentSnapshot> docs;
  final IconData emptyIcon;
  final String emptyMessage;
  final bool isCompletedTab;

  const _PartnerJobsList({
    required this.docs,
    required this.emptyIcon,
    required this.emptyMessage,
    this.isCompletedTab = false,
  });

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    if (docs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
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
                child: Icon(emptyIcon, size: 42, color: c.textMuted),
              ),
              const SizedBox(height: 16),
              Text(
                emptyMessage,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      itemCount: docs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (context, index) {
        final doc = docs[index];
        final data = doc.data() as Map<String, dynamic>;
        return _PartnerJobCard(
          data: data,
          isCompletedTab: isCompletedTab,
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => JobDetailsScreen(jobId: doc.id, jobData: data),
            ),
          ),
        );
      },
    );
  }
}

class _PartnerJobCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isCompletedTab;
  final VoidCallback onTap;

  const _PartnerJobCard({
    required this.data,
    required this.isCompletedTab,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    final String title = (data['title'] ?? 'Service Job').toString();
    final String category = (data['category'] ?? 'General').toString();
    final String customerName = (data['customerName'] ?? 'Customer').toString();
    final String address = (data['address'] ?? 'Address unavailable').toString();
    final String status = (data['status'] ?? 'accepted').toString();
    final String paymentStatus = (data['paymentStatus'] ?? 'pending').toString();
    final double price = (data['price'] ?? 0).toDouble();
    final Timestamp? ts = isCompletedTab
        ? (data['completedAt'] ?? data['createdAt']) as Timestamp?
        : (data['scheduledTime'] ?? data['acceptedAt'] ?? data['createdAt'])
            as Timestamp?;

    final String dateText = ts != null
        ? DateFormat('MMM d, h:mm a').format(ts.toDate())
        : 'Scheduled';

    final Color accent = status == 'completed'
        ? c.primary
        : (status == 'in_progress'
            ? (paymentStatus == 'paid' ? c.primary : c.teal)
            : c.accentBlue);

    final String statusLabel = switch (status) {
      'completed' => 'COMPLETED',
      'in_progress' => paymentStatus == 'paid'
          ? 'PAID · VERIFY END CODE'
          : (paymentStatus == 'pending_payment'
              ? 'AWAITING PAYMENT'
              : 'IN PROGRESS'),
      _ => 'CONFIRMED',
    };

    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      isCompletedTab
                          ? Icons.task_alt_rounded
                          : Icons.handyman_rounded,
                      color: accent,
                      size: 20,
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
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                            color: c.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w800,
                            color: c.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          '$customerName · $dateText',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: c.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 9.5,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '₹${price.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PartnerJobTimeline(
                status: status,
                paymentStatus: paymentStatus,
              ),
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 13,
                    color: c.textMuted,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      address,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12, color: c.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Open details →',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: c.primary,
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

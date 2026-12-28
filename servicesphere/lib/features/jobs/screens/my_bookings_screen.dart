import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:servicesphere/core/theme/app_theme.dart';
import 'package:servicesphere/core/widgets/shimmer_box.dart';
import 'package:servicesphere/features/jobs/widgets/booking_card.dart';

class MyBookingsScreen extends StatelessWidget {
  final String? highlightJobId;
  final int initialTabIndex;
  final bool showBackButton;
  final String? processingPaymentJobId;
  final void Function({
    required String jobId,
    required String title,
    required double price,
  })? onPayOnline;

  const MyBookingsScreen({
    super.key,
    this.highlightJobId,
    this.initialTabIndex = 0,
    this.showBackButton = true,
    this.processingPaymentJobId,
    this.onPayOnline,
  });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final c = ServiceSphereColors.of(context);

    return DefaultTabController(
      length: 3,
      initialIndex: initialTabIndex,
      child: Scaffold(
        backgroundColor: c.bg,
        appBar: AppBar(
          automaticallyImplyLeading: showBackButton,
          title: Text(
            'My Bookings',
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
              Tab(text: 'Cancelled'),
            ],
          ),
        ),
        body: user == null
            ? const Center(child: Text('Please log in to view bookings.'))
            : StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('serviceRequests')
                    .where('customerId', isEqualTo: user.uid)
                    .orderBy('createdAt', descending: true)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: 3,
                      itemBuilder: (_, __) => const BookingSkeletonCard(),
                    );
                  }
                  if (snapshot.hasError) {
                    return Center(
                      child: Text(
                        'Could not load bookings.',
                        style: TextStyle(color: c.textSecondary),
                      ),
                    );
                  }

                  final allDocs = snapshot.data?.docs ?? [];
                  final activeDocs = allDocs.where((doc) {
                    final s = (doc.data() as Map)['status'] ?? 'pending';
                    return s != 'completed' && s != 'cancelled';
                  }).toList();
                  final completedDocs = allDocs.where((doc) {
                    return (doc.data() as Map)['status'] == 'completed';
                  }).toList();
                  final cancelledDocs = allDocs.where((doc) {
                    return (doc.data() as Map)['status'] == 'cancelled';
                  }).toList();

                  return TabBarView(
                    children: [
                      _BookingsTabList(
                        docs: activeDocs,
                        emptyMessage: 'No active bookings right now.',
                        emptyIcon: Icons.calendar_today_outlined,
                        highlightJobId: highlightJobId,
                        showBookAgain: false,
                        processingPaymentJobId: processingPaymentJobId,
                        onPayOnline: onPayOnline,
                      ),
                      _BookingsTabList(
                        docs: completedDocs,
                        emptyMessage: 'No completed services yet.',
                        emptyIcon: Icons.check_circle_outline_rounded,
                        highlightJobId: highlightJobId,
                        showBookAgain: true,
                        processingPaymentJobId: processingPaymentJobId,
                        onPayOnline: onPayOnline,
                      ),
                      _BookingsTabList(
                        docs: cancelledDocs,
                        emptyMessage: 'No cancelled requests.',
                        emptyIcon: Icons.cancel_outlined,
                        highlightJobId: highlightJobId,
                        showBookAgain: true,
                        processingPaymentJobId: processingPaymentJobId,
                        onPayOnline: onPayOnline,
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }
}

class _BookingsTabList extends StatelessWidget {
  final List<QueryDocumentSnapshot> docs;
  final String emptyMessage;
  final IconData emptyIcon;
  final String? highlightJobId;
  final bool showBookAgain;
  final String? processingPaymentJobId;
  final void Function({
    required String jobId,
    required String title,
    required double price,
  })? onPayOnline;

  const _BookingsTabList({
    required this.docs,
    required this.emptyMessage,
    required this.emptyIcon,
    required this.highlightJobId,
    required this.showBookAgain,
    this.processingPaymentJobId,
    this.onPayOnline,
  });

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);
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

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
      itemCount: docs.length,
      itemBuilder: (context, index) {
        final doc = docs[index];
        final data = doc.data() as Map<String, dynamic>;
        final title = (data['title'] ?? 'Service').toString();
        return BookingCard(
          key: ValueKey(doc.id),
          data: data,
          jobId: doc.id,
          isProcessingPayment: processingPaymentJobId == doc.id,
          showBookAgain: showBookAgain,
          isHighlighted: highlightJobId == doc.id,
          onPayOnline: (price) {
            if (onPayOnline != null) {
              onPayOnline!(jobId: doc.id, title: title, price: price);
            } else {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  behavior: SnackBarBehavior.floating,
                  content: Text(
                    'Open the Bookings tab on Home to complete online payment.',
                  ),
                ),
              );
            }
          },
        );
      },
    );
  }
}

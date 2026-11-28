import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:servicesphere/features/jobs/widgets/booking_card.dart';

class MyBookingsScreen extends StatelessWidget {
  final String? highlightJobId;
  final int initialTabIndex;

  const MyBookingsScreen({
    super.key,
    this.highlightJobId,
    this.initialTabIndex = 0,
  });

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF5F6FA);
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);

    return DefaultTabController(
      length: 3,
      initialIndex: initialTabIndex,
      child: Scaffold(
        backgroundColor: bgColor,
        appBar: AppBar(
          title: Text(
            'My Bookings',
            style: TextStyle(fontWeight: FontWeight.w800, color: textColor),
          ),
          backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
          foregroundColor: textColor,
          elevation: 0,
          centerTitle: true,
          bottom: TabBar(
            labelColor: Theme.of(context).colorScheme.primary,
            unselectedLabelColor: Colors.grey,
            indicatorColor: Theme.of(context).colorScheme.primary,
            labelStyle: const TextStyle(fontWeight: FontWeight.bold),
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
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return const Center(
                      child: Text('Could not load bookings.'),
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
                      ),
                      _BookingsTabList(
                        docs: completedDocs,
                        emptyMessage: 'No completed services yet.',
                        emptyIcon: Icons.check_circle_outline_rounded,
                        highlightJobId: highlightJobId,
                        showBookAgain: true,
                      ),
                      _BookingsTabList(
                        docs: cancelledDocs,
                        emptyMessage: 'No cancelled requests.',
                        emptyIcon: Icons.cancel_outlined,
                        highlightJobId: highlightJobId,
                        showBookAgain: true,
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

  const _BookingsTabList({
    required this.docs,
    required this.emptyMessage,
    required this.emptyIcon,
    required this.highlightJobId,
    required this.showBookAgain,
  });

  @override
  Widget build(BuildContext context) {
    if (docs.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(emptyIcon, size: 54, color: Colors.grey[400]),
            const SizedBox(height: 12),
            Text(
              emptyMessage,
              style: TextStyle(color: Colors.grey[500], fontSize: 15),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: docs.length,
      itemBuilder: (context, index) {
        final doc = docs[index];
        final data = doc.data() as Map<String, dynamic>;
        return BookingCard(
          key: ValueKey(doc.id),
          data: data,
          jobId: doc.id,
          isProcessingPayment: false,
          showBookAgain: showBookAgain,
          isHighlighted: highlightJobId == doc.id,
          onPayOnline: (_) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Complete online payment from your Home screen Active Bookings.',
                ),
              ),
            );
          },
        );
      },
    );
  }
}

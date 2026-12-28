import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';
import 'package:servicesphereagent/features/auth/screens/agent_profile_setup_screen.dart';
import 'package:servicesphereagent/features/auth/services/auth_services.dart';

class AgentNotificationScreen extends StatelessWidget {
  const AgentNotificationScreen({super.key});

  Future<void> _dismissNotification(String docId) async {
    // We use a separate flag so hiding it here doesn't hide it for the customer
    await FirebaseFirestore.instance
        .collection('serviceRequests')
        .doc(docId)
        .update({'isHiddenFromAgent': true});
  }

  Future<void> _clearAll(BuildContext context, String agentId) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: isDark ? const Color(0xFF2A2A2A) : Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.delete_sweep_rounded, color: Colors.red.shade400),
            const SizedBox(width: 8),
            Text(
              "Clear All?",
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
          ],
        ),
        content: Text(
          "This will clear all notifications from your dashboard.",
          style: TextStyle(
            color: isDark ? Colors.grey[400] : const Color(0xFF64748B),
            fontWeight: FontWeight.w500,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(
              "Cancel",
              style: TextStyle(
                color: isDark ? Colors.grey[400] : const Color(0xFF64748B),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: isDark
                  ? Colors.red.withValues(alpha: 0.2)
                  : Colors.red.shade50,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: Text(
              "Clear",
              style: TextStyle(
                color: isDark ? Colors.red.shade300 : Colors.red.shade700,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      // Fetch all jobs assigned to this agent
      final snapshot = await FirebaseFirestore.instance
          .collection('serviceRequests')
          .where('agentId', isEqualTo: agentId)
          .get();

      final batch = FirebaseFirestore.instance.batch();
      for (var doc in snapshot.docs) {
        batch.update(doc.reference, {'isHiddenFromAgent': true});
      }
      await batch.commit();
    }
  }

  @override
  Widget build(BuildContext context) {
    final agent = FirebaseAuth.instance.currentUser;
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Premium Colors
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF4F7FC);
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(
          "Notifications",
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: textColor,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: textColor,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (agent != null)
            Container(
              margin: const EdgeInsets.only(right: 12),
              decoration: BoxDecoration(
                color: Colors.red.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                icon: Icon(
                  Icons.delete_sweep_rounded,
                  color: Colors.red.shade400,
                  size: 20,
                ),
                tooltip: "Clear All",
                onPressed: () => _clearAll(context, agent.uid),
              ),
            ),
        ],
      ),
      body: agent == null
          ? const Center(child: Text("Please log in to see notifications"))
          : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('agents')
                  .doc(agent.uid)
                  .snapshots(),
              builder: (context, agentSnap) {
                final agentData =
                    agentSnap.data?.data() ?? <String, dynamic>{};
                final profileStatus = PartnerProfileStatus.fromMap(agentData);

                return StreamBuilder<QuerySnapshot>(
                  // Listen to jobs where this specific agent is assigned
                  stream: FirebaseFirestore.instance
                      .collection('serviceRequests')
                      .where('agentId', isEqualTo: agent.uid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting &&
                        !snapshot.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    final allDocs = snapshot.data?.docs ?? [];

                    // Filter out notifications the agent has explicitly swiped away
                    final docs = allDocs.where((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      // We only care about jobs that have moved past pending_quote
                      final status = data['status'] ?? '';
                      final isHidden = data['isHiddenFromAgent'] == true;
                      return !isHidden &&
                          (status == 'accepted' ||
                              status == 'in_progress' ||
                              status == 'completed');
                    }).toList();

                    if (docs.isEmpty && !profileStatus.hasPendingDetails) {
                      return Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: const EdgeInsets.all(24),
                              decoration: BoxDecoration(
                                color: isDark
                                    ? const Color(0xFF2A2A2A)
                                    : Colors.white,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.notifications_off_rounded,
                                size: 64,
                                color: isDark
                                    ? Colors.white24
                                    : Colors.grey.shade300,
                              ),
                            ),
                            const SizedBox(height: 24),
                            Text(
                              "All caught up!",
                              style: TextStyle(
                                color: textColor,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              "When customers accept your quotes,\nthey will appear here.",
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: isDark
                                    ? Colors.grey[400]
                                    : Colors.grey.shade500,
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      );
                    }

                    // Sort newest first based on acceptedAt or createdAt
                    docs.sort((a, b) {
                      final Timestamp? tA =
                          (a.data() as Map)['acceptedAt'] ??
                          (a.data() as Map)['createdAt'];
                      final Timestamp? tB =
                          (b.data() as Map)['acceptedAt'] ??
                          (b.data() as Map)['createdAt'];
                      if (tA == null || tB == null) return 0;
                      return tB.compareTo(tA);
                    });

                    final showReminder = profileStatus.hasPendingDetails;
                    final totalCount =
                        docs.length + (showReminder ? 1 : 0);

                    return ListView.separated(
                      padding: const EdgeInsets.all(20),
                      itemCount: totalCount,
                      separatorBuilder: (ctx, i) => const SizedBox(height: 16),
                      itemBuilder: (context, index) {
                        if (showReminder && index == 0) {
                          return _IncompleteProfileNotificationCard(
                            remainingItems: profileStatus.remainingItems,
                            onCompleteTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AgentProfileSetupScreen(
                                  isPostSkipEdit: true,
                                ),
                              ),
                            ),
                          );
                        }

                        final doc = docs[showReminder ? index - 1 : index];
                        return Dismissible(
                          key: Key(doc.id),
                          direction: DismissDirection.horizontal,
                          background: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.red.shade400,
                                  Colors.red.shade600,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            alignment: Alignment.centerLeft,
                            padding: const EdgeInsets.only(left: 24),
                            child: const Icon(
                              Icons.delete_sweep_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          secondaryBackground: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Colors.red.shade600,
                                  Colors.red.shade400,
                                ],
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 24),
                            child: const Icon(
                              Icons.delete_sweep_rounded,
                              color: Colors.white,
                              size: 28,
                            ),
                          ),
                          onDismissed: (direction) {
                            _dismissNotification(doc.id);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text("Notification cleared"),
                                behavior: SnackBarBehavior.floating,
                                backgroundColor: isDark
                                    ? Colors.white
                                    : const Color(0xFF1E293B),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                duration: const Duration(seconds: 2),
                              ),
                            );
                          },
                          child: _AgentNotificationTile(
                            data: doc.data() as Map<String, dynamic>,
                            isDark: isDark,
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
}

class _IncompleteProfileNotificationCard extends StatelessWidget {
  final List<String> remainingItems;
  final VoidCallback onCompleteTap;

  const _IncompleteProfileNotificationCard({
    required this.remainingItems,
    required this.onCompleteTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.amber.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: c.amber.withValues(alpha: c.isDark ? 0.12 : 0.08),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: c.amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  Icons.assignment_late_rounded,
                  color: c.amber,
                  size: 24,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Profile Details Remaining (${remainingItems.length})',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Fill in your remaining details so customers can discover and contact you:',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: remainingItems
                .map(
                  (item) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: c.amber.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: c.amber.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Text(
                      item,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: c.amber,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: onCompleteTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: c.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: const Text(
                'Fill Remaining Details',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AgentNotificationTile extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool isDark;

  const _AgentNotificationTile({required this.data, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final status = data['status'] ?? 'pending';
    final title = data['title'] ?? 'Service Job';
    final customerName = data['customerName'] ?? 'A customer';
    final Timestamp? time = data['acceptedAt'] ?? data['createdAt'];

    String timeStr = 'Just now';
    if (time != null) {
      timeStr = DateFormat('MMM d • h:mm a').format(time.toDate());
    }

    Color iconColor;
    IconData iconData;
    String message;

    // Agent-specific message logic
    if (status == 'completed') {
      iconColor = isDark ? Colors.green.shade400 : Colors.green;
      iconData = Icons.task_alt_rounded;
      message = "Job Completed! Payment for '$title' has been processed.";
    } else if (status == 'accepted') {
      iconColor = isDark ? Colors.blue.shade300 : Colors.blueAccent;
      iconData = Icons.thumb_up_alt_rounded;
      message =
          "Quote Approved! $customerName accepted your quote for '$title'.";
    } else if (status == 'in_progress') {
      iconColor = isDark ? Colors.orange.shade300 : Colors.orange;
      iconData = Icons.build_circle_rounded;
      message = "Job Started! You are currently working on '$title'.";
    } else {
      iconColor = isDark ? Colors.grey.shade400 : Colors.grey;
      iconData = Icons.info_outline_rounded;
      message = "Update regarding your job '$title'.";
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(iconData, color: iconColor, size: 24),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  message,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: isDark ? Colors.white : const Color(0xFF1E293B),
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  timeStr,
                  style: TextStyle(
                    color: isDark ? Colors.grey[400] : const Color(0xFF94A3B8),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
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

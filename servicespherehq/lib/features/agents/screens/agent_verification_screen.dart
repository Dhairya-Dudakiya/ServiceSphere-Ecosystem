import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';

class AgentVerificationScreen extends StatelessWidget {
  final VoidCallback? onBack;
  final bool embedded;

  const AgentVerificationScreen({
    super.key,
    this.onBack,
    this.embedded = false,
  });

  Future<void> _approveAgent(BuildContext context, String uid) async {
    final c = AdminColors.of(context);
    try {
      await FirebaseFirestore.instance.collection('agents').doc(uid).update({
        'isVerified': true,
        'verificationStatus': 'verified',
        'verifiedAt': FieldValue.serverTimestamp(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Partner approved and activated!'),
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

  Future<void> _rejectAgent(BuildContext context, String uid) async {
    final c = AdminColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Reject Verification?',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
        content: Text(
          'This returns the application to the partner so they can resubmit valid KYC documents.',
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
            child: const Text('Reject'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await FirebaseFirestore.instance.collection('agents').doc(uid).update({
        'isVerified': false,
        'verificationSubmitted': false,
        'verificationStatus': 'rejected',
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Partner verification rejected.'),
            backgroundColor: c.red,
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

    final body = Column(
      children: [
        if (!embedded)
          HqPageHeader(
            title: 'KYC Approvals',
            subtitle: 'Verify partner identity documents before dispatch',
            onBack: onBack ?? () => Navigator.of(context).maybePop(),
          ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('agents')
                .where('verificationSubmitted', isEqualTo: true)
                .where('isVerified', isEqualTo: false)
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = snapshot.data?.docs ?? [];
              if (docs.isEmpty) {
                return HqEmptyState(
                  icon: Icons.verified_user_rounded,
                  title: 'Inbox Zero',
                  subtitle: 'No pending partner verifications in the queue.',
                  accent: c.emerald,
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
                itemCount: docs.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final doc = docs[index];
                  final data = doc.data() as Map<String, dynamic>;
                  return _KycReviewCard(
                    uid: doc.id,
                    data: data,
                    onApprove: () => _approveAgent(context, doc.id),
                    onReject: () => _rejectAgent(context, doc.id),
                  );
                },
              );
            },
          ),
        ),
      ],
    );

    if (embedded) return Container(color: c.bg, child: body);
    return Scaffold(backgroundColor: c.bg, body: body);
  }
}

class _KycReviewCard extends StatelessWidget {
  final String uid;
  final Map<String, dynamic> data;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _KycReviewCard({
    required this.uid,
    required this.data,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final String name = (data['name'] ?? 'Unknown').toString();
    final String email = (data['email'] ?? 'No Email').toString();
    final String phone = (data['phone'] ?? 'No Phone').toString();
    final String category = (data['category'] ?? 'Service Partner').toString();
    final String docType = (data['verificationDocType'] ?? 'ID').toString();
    final String docNumber =
        (data['verificationDocNumber'] ?? '---').toString();
    final DateTime? submitted = parseHqTimestamp(data['submittedAt']);
    final String dateStr = submitted != null
        ? DateFormat('MMM d, h:mm a').format(submitted)
        : 'Submitted recently';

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
          Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: c.amber.withValues(alpha: 0.16),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    color: c.amber,
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16.5,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$category • $email',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: c.textSecondary, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              HqStatusBadge(label: 'REVIEW', color: c.amber, compact: true),
            ],
          ),
          Divider(height: 24, color: c.border),
          _KycRow(icon: Icons.phone_outlined, label: 'Phone', value: phone),
          const SizedBox(height: 8),
          _KycRow(
            icon: Icons.badge_outlined,
            label: docType,
            value: docNumber,
            trailing: IconButton(
              icon: Icon(Icons.copy_rounded, size: 17, color: c.accentBlue),
              tooltip: 'Copy document ID',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: docNumber));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Document number copied'),
                    duration: Duration(seconds: 2),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 8),
          _KycRow(
            icon: Icons.access_time_rounded,
            label: 'Submitted',
            value: dateStr,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onReject,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.red,
                    side: BorderSide(color: c.red),
                  ),
                  icon: const Icon(Icons.close_rounded, size: 18),
                  label: const Text('Reject'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: onApprove,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c.emerald,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: const Text('Approve'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _KycRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  const _KycRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    return Row(
      children: [
        Icon(icon, size: 17, color: c.textSecondary),
        const SizedBox(width: 10),
        Text(
          '$label: ',
          style: TextStyle(
            color: c.textSecondary,
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              color: c.textPrimary,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

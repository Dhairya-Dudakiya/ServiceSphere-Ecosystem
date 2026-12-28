import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';
import 'package:url_launcher/url_launcher.dart';

/// Opens an interactive Job & Dispatch Inspector bottom sheet with live chat audit
/// and Admin controls (Release to Pending, Mark Completed, Force Cancel).
Future<void> showJobInspectorSheet(
  BuildContext context, {
  required String jobId,
  required Map<String, dynamic> initialData,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _JobInspectorSheet(jobId: jobId, initialData: initialData),
  );
}

class _JobInspectorSheet extends StatefulWidget {
  final String jobId;
  final Map<String, dynamic> initialData;

  const _JobInspectorSheet({
    required this.jobId,
    required this.initialData,
  });

  @override
  State<_JobInspectorSheet> createState() => _JobInspectorSheetState();
}

class _JobInspectorSheetState extends State<_JobInspectorSheet> {
  bool _showChat = false;
  bool _isMutating = false;

  Future<void> _releaseToPending() async {
    final c = AdminColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Release Back to Queue?',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
        content: Text(
          'This detaches the currently assigned partner and re-opens this job as "pending_quote" so new partners can bid.',
          style: TextStyle(color: c.textSecondary, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: c.indigo),
            child: const Text('Release Job'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _isMutating = true);
    try {
      await FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId)
          .update({
            'status': 'pending_quote',
            'agentId': FieldValue.delete(),
            'agentName': FieldValue.delete(),
            'price': 0.0,
            'adminReleasedAt': FieldValue.serverTimestamp(),
          });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Job released back to pending quotes.'),
            backgroundColor: c.indigo,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: c.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _markCompletedAdmin() async {
    final c = AdminColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Complete Job (Admin Override)?',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
        content: Text(
          'Marks this booking as completed and records completion timestamp. Use only after verifying service delivery.',
          style: TextStyle(color: c.textSecondary, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: c.emerald),
            child: const Text('Mark Completed'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _isMutating = true);
    try {
      await FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId)
          .update({
            'status': 'completed',
            'completedAt': FieldValue.serverTimestamp(),
            'completedByAdmin': true,
          });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Job marked completed.'),
            backgroundColor: c.emerald,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: c.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  Future<void> _forceCancel() async {
    final c = AdminColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: c.red, size: 24),
            const SizedBox(width: 8),
            Text(
              'Force Cancel Job?',
              style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
            ),
          ],
        ),
        content: Text(
          'Instantly sets status to "cancelled" for both Customer and Partner. This cannot be undone.',
          style: TextStyle(color: c.textSecondary, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Job'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(backgroundColor: c.red),
            child: const Text('Terminate Job'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _isMutating = true);
    try {
      await FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId)
          .update({
            'status': 'cancelled',
            'cancelledBy': 'admin',
            'cancelledAt': FieldValue.serverTimestamp(),
          });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Job terminated by Admin HQ.'),
            backgroundColor: c.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: c.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isMutating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: c.borderStrong)),
      ),
      child: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('serviceRequests')
            .doc(widget.jobId)
            .snapshots(),
        builder: (context, snap) {
          final data =
              (snap.hasData && snap.data!.exists)
              ? Map<String, dynamic>.from(snap.data!.data() as Map)
              : widget.initialData;

          final title = (data['title'] ?? 'Service Request').toString();
          final description = (data['description'] ?? '').toString().trim();
          final category = (data['category'] ?? 'General').toString();
          final status = (data['status'] ?? 'pending').toString();
          final paymentStatus = (data['paymentStatus'] ?? 'pending').toString();
          final customerName = (data['customerName'] ?? 'Customer').toString();
          final customerPhone = (data['customerPhone'] ?? '').toString().trim();
          final agentName = (data['agentName'] ?? '').toString().trim();
          final preferredAgent =
              (data['preferredAgentName'] ?? '').toString().trim();
          final address = (data['address'] ?? 'Address not provided').toString();
          final imageUrl = (data['imageUrl'] ?? '').toString().trim();
          final double price = (data['price'] as num?)?.toDouble() ?? 0.0;
          final double commission = price * 0.10;
          final DateTime? created = parseHqTimestamp(data['createdAt']);
          final DateTime? scheduled = parseHqTimestamp(data['scheduledTime']);

          final bool isTerminal =
              status == 'completed' || status == 'cancelled';
          final bool canRelease =
              status == 'accepted' ||
              status == 'in_progress' ||
              status == 'pending_approval';

          return Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: c.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 14, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              HqStatusBadge(
                                label: category.toUpperCase(),
                                color: c.accentBlue,
                                compact: true,
                              ),
                              const SizedBox(width: 8),
                              HqStatusBadge.forStatus(c, status, compact: true),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text(
                            title,
                            style: TextStyle(
                              fontSize: 18.5,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: c.border),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Financial strip
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: c.surfaceElevated,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: c.border),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _DetailMetric(
                                label: 'JOB VALUE',
                                value: formatHqCurrency(price),
                                color: c.textPrimary,
                              ),
                            ),
                            Container(width: 1, height: 32, color: c.border),
                            Expanded(
                              child: _DetailMetric(
                                label: '10% HQ FEE',
                                value: formatHqCurrency(commission),
                                color: c.emerald,
                              ),
                            ),
                            Container(width: 1, height: 32, color: c.border),
                            Expanded(
                              child: Column(
                                children: [
                                  Text(
                                    'PAYMENT',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: c.textMuted,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  HqStatusBadge.forStatus(
                                    c,
                                    paymentStatus,
                                    compact: true,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (description.isNotEmpty) ...[
                        Text(
                          description,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 13.5,
                            height: 1.45,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      if (imageUrl.isNotEmpty) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.network(
                            imageUrl,
                            height: 160,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],

                      _InfoTileRow(
                        icon: Icons.person_outline_rounded,
                        label: 'Customer',
                        value: customerName,
                        trailing: customerPhone.isNotEmpty
                            ? IconButton(
                                onPressed: () => launchUrl(
                                  Uri.parse('tel:$customerPhone'),
                                ),
                                icon: Icon(
                                  Icons.phone_in_talk_rounded,
                                  color: c.emerald,
                                  size: 20,
                                ),
                                tooltip: 'Call $customerPhone',
                              )
                            : null,
                      ),
                      _InfoTileRow(
                        icon: Icons.engineering_outlined,
                        label: 'Assigned Partner',
                        value: agentName.isNotEmpty
                            ? agentName
                            : (preferredAgent.isNotEmpty
                                  ? 'Requested: $preferredAgent'
                                  : 'Unassigned / Awaiting quotes'),
                      ),
                      _InfoTileRow(
                        icon: Icons.location_on_outlined,
                        label: 'Service Location',
                        value: address,
                      ),
                      if (scheduled != null)
                        _InfoTileRow(
                          icon: Icons.event_available_rounded,
                          label: 'Scheduled Window',
                          value: DateFormat(
                            'EEE, MMM d • h:mm a',
                          ).format(scheduled),
                        ),
                      if (created != null)
                        _InfoTileRow(
                          icon: Icons.schedule_rounded,
                          label: 'Created At',
                          value: DateFormat(
                            'MMM d, yyyy • h:mm a',
                          ).format(created),
                        ),

                      const SizedBox(height: 14),
                      // Dispute / Support Chat Audit Toggle
                      InkWell(
                        onTap: () => setState(() => _showChat = !_showChat),
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          decoration: BoxDecoration(
                            color: c.indigo.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: c.indigo.withValues(alpha: 0.28),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.forum_rounded,
                                size: 19,
                                color: c.indigo,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Inspect Customer–Partner Chat Thread',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: c.indigo,
                                    fontSize: 13.5,
                                  ),
                                ),
                              ),
                              Icon(
                                _showChat
                                    ? Icons.expand_less_rounded
                                    : Icons.expand_more_rounded,
                                color: c.indigo,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_showChat) ...[
                        const SizedBox(height: 10),
                        _ChatAuditPanel(
                          jobId: widget.jobId,
                          customerId: (data['customerId'] ?? '').toString(),
                          customerName: customerName,
                          agentId: (data['agentId'] ?? '').toString(),
                          agentName: agentName.isNotEmpty ? agentName : 'Partner',
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (!isTerminal)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border(top: BorderSide(color: c.border)),
                  ),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      if (canRelease)
                        OutlinedButton.icon(
                          onPressed: _isMutating ? null : _releaseToPending,
                          icon: const Icon(Icons.restart_alt_rounded, size: 18),
                          label: const Text('Release Partner'),
                        ),
                      if (status == 'accepted' || status == 'in_progress')
                        OutlinedButton.icon(
                          onPressed: _isMutating ? null : _markCompletedAdmin,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: c.emerald,
                            side: BorderSide(color: c.emerald),
                          ),
                          icon: const Icon(Icons.task_alt_rounded, size: 18),
                          label: const Text('Complete'),
                        ),
                      ElevatedButton.icon(
                        onPressed: _isMutating ? null : _forceCancel,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: c.red,
                          foregroundColor: Colors.white,
                        ),
                        icon: const Icon(Icons.cancel_rounded, size: 18),
                        label: const Text('Force Cancel'),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _DetailMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _DetailMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w800,
            color: c.textMuted,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _InfoTileRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  const _InfoTileRow({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: c.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: c.textSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: c.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

class _ChatAuditPanel extends StatelessWidget {
  final String jobId;
  final String customerId;
  final String customerName;
  final String agentId;
  final String agentName;

  const _ChatAuditPanel({
    required this.jobId,
    required this.customerId,
    required this.customerName,
    required this.agentId,
    required this.agentName,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return Container(
      constraints: const BoxConstraints(maxHeight: 240),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: c.bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('serviceRequests')
            .doc(jobId)
            .collection('messages')
            .orderBy('timestamp', descending: true)
            .limit(25)
            .snapshots(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(),
              ),
            );
          }
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'No messages exchanged on this booking yet.',
                  style: TextStyle(color: c.textSecondary, fontSize: 12.5),
                ),
              ),
            );
          }

          return ListView.separated(
            shrinkWrap: true,
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, idx) {
              final msg = docs[idx].data() as Map<String, dynamic>;
              final senderId = (msg['senderId'] ?? '').toString();
              final bool isPartner =
                  agentId.isNotEmpty && senderId == agentId;
              final bool isCustomer =
                  customerId.isNotEmpty && senderId == customerId;
              final String sender = isPartner
                  ? 'Partner · $agentName'
                  : (isCustomer
                        ? 'Customer · $customerName'
                        : (msg['senderName'] ?? 'Participant').toString());
              final Color badgeColor = isPartner ? c.emerald : c.accentBlue;
              final text = (msg['text'] ?? msg['message'] ?? '').toString();
              final ts = parseHqTimestamp(msg['timestamp']);
              final timeStr = ts != null ? DateFormat('h:mm a').format(ts) : '';

              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          sender,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: badgeColor,
                          ),
                        ),
                        if (timeStr.isNotEmpty)
                          Text(
                            timeStr,
                            style: TextStyle(fontSize: 10, color: c.textMuted),
                          ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      text,
                      style: TextStyle(fontSize: 12.5, color: c.textPrimary),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

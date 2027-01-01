import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:servicesphere/core/services/notification_service.dart';
import 'package:servicesphere/core/theme/app_theme.dart';
import 'package:servicesphere/core/utils/otp_helper.dart';
import 'package:servicesphere/features/booking/book_service_screen.dart';
import 'package:servicesphere/features/chat/chat_screen.dart';
import 'package:servicesphere/features/jobs/models/job_bill_helper.dart';
import 'package:servicesphere/features/jobs/screens/booking_checkout_screen.dart';
import 'package:servicesphere/features/jobs/screens/service_bill_screen.dart';
import 'package:servicesphere/features/jobs/widgets/job_status_timeline.dart';
import 'package:servicesphere/features/rating/rate_agent_screen.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared booking card rendered in both [HomeScreen] and [MyBookingsScreen].
/// Supports 5-step timeline, multi-quote comparison, one-tap copy double-OTP,
/// itemized checkout routing, after-work proof photos, and one-tap re-booking.
class BookingCard extends StatefulWidget {
  final Map<String, dynamic> data;
  final String jobId;
  final VoidCallback? onOpenCheckout;
  final bool showBookAgain;
  final bool isHighlighted;

  const BookingCard({
    super.key,
    required this.data,
    required this.jobId,
    this.onOpenCheckout,
    this.showBookAgain = false,
    this.isHighlighted = false,
  });

  @override
  State<BookingCard> createState() => _BookingCardState();
}

class _BookingCardState extends State<BookingCard> {
  bool _isEnsuringOtp = false;

  Future<void> _callAgent(BuildContext context, String? phone) async {
    if (phone == null || phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not launch dialer')),
      );
    }
  }

  Future<void> _copyOtp(BuildContext context, String label, String otp) async {
    await Clipboard.setData(ClipboardData(text: otp));
    await HapticFeedback.lightImpact();
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text('$label copied: $otp'),
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _acceptLegacyQuote(BuildContext context) async {
    await HapticFeedback.mediumImpact();
    try {
      final existingStartOtp = widget.data['startOtp']?.toString() ?? '';
      final existingEndOtp = widget.data['endOtp']?.toString() ?? '';
      final Map<String, dynamic> updates = {
        'status': 'accepted',
        'acceptedAt': FieldValue.serverTimestamp(),
      };
      if (existingStartOtp.isEmpty) {
        updates['startOtp'] = generateSixDigitOtp();
      }
      if (existingEndOtp.isEmpty) {
        updates['endOtp'] = generateSixDigitOtp();
      }

      await FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId)
          .update(updates);
      unawaited(
        NotificationService().dispatchEvent(
          event: 'quote_accepted',
          jobId: widget.jobId,
        ),
      );
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Quote Accepted! Start Code is ready.'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _rejectLegacyQuote(BuildContext context) async {
    try {
      await FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId)
          .update({
        'status': 'pending_quote',
        'price': 0.0,
        'agentId': FieldValue.delete(),
        'agentName': FieldValue.delete(),
        'agentRating': FieldValue.delete(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Quote Rejected.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _acceptMultiQuote(
    BuildContext context,
    String quoteDocId,
    Map<String, dynamic> quoteData,
  ) async {
    await HapticFeedback.mediumImpact();
    try {
      final jobRef = FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId);
      final quoteRef = jobRef.collection('quotes').doc(quoteDocId);

      final existingStartOtp = widget.data['startOtp']?.toString() ?? '';
      final existingEndOtp = widget.data['endOtp']?.toString() ?? '';

      final double acceptedPrice = (quoteData['price'] ?? 0).toDouble();
      final batch = FirebaseFirestore.instance.batch();
      batch.update(jobRef, {
        'status': 'accepted',
        'acceptedAt': FieldValue.serverTimestamp(),
        'price': acceptedPrice,
        'basePrice': acceptedPrice,
        'agentId': quoteData['agentId'] ?? quoteDocId,
        'agentName': quoteData['agentName'] ?? 'Agent',
        'agentPhone': quoteData['agentPhone'] ?? '',
        'agentRating': (quoteData['agentRating'] ?? 0.0).toDouble(),
        if (existingStartOtp.isEmpty) 'startOtp': generateSixDigitOtp(),
        if (existingEndOtp.isEmpty) 'endOtp': generateSixDigitOtp(),
      });
      batch.update(quoteRef, {'status': 'accepted'});
      await batch.commit();
      unawaited(
        NotificationService().dispatchEvent(
          event: 'quote_accepted',
          jobId: widget.jobId,
        ),
      );

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Accepted quote from ${quoteData['agentName'] ?? 'Partner'}!',
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error accepting quote: $e')),
        );
      }
    }
  }

  Future<void> _declineMultiQuote(
    BuildContext context,
    String quoteDocId,
  ) async {
    try {
      await FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId)
          .collection('quotes')
          .doc(quoteDocId)
          .update({'status': 'declined'});
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Quote declined.')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  /// Backfills missing OTPs on jobs created before client-side generation
  /// or when the `injectJobOTPs` Cloud Function did not run.
  Future<void> _ensureJobOtpsIfMissing() async {
    if (_isEnsuringOtp) return;
    _isEnsuringOtp = true;
    try {
      final docRef = FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId);
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snap = await transaction.get(docRef);
        if (!snap.exists) return;
        final data = snap.data() ?? {};
        final Map<String, dynamic> updates = {};
        final existingStart = data['startOtp']?.toString() ?? '';
        final existingEnd = data['endOtp']?.toString() ?? '';
        if (existingStart.isEmpty) {
          updates['startOtp'] = generateSixDigitOtp();
        }
        if (existingEnd.isEmpty) {
          updates['endOtp'] = generateSixDigitOtp();
        }
        if (updates.isNotEmpty) {
          transaction.update(docRef, updates);
        }
      });
    } catch (e) {
      debugPrint('Error ensuring job OTPs: $e');
    } finally {
      if (mounted) {
        setState(() => _isEnsuringOtp = false);
      } else {
        _isEnsuringOtp = false;
      }
    }
  }

  Future<void> _cancelJob(BuildContext context) async {
    final c = ServiceSphereColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.border),
        ),
        title: const Text('Cancel Request?'),
        content: const Text(
          'Are you sure you want to cancel this job request?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Request'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(
              'Yes, Cancel',
              style: TextStyle(color: c.red, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await FirebaseFirestore.instance
            .collection('serviceRequests')
            .doc(widget.jobId)
            .update({
          'status': 'cancelled',
          'cancelledAt': FieldValue.serverTimestamp(),
          'cancelledBy': 'customer',
        });
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Request Cancelled')),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
        }
      }
    }
  }

  void _openBookAgain(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookServiceScreen(
          categoryName: (widget.data['category'] ?? 'General').toString(),
          initialTitle: widget.data['title']?.toString(),
          initialDescription: widget.data['description']?.toString(),
          initialAddress: widget.data['address']?.toString(),
          initialPhone: widget.data['customerPhone']?.toString(),
        ),
      ),
    );
  }

  void _viewFullscreenImage(BuildContext context, String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        backgroundColor: Colors.transparent,
        child: InteractiveViewer(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: Image.network(url),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);

    final title = (widget.data['title'] ?? 'Service').toString();
    final category = (widget.data['category'] ?? '').toString();
    final status = (widget.data['status'] ?? 'pending').toString();
    final paymentStatus = (widget.data['paymentStatus'] ?? 'pending').toString();
    final price = (widget.data['price'] ?? 0).toDouble();
    final bill = JobBillBreakdown.fromJobMap(widget.data);
    final double displayPrice = bill.grandTotal > 0 ? bill.grandTotal : price;
    final int quoteCount = (widget.data['quoteCount'] as num?)?.toInt() ?? 0;
    final Timestamp? timestamp = widget.data['createdAt'];
    final Timestamp? scheduledTs = widget.data['scheduledTime'];

    final String? agentName = widget.data['agentName']?.toString();
    final String? agentPhone = widget.data['agentPhone']?.toString();
    final String? agentId = widget.data['agentId']?.toString();
    final double? agentRating = (widget.data['agentRating'] as num?)?.toDouble();
    final bool isRated = (widget.data['isRated'] as bool?) ?? false;
    final String? completionImageUrl =
        widget.data['completionImageUrl']?.toString();
    final String? preferredAgentName =
        widget.data['preferredAgentName']?.toString();

    final String? startOtp = widget.data['startOtp']?.toString();
    final String? endOtp = widget.data['endOtp']?.toString();
    final bool hasStartOtp = startOtp != null && startOtp.isNotEmpty;
    final bool hasEndOtp = endOtp != null && endOtp.isNotEmpty;

    if ((status == 'accepted' && !hasStartOtp) ||
        (status == 'in_progress' && paymentStatus == 'paid' && !hasEndOtp)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ensureJobOtpsIfMissing();
      });
    }

    final String dateStr = scheduledTs != null
        ? 'Visit: ${DateFormat('MMM d, h:mm a').format(scheduledTs.toDate())}'
        : (timestamp != null
            ? DateFormat('MMM d, h:mm a').format(timestamp.toDate())
            : 'Just now');
    final statusConfig = _getStatusConfig(c, status, paymentStatus, quoteCount);

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: widget.isHighlighted ? c.primary : c.border,
          width: widget.isHighlighted ? 2 : 1,
        ),
        boxShadow: c.isDark
            ? null
            : [
                BoxShadow(
                  color: const Color(0xFF0F172A).withValues(alpha: 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        children: [
          // ── MAIN ROW ───────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: statusConfig.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.home_repair_service_rounded,
                    color: statusConfig.color,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (category.isNotEmpty) ...[
                        Text(
                          category.toUpperCase(),
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: c.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                      ],
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15.5,
                          color: c.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        preferredAgentName != null &&
                                preferredAgentName.isNotEmpty &&
                                (status == 'pending' ||
                                    status == 'pending_quote')
                            ? '$dateStr • For $preferredAgentName'
                            : dateStr,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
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
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: statusConfig.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: statusConfig.color.withValues(alpha: 0.28),
                        ),
                      ),
                      child: Text(
                        statusConfig.label,
                        style: TextStyle(
                          color: statusConfig.color,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    if (status == 'pending_approval')
                      Text(
                        '₹${displayPrice.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: c.indigo,
                        ),
                      )
                    else if (displayPrice > 0) ...[
                      Text(
                        '₹${displayPrice.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: c.textPrimary,
                        ),
                      ),
                      if (bill.approvedExtraTotal > 0)
                        Text(
                          '+₹${bill.approvedExtraTotal.toStringAsFixed(0)} add-ons',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: c.emerald,
                          ),
                        ),
                    ] else
                      Text(
                        'Awaiting quote',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: c.textMuted,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // ── VISUAL 5-STAGE LIFECYCLE TIMELINE ──────────────────────────
          JobStatusTimeline(
            status: status,
            paymentStatus: paymentStatus,
            hasQuotes: quoteCount > 0 || status == 'pending_approval',
          ),

          // ── DYNAMIC STATES ─────────────────────────────────────────────
          if (status == 'pending' || status == 'pending_quote') ...[
            _buildMultiQuotesSection(context, c),
            _buildCancelSection(context, c),
          ],
          if (status == 'pending_approval')
            _buildLegacyQuoteSection(context, c, price),

          if (status == 'accepted')
            hasStartOtp
                ? _buildOtpSection(
                    context,
                    c,
                    label: 'Start Code',
                    otp: startOtp,
                    guardrail: 'Share ONLY after partner arrives at your door',
                    color: c.accentBlue,
                  )
                : _buildOtpLoadingSection(
                    c,
                    'Generating Start Code...',
                    c.accentBlue,
                  ),

          if (completionImageUrl != null && completionImageUrl.isNotEmpty)
            _buildCompletionPhotoSection(context, c, completionImageUrl),

          if (status == 'in_progress' &&
              paymentStatus != 'paid' &&
              (paymentStatus == 'pending_payment' || bill.hasPendingApprovals))
            _buildCheckoutEntrySection(
              context,
              c,
              bill: bill,
              paymentStatus: paymentStatus,
            ),

          if (status == 'in_progress' && paymentStatus == 'paid')
            hasEndOtp
                ? _buildOtpSection(
                    context,
                    c,
                    label: 'Completion Code',
                    otp: endOtp,
                    guardrail: 'Share ONLY after inspecting completed work',
                    color: c.emerald,
                  )
                : _buildOtpLoadingSection(
                    c,
                    'Generating Completion Code...',
                    c.emerald,
                  ),

          if (status != 'cancelled' &&
              (paymentStatus == 'paid' || status == 'completed') &&
              displayPrice > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () {
                    HapticFeedback.lightImpact();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ServiceBillScreen(
                          jobId: widget.jobId,
                          jobData: widget.data,
                        ),
                      ),
                    );
                  },
                  icon: Icon(
                    Icons.picture_as_pdf_rounded,
                    size: 18,
                    color: c.primary,
                  ),
                  label: Text(
                    'Download Bill (PDF) · ₹${displayPrice.toStringAsFixed(0)}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      color: c.primary,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    backgroundColor: c.primary.withValues(alpha: 0.06),
                    side: BorderSide(color: c.primary.withValues(alpha: 0.35)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                ),
              ),
            ),

          // ── AGENT INFO SECTION ─────────────────────────────────────────
          if ((status == 'accepted' ||
                  status == 'in_progress' ||
                  status == 'completed') &&
              agentName != null)
            _buildAgentSection(
              context,
              c,
              agentName: agentName,
              agentPhone: agentPhone,
              agentId: agentId,
              agentRating: agentRating,
              isRated: isRated,
              status: status,
            ),

          if (widget.showBookAgain &&
              (status == 'completed' || status == 'cancelled'))
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _openBookAgain(context),
                  icon: const Icon(Icons.replay_rounded, size: 17),
                  label: const Text(
                    'Book Again',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMultiQuotesSection(
    BuildContext context,
    ServiceSphereColors c,
  ) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId)
          .collection('quotes')
          .where('status', isEqualTo: 'pending')
          .snapshots(),
      builder: (context, snapshot) {
        final quoteDocs = List<QueryDocumentSnapshot>.from(
          snapshot.data?.docs ?? [],
        );
        if (quoteDocs.isEmpty) return const SizedBox.shrink();

        quoteDocs.sort((a, b) {
          final aPrice = ((a.data() as Map)['price'] ?? 0) as num;
          final bPrice = ((b.data() as Map)['price'] ?? 0) as num;
          return aPrice.compareTo(bPrice);
        });

        return Container(
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: c.indigo.withValues(alpha: c.isDark ? 0.14 : 0.06),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: c.indigo.withValues(alpha: 0.25),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.local_offer_rounded,
                    size: 16,
                    color: c.indigo,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Live Partner Quotes (${quoteDocs.length})',
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: c.indigo,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...quoteDocs.asMap().entries.map((entry) {
                final idx = entry.key;
                final qDoc = entry.value;
                final qData = qDoc.data() as Map<String, dynamic>;
                final qName = (qData['agentName'] ?? 'Partner').toString();
                final qPrice = (qData['price'] ?? 0).toDouble();
                final qRating = (qData['agentRating'] as num?)?.toDouble();
                final qNote = (qData['note'] ?? '').toString().trim();
                final bool isLowest = idx == 0 && quoteDocs.length > 1;
                final bool isTopRated = qRating != null && qRating >= 4.5;

                return Container(
                  margin: EdgeInsets.only(
                    bottom: idx == quoteDocs.length - 1 ? 0 : 10,
                  ),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: c.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isLowest
                          ? c.emerald.withValues(alpha: 0.45)
                          : c.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (isLowest || isTopRated) ...[
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (isLowest)
                              _QuoteTag(
                                label: 'LOWEST PRICE',
                                color: c.emerald,
                              ),
                            if (isTopRated)
                              _QuoteTag(
                                label: 'TOP RATED',
                                color: c.amber,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                      ],
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 15,
                            backgroundColor: c.indigo.withValues(alpha: 0.14),
                            child: Text(
                              qName.isNotEmpty ? qName[0].toUpperCase() : 'P',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: c.indigo,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  qName,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: c.textPrimary,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Row(
                                  children: [
                                    Icon(
                                      Icons.star_rounded,
                                      size: 13,
                                      color: c.amber,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      qRating != null && qRating > 0
                                          ? qRating.toStringAsFixed(1)
                                          : 'New partner',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: c.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '₹${qPrice.toStringAsFixed(0)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                              color: c.textPrimary,
                            ),
                          ),
                        ],
                      ),
                      if (qNote.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: c.surfaceElevated,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            qNote,
                            style: TextStyle(
                              fontSize: 12,
                              color: c.textSecondary,
                            ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  _declineMultiQuote(context, qDoc.id),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: c.red,
                                side: BorderSide(
                                  color: c.red.withValues(alpha: 0.45),
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                              child: const Text(
                                'Decline',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: () => _acceptMultiQuote(
                                context,
                                qDoc.id,
                                qData,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: c.emerald,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                              child: const Text(
                                'Accept & Book',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCompletionPhotoSection(
    BuildContext context,
    ServiceSphereColors c,
    String imageUrl,
  ) {
    return GestureDetector(
      onTap: () => _viewFullscreenImage(context, imageUrl),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: c.surfaceElevated,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: c.teal.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Image.network(
                imageUrl,
                width: 52,
                height: 52,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Work Completion Proof',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                      color: c.teal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tap to inspect photo uploaded by partner',
                    style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                  ),
                ],
              ),
            ),
            Icon(Icons.open_in_full_rounded, size: 16, color: c.teal),
          ],
        ),
      ),
    );
  }

  Widget _buildCancelSection(BuildContext context, ServiceSphereColors c) {
    return Column(
      children: [
        Divider(height: 1, color: c.border),
        TextButton.icon(
          onPressed: () => _cancelJob(context),
          icon: Icon(Icons.close_rounded, size: 16, color: c.red),
          label: Text(
            'Cancel Request',
            style: TextStyle(
              color: c.red,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            minimumSize: const Size(double.infinity, 0),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(20),
                bottomRight: Radius.circular(20),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLegacyQuoteSection(
    BuildContext context,
    ServiceSphereColors c,
    double price,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.indigo.withValues(alpha: c.isDark ? 0.14 : 0.06),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.indigo.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.local_offer_rounded, size: 16, color: c.indigo),
              const SizedBox(width: 6),
              Text(
                'Partner quoted: ₹${price.toStringAsFixed(0)}',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 15,
                  color: c.indigo,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _rejectLegacyQuote(context),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: c.red,
                    side: BorderSide(color: c.red.withValues(alpha: 0.45)),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  child: const Text('Decline'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _acceptLegacyQuote(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: c.emerald,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(11),
                    ),
                  ),
                  child: const Text('Accept'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOtpLoadingSection(
    ServiceSphereColors c,
    String message,
    Color accent,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 18),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: c.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.35), width: 1.4),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: accent,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            message,
            style: TextStyle(
              color: accent,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpSection(
    BuildContext context,
    ServiceSphereColors c, {
    required String label,
    required String otp,
    required String guardrail,
    required Color color,
  }) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: c.isDark ? 0.14 : 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withValues(alpha: 0.38), width: 1.5),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(Icons.verified_user_outlined, size: 15, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: TextStyle(
                    color: color,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
                ),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _copyOtp(context, label, otp),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.copy_rounded, size: 14, color: color),
                      const SizedBox(width: 4),
                      Text(
                        'Copy',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: color,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: c.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: color.withValues(alpha: 0.3)),
            ),
            child: Center(
              child: Text(
                otp,
                style: TextStyle(
                  color: c.textPrimary,
                  fontWeight: FontWeight.w900,
                  fontSize: 24,
                  letterSpacing: 6,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            guardrail,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  void _openCheckoutScreen(BuildContext context) {
    if (widget.onOpenCheckout != null) {
      widget.onOpenCheckout!();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookingCheckoutScreen(
          jobId: widget.jobId,
          initialData: widget.data,
        ),
      ),
    );
  }

  Widget _buildCheckoutEntrySection(
    BuildContext context,
    ServiceSphereColors c, {
    required JobBillBreakdown bill,
    required String paymentStatus,
  }) {
    final bool hasPending = bill.hasPendingApprovals;
    final bool paymentRequested = paymentStatus == 'pending_payment';
    final Color accent = hasPending ? c.amber : c.teal;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: c.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                hasPending
                    ? Icons.add_task_rounded
                    : Icons.receipt_long_rounded,
                size: 18,
                color: accent,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  hasPending
                      ? 'Extra Work Added (+₹${bill.pendingExtraTotal.toStringAsFixed(0)} awaiting approval)'
                      : (bill.hasAddOns
                          ? 'Base ₹${bill.basePrice.toStringAsFixed(0)} + Add-ons ₹${bill.approvedExtraTotal.toStringAsFixed(0)}'
                          : 'Work proof ready · Review itemized bill'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: () {
                HapticFeedback.mediumImpact();
                _openCheckoutScreen(context);
              },
              icon: Icon(
                paymentRequested
                    ? Icons.security_rounded
                    : Icons.fact_check_rounded,
                size: 18,
              ),
              label: Text(
                hasPending && !paymentRequested
                    ? 'Review Extra Work (+₹${bill.pendingExtraTotal.toStringAsFixed(0)})'
                    : 'Review Bill & Checkout · ₹${bill.grandTotal.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14.5,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(vertical: 13),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAgentSection(
    BuildContext context,
    ServiceSphereColors c, {
    required String agentName,
    required String? agentPhone,
    required String? agentId,
    required double? agentRating,
    required bool isRated,
    required String status,
  }) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor: c.primary.withValues(alpha: 0.14),
            child: Text(
              agentName.isNotEmpty ? agentName[0].toUpperCase() : 'A',
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
                color: c.primary,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  agentName,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13.5,
                    color: c.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  children: [
                    Icon(Icons.star_rounded, size: 13, color: c.amber),
                    const SizedBox(width: 3),
                    Text(
                      agentRating != null && agentRating > 0
                          ? agentRating.toStringAsFixed(1)
                          : 'New',
                      style: TextStyle(fontSize: 11.5, color: c.textSecondary),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (status == 'accepted' || status == 'in_progress') ...[
            _AgentActionButton(
              icon: Icons.phone_rounded,
              color: c.emerald,
              tooltip: 'Call partner',
              onTap: () => _callAgent(context, agentPhone),
            ),
            const SizedBox(width: 8),
            _AgentActionButton(
              icon: Icons.chat_bubble_rounded,
              color: c.accentBlue,
              tooltip: 'Open chat',
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChatScreen(
                    jobId: widget.jobId,
                    otherUserName: agentName,
                  ),
                ),
              ),
            ),
          ],
          if (status == 'completed' && !isRated)
            TextButton.icon(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => RateAgentScreen(
                    jobId: widget.jobId,
                    agentId: agentId ?? '',
                    agentName: agentName,
                  ),
                ),
              ),
              icon: Icon(Icons.star_outline_rounded, size: 16, color: c.amber),
              label: const Text('Rate'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                visualDensity: VisualDensity.compact,
              ),
            ),
          if (status == 'completed' && isRated)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: c.amber.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                'Rated ★',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: c.amber,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _QuoteTag extends StatelessWidget {
  final String label;
  final Color color;

  const _QuoteTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.5,
          color: color,
        ),
      ),
    );
  }
}

class _AgentActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String tooltip;
  final VoidCallback onTap;

  const _AgentActionButton({
    required this.icon,
    required this.color,
    required this.tooltip,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(11),
        child: InkWell(
          borderRadius: BorderRadius.circular(11),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(icon, color: color, size: 18),
          ),
        ),
      ),
    );
  }
}

class _StatusConfig {
  final Color color;
  final String label;
  const _StatusConfig({required this.color, required this.label});
}

_StatusConfig _getStatusConfig(
  ServiceSphereColors c,
  String status,
  String paymentStatus,
  int quoteCount,
) {
  switch (status) {
    case 'accepted':
      return _StatusConfig(color: c.accentBlue, label: 'AGENT ARRIVING');
    case 'in_progress':
      if (paymentStatus == 'pending_payment') {
        return _StatusConfig(color: c.teal, label: 'PAYMENT REQUIRED');
      } else if (paymentStatus == 'paid') {
        return _StatusConfig(color: c.emerald, label: 'PAYMENT VERIFIED');
      }
      return _StatusConfig(color: c.amber, label: 'WORK IN PROGRESS');
    case 'completed':
      return _StatusConfig(color: c.emerald, label: 'COMPLETED');
    case 'pending_approval':
      return _StatusConfig(color: c.indigo, label: 'QUOTE RECEIVED');
    case 'cancelled':
      return _StatusConfig(color: c.red, label: 'CANCELLED');
    default:
      if (quoteCount > 0) {
        return _StatusConfig(
          color: c.indigo,
          label: '$quoteCount ${quoteCount == 1 ? 'QUOTE' : 'QUOTES'} IN',
        );
      }
      return _StatusConfig(color: c.textSecondary, label: 'PENDING');
  }
}

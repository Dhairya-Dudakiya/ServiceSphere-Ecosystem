import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:servicesphere/core/utils/otp_helper.dart';
import 'package:servicesphere/features/booking/book_service_screen.dart';
import 'package:servicesphere/features/chat/chat_screen.dart';
import 'package:servicesphere/features/rating/rate_agent_screen.dart';
import 'package:url_launcher/url_launcher.dart';

/// Shared booking card rendered in both [HomeScreen] and [MyBookingsScreen].
/// Supports multi-quote bidding, double-OTP display, Razorpay/Cash checkout,
/// after-work proof photos, and one-tap re-booking.
class BookingCard extends StatefulWidget {
  final Map<String, dynamic> data;
  final String jobId;
  final bool isProcessingPayment;
  final ValueChanged<double> onPayOnline;
  final bool showBookAgain;
  final bool isHighlighted;

  const BookingCard({
    super.key,
    required this.data,
    required this.jobId,
    required this.isProcessingPayment,
    required this.onPayOnline,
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

  Future<void> _acceptLegacyQuote(BuildContext context) async {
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
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Quote Accepted! ✅'),
            backgroundColor: Colors.green,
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
    try {
      final jobRef = FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId);
      final quoteRef = jobRef.collection('quotes').doc(quoteDocId);

      final existingStartOtp = widget.data['startOtp']?.toString() ?? '';
      final existingEndOtp = widget.data['endOtp']?.toString() ?? '';

      final batch = FirebaseFirestore.instance.batch();
      batch.update(jobRef, {
        'status': 'accepted',
        'acceptedAt': FieldValue.serverTimestamp(),
        'price': (quoteData['price'] ?? 0).toDouble(),
        'agentId': quoteData['agentId'] ?? quoteDocId,
        'agentName': quoteData['agentName'] ?? 'Agent',
        'agentPhone': quoteData['agentPhone'] ?? '',
        'agentRating': (quoteData['agentRating'] ?? 0.0).toDouble(),
        if (existingStartOtp.isEmpty) 'startOtp': generateSixDigitOtp(),
        if (existingEndOtp.isEmpty) 'endOtp': generateSixDigitOtp(),
      });
      batch.update(quoteRef, {'status': 'accepted'});
      await batch.commit();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Accepted quote from ${quoteData['agentName'] ?? 'Agent'}! ✅',
            ),
            backgroundColor: Colors.green,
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
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Cancel Request?'),
        content:
            const Text('Are you sure you want to cancel this job request?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Yes, Cancel',
              style: TextStyle(color: Colors.red),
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
            borderRadius: BorderRadius.circular(16),
            child: Image.network(url),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final title = (widget.data['title'] ?? 'Service').toString();
    final status = (widget.data['status'] ?? 'pending').toString();
    final paymentStatus = (widget.data['paymentStatus'] ?? 'pending').toString();
    final price = (widget.data['price'] ?? 0).toDouble();
    final Timestamp? timestamp = widget.data['createdAt'];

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

    final String dateStr = timestamp != null
        ? DateFormat('MMM d, h:mm a').format(timestamp.toDate())
        : 'Just now';
    final statusConfig = _getStatusConfig(status, paymentStatus);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: widget.isHighlighted
            ? Border.all(color: theme.colorScheme.primary, width: 2)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        children: [
          // ── MAIN ROW ───────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.work_outline_rounded,
                    color: theme.colorScheme.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        preferredAgentName != null &&
                                preferredAgentName.isNotEmpty &&
                                (status == 'pending' ||
                                    status == 'pending_quote')
                            ? '$dateStr • For $preferredAgentName'
                            : dateStr,
                        style: TextStyle(color: Colors.grey[500], fontSize: 12),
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
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusConfig.color.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        statusConfig.label,
                        style: TextStyle(
                          color: statusConfig.color,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (status == 'pending_approval')
                      Text(
                        '₹ ${price.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.purple,
                        ),
                      )
                    else if (price > 0)
                      Text(
                        '₹ ${price.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      )
                    else
                      Text(
                        'Awaiting quote',
                        style: TextStyle(fontSize: 11, color: Colors.grey[400]),
                      ),
                  ],
                ),
              ],
            ),
          ),

          // ── DYNAMIC STATES ─────────────────────────────────────────────
          if (status == 'pending' || status == 'pending_quote') ...[
            _buildMultiQuotesSection(context, isDark),
            _buildCancelSection(context),
          ],
          if (status == 'pending_approval')
            _buildLegacyQuoteSection(context, price),

          if (status == 'accepted')
            hasStartOtp
                ? _buildOtpSection('Start Code', startOtp, Colors.blue)
                : _buildOtpLoadingSection(
                    'Generating Start Code...',
                    Colors.blue,
                  ),

          if (completionImageUrl != null && completionImageUrl.isNotEmpty)
            _buildCompletionPhotoSection(context, completionImageUrl, isDark),

          if (status == 'in_progress' && paymentStatus == 'pending_payment')
            _buildPaymentSection(price),

          if (status == 'in_progress' && paymentStatus == 'paid')
            hasEndOtp
                ? _buildOtpSection('Completion Code', endOtp, Colors.green)
                : _buildOtpLoadingSection(
                    'Generating Completion Code...',
                    Colors.green,
                  ),

          // ── AGENT INFO SECTION ─────────────────────────────────────────
          if ((status == 'accepted' ||
                  status == 'in_progress' ||
                  status == 'completed') &&
              agentName != null)
            _buildAgentSection(
              context,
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
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
              child: SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _openBookAgain(context),
                  icon: const Icon(Icons.replay_rounded, size: 17),
                  label: const Text(
                    'Book Again',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  style: OutlinedButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMultiQuotesSection(BuildContext context, bool isDark) {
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
            color: Colors.purple.withValues(alpha: isDark ? 0.14 : 0.05),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: Colors.purple.withValues(alpha: 0.2),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Icon(
                    Icons.local_offer_rounded,
                    size: 16,
                    color: Colors.purple,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Agent Quotes (${quoteDocs.length})',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Colors.purple,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ...quoteDocs.map((qDoc) {
                final qData = qDoc.data() as Map<String, dynamic>;
                final qName = (qData['agentName'] ?? 'Agent').toString();
                final qPrice = (qData['price'] ?? 0).toDouble();
                final qRating = (qData['agentRating'] as num?)?.toDouble();
                final qNote = (qData['note'] ?? '').toString().trim();

                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E1E1E) : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  qName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Row(
                                  children: [
                                    const Icon(
                                      Icons.star_rounded,
                                      size: 13,
                                      color: Colors.amber,
                                    ),
                                    const SizedBox(width: 2),
                                    Text(
                                      qRating != null && qRating > 0
                                          ? qRating.toStringAsFixed(1)
                                          : 'New',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey[500],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          Text(
                            '₹${qPrice.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: Colors.purple,
                            ),
                          ),
                        ],
                      ),
                      if (qNote.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          qNote,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () =>
                                  _declineMultiQuote(context, qDoc.id),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.red,
                                side: const BorderSide(color: Colors.red),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text('Decline'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => _acceptMultiQuote(
                                context,
                                qDoc.id,
                                qData,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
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
              }),
            ],
          ),
        );
      },
    );
  }

  Widget _buildCompletionPhotoSection(
    BuildContext context,
    String imageUrl,
    bool isDark,
  ) {
    return GestureDetector(
      onTap: () => _viewFullscreenImage(context, imageUrl),
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 14),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isDark
              ? Colors.white.withValues(alpha: 0.05)
              : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: Colors.teal.withValues(alpha: 0.25),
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
                  const Text(
                    'Work Completion Proof',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                      color: Colors.teal,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Tap to inspect photo uploaded by agent',
                    style: TextStyle(fontSize: 11, color: Colors.grey[500]),
                  ),
                ],
              ),
            ),
            const Icon(Icons.open_in_full_rounded, size: 16, color: Colors.teal),
          ],
        ),
      ),
    );
  }

  Widget _buildCancelSection(BuildContext context) {
    return Column(
      children: [
        Divider(height: 1, color: Colors.grey.withValues(alpha: 0.15)),
        TextButton.icon(
          onPressed: () => _cancelJob(context),
          icon: const Icon(Icons.close_rounded, size: 16, color: Colors.red),
          label: const Text(
            'Cancel Request',
            style: TextStyle(
              color: Colors.red,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
            minimumSize: const Size(double.infinity, 0),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(18),
                bottomRight: Radius.circular(18),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildLegacyQuoteSection(BuildContext context, double price) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.purple.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.purple.withValues(alpha: 0.15)),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.local_offer_rounded,
                size: 16,
                color: Colors.purple,
              ),
              const SizedBox(width: 6),
              Text(
                'Agent quoted: ₹${price.toStringAsFixed(0)}',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Colors.purple,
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
                    foregroundColor: Colors.red,
                    side: const BorderSide(color: Colors.red),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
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
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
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

  Widget _buildOtpLoadingSection(String message, MaterialColor color) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 20),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.shade200, width: 1.5),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: color.shade700,
            ),
          ),
          const SizedBox(width: 10),
          Text(
            message,
            style: TextStyle(
              color: color.shade800,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOtpSection(String label, String otp, MaterialColor color) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 20),
      decoration: BoxDecoration(
        color: color.shade50,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.shade200, width: 2),
      ),
      child: Column(
        children: [
          Text(
            'Show this to your agent',
            style: TextStyle(
              color: color.shade700,
              fontSize: 12,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$label: ',
                  style: TextStyle(
                    color: color.shade900,
                    fontWeight: FontWeight.w600,
                    fontSize: 16,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: color.shade300),
                  ),
                  child: Text(
                    otp,
                    style: TextStyle(
                      color: color.shade800,
                      fontWeight: FontWeight.w900,
                      fontSize: 22,
                      letterSpacing: 4,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaymentSection(double price) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      width: double.infinity,
      child: Column(
        children: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: widget.isProcessingPayment
                  ? null
                  : () => widget.onPayOnline(price),
              icon: widget.isProcessingPayment
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Icon(Icons.security_rounded, size: 18),
              label: Text(
                'Pay ₹${price.toStringAsFixed(0)} Online',
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.teal,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () async {
                await FirebaseFirestore.instance
                    .collection('serviceRequests')
                    .doc(widget.jobId)
                    .update({
                  'paymentStatus': 'paid',
                  'paymentMethod': 'cash',
                });
              },
              icon: const Icon(Icons.payments_rounded, size: 18),
              label: const Text(
                'Pay with Cash',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: Colors.teal.shade700,
                side: BorderSide(color: Colors.teal.shade700, width: 1.5),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAgentSection(
    BuildContext context, {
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
        border: Border(
          top: BorderSide(color: Colors.grey.withValues(alpha: 0.12)),
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: Colors.grey[200],
            child: Text(
              agentName.isNotEmpty ? agentName[0].toUpperCase() : 'A',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Colors.black54,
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
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      size: 12,
                      color: Colors.amber,
                    ),
                    const SizedBox(width: 2),
                    Text(
                      agentRating != null
                          ? agentRating.toStringAsFixed(1)
                          : 'New',
                      style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (status == 'accepted' || status == 'in_progress') ...[
            _AgentActionButton(
              icon: Icons.phone_rounded,
              color: Colors.green,
              onTap: () => _callAgent(context, agentPhone),
            ),
            const SizedBox(width: 8),
            _AgentActionButton(
              icon: Icons.chat_bubble_rounded,
              color: Colors.blue,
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
              icon: const Icon(
                Icons.star_outline_rounded,
                size: 16,
                color: Colors.amber,
              ),
              label: const Text('Rate'),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                visualDensity: VisualDensity.compact,
              ),
            ),
          if (status == 'completed' && isRated)
            Text(
              'Rated ⭐',
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[400],
                fontStyle: FontStyle.italic,
              ),
            ),
        ],
      ),
    );
  }
}

class _AgentActionButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const _AgentActionButton({
    required this.icon,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }
}

class _StatusConfig {
  final Color color;
  final String label;
  const _StatusConfig({required this.color, required this.label});
}

_StatusConfig _getStatusConfig(String status, String paymentStatus) {
  switch (status) {
    case 'accepted':
      return const _StatusConfig(color: Colors.blue, label: 'AGENT ARRIVING');
    case 'in_progress':
      if (paymentStatus == 'pending_payment') {
        return const _StatusConfig(
          color: Colors.teal,
          label: 'PAYMENT REQUIRED',
        );
      } else if (paymentStatus == 'paid') {
        return const _StatusConfig(
          color: Colors.green,
          label: 'PAYMENT VERIFIED',
        );
      }
      return const _StatusConfig(
        color: Colors.orange,
        label: 'WORK IN PROGRESS',
      );
    case 'completed':
      return const _StatusConfig(color: Colors.green, label: 'COMPLETED');
    case 'pending_approval':
      return const _StatusConfig(color: Colors.purple, label: 'QUOTE RECEIVED');
    case 'cancelled':
      return const _StatusConfig(color: Colors.red, label: 'CANCELLED');
    default:
      return const _StatusConfig(color: Colors.grey, label: 'PENDING');
  }
}

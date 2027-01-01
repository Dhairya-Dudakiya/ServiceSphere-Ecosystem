import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:pinput/pinput.dart';
import 'package:servicesphereagent/core/services/agent_notification_service.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';
import 'package:servicesphereagent/features/chat/screens/chat_screen.dart';
import 'package:servicesphereagent/features/jobs/models/job_bill_helper.dart';
import 'package:servicesphereagent/features/jobs/widgets/partner_job_timeline.dart';

class JobDetailsScreen extends StatefulWidget {
  final String jobId;
  final Map<String, dynamic> jobData;

  const JobDetailsScreen({
    super.key,
    required this.jobId,
    required this.jobData,
  });

  @override
  State<JobDetailsScreen> createState() => _JobDetailsScreenState();
}

class _JobDetailsScreenState extends State<JobDetailsScreen> {
  bool _isLoading = false;
  bool _isUploadingProof = false;
  final String _currentUid = FirebaseAuth.instance.currentUser!.uid;

  Future<void> _launchMap(GeoPoint? location, String address) async {
    Uri googleMapsUrl;
    if (location != null) {
      googleMapsUrl = Uri.parse(
        'google.navigation:q=${location.latitude},${location.longitude}',
      );
    } else {
      googleMapsUrl = Uri.parse(
        'google.navigation:q=${Uri.encodeComponent(address)}',
      );
    }
    try {
      if (await canLaunchUrl(googleMapsUrl)) {
        await launchUrl(googleMapsUrl);
      } else {
        final webUrl = Uri.parse(
          'https://www.google.com/maps/search/?api=1&query='
          '${location?.latitude},${location?.longitude}',
        );
        await launchUrl(webUrl);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open maps.')),
        );
      }
    }
  }

  Future<void> _makePhoneCall(String? phoneNumber) async {
    if (phoneNumber == null || phoneNumber.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No phone number provided.')),
        );
      }
      return;
    }
    final uri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not launch dialer.')),
        );
      }
    }
  }

  Future<void> _showQuoteDialog({
    double? existingPrice,
    String? existingNote,
  }) async {
    final result = await showDialog<({double price, String note})>(
      context: context,
      builder: (_) => _QuoteDialog(
        existingPrice: existingPrice,
        existingNote: existingNote,
      ),
    );
    if (result != null) {
      await _submitMultiQuote(result.price, note: result.note);
    }
  }

  Future<void> _submitMultiQuote(
    double quotePrice, {
    String note = '',
  }) async {
    await HapticFeedback.mediumImpact();
    setState(() => _isLoading = true);
    try {
      final agentRef = FirebaseFirestore.instance
          .collection('agents')
          .doc(_currentUid);
      final agentDoc = await agentRef.get();
      final double walletBalance =
          (agentDoc.data()?['walletBalance'] ?? 0).toDouble();

      if (walletBalance < 500.0) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Low Balance! You need at least ₹500 in your wallet to quote jobs.',
              ),
              backgroundColor: Colors.red,
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 4),
            ),
          );
        }
        return;
      }

      final jobRef = FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId);
      final quoteRef = jobRef.collection('quotes').doc(_currentUid);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final jobSnap = await transaction.get(jobRef);
        if (!jobSnap.exists) throw Exception('Job does not exist!');

        final currentStatus = (jobSnap.get('status') ?? '').toString();
        if (currentStatus != 'pending' && currentStatus != 'pending_quote') {
          throw Exception('Job is no longer accepting quotes.');
        }

        final existingQuote = await transaction.get(quoteRef);
        final agentSnap = await transaction.get(agentRef);
        final agentData = agentSnap.data() ?? {};

        transaction.set(quoteRef, {
          'agentId': _currentUid,
          'agentName': agentData['name'] ?? 'Agent',
          'agentPhone': agentData['phone'] ?? '',
          'agentRating': (agentData['rating'] ?? 0.0).toDouble(),
          'price': quotePrice,
          'note': note,
          'status': 'pending',
          'updatedAt': FieldValue.serverTimestamp(),
          if (!existingQuote.exists) 'createdAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        if (!existingQuote.exists) {
          transaction.update(jobRef, {
            'quoteCount': FieldValue.increment(1),
          });
        }
      });

      unawaited(
        AgentNotificationService().dispatchEvent(
          event: 'new_quote',
          jobId: widget.jobId,
          amount: quotePrice,
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Quote sent! Waiting for customer selection.'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _pickAndUploadCompletionProof() async {
    final c = AgentColors.of(context);
    final picker = ImagePicker();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: Icon(Icons.camera_alt_rounded, color: c.teal),
              title: Text(
                'Take Work Proof Photo',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
            ListTile(
              leading: Icon(Icons.photo_library_rounded, color: c.teal),
              title: Text(
                'Choose from Gallery',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: c.textPrimary,
                ),
              ),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );

    if (source == null) return;
    final XFile? picked = await picker.pickImage(
      source: source,
      maxWidth: 1200,
      imageQuality: 80,
    );
    if (picked == null) return;

    setState(() => _isUploadingProof = true);
    try {
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('job_completion_images')
          .child('${widget.jobId}_${DateTime.now().millisecondsSinceEpoch}.jpg');

      await storageRef.putFile(File(picked.path));
      final url = await storageRef.getDownloadURL();

      await FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId)
          .update({
            'completionImageUrl': url,
            'completionPhotoUploadedAt': FieldValue.serverTimestamp(),
          });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Work proof photo uploaded!'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Upload failed: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploadingProof = false);
    }
  }

  Future<void> _requestPayment() async {
    await HapticFeedback.mediumImpact();
    setState(() => _isLoading = true);
    try {
      final jobRef = FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId);
      final snap = await jobRef.get();
      final bill = JobBillBreakdown.fromJobMap(
        snap.data() ?? <String, dynamic>{},
      );

      if (bill.hasPendingApprovals && mounted) {
        setState(() => _isLoading = false);
        final c = AgentColors.of(context);
        final proceed = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            backgroundColor: c.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20),
            ),
            title: Text(
              'Pending Extra Work Approval',
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w800,
              ),
            ),
            content: Text(
              'Customer has not approved ₹${bill.pendingExtraTotal.toStringAsFixed(0)} in extra work yet. If you request payment now, the customer can approve or decline it during checkout (currently ₹${bill.grandTotal.toStringAsFixed(0)} approved).',
              style: TextStyle(color: c.textSecondary, height: 1.4),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Wait'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.primary,
                  foregroundColor: Colors.white,
                ),
                child: const Text('Request Anyway'),
              ),
            ],
          ),
        );
        if (proceed != true) return;
        setState(() => _isLoading = true);
      }

      await jobRef.update({'paymentStatus': 'pending_payment'});
      unawaited(
        AgentNotificationService().dispatchEvent(
          event: 'payment_requested',
          jobId: widget.jobId,
        ),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _showAddExtraWorkSheet(JobBillBreakdown bill) async {
    final item = await showModalBottomSheet<ExtraWorkItem>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AddExtraWorkSheet(),
    );

    if (item == null || !mounted) return;
    await _addExtraWorkItem(item);
  }

  Future<void> _addExtraWorkItem(ExtraWorkItem item) async {
    setState(() => _isLoading = true);
    try {
      final jobRef = FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snap = await transaction.get(jobRef);
        if (!snap.exists) throw Exception('Job not found.');
        final data = snap.data() ?? <String, dynamic>{};
        final breakdown = JobBillBreakdown.fromJobMap(data);
        final updatedList = [...breakdown.items, item]
            .map((e) => e.toMap())
            .toList();

        transaction.update(jobRef, {
          if ((data['basePrice'] ?? 0) == 0) 'basePrice': breakdown.basePrice,
          'extraWorkItems': updatedList,
          'hasPendingExtraWork': true,
        });
      });

      unawaited(
        AgentNotificationService().dispatchEvent(
          event: 'extra_work_added',
          jobId: widget.jobId,
          extraTitle: item.title,
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Sent "${item.title}" (+₹${item.amount.toStringAsFixed(0)}) to customer for approval.',
            ),
            backgroundColor: AgentColors.of(context).primary,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Could not add extra work: $e'),
            backgroundColor: AgentColors.of(context).red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _removeExtraWorkItem(String itemId) async {
    setState(() => _isLoading = true);
    try {
      final jobRef = FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snap = await transaction.get(jobRef);
        if (!snap.exists) return;
        final data = snap.data() ?? <String, dynamic>{};
        final breakdown = JobBillBreakdown.fromJobMap(data);
        final updatedItems =
            breakdown.items.where((i) => i.id != itemId).toList();
        final newApproved = updatedItems
            .where((i) => i.isApproved)
            .fold<double>(0.0, (acc, i) => acc + i.amount);
        final hasPending = updatedItems.any((i) => i.isPending);

        transaction.update(jobRef, {
          'extraWorkItems': updatedItems.map((e) => e.toMap()).toList(),
          'price': breakdown.basePrice + newApproved,
          'hasPendingExtraWork': hasPending,
        });
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not remove item: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<String?> _verifyAgentOTP(
    String otp,
    String type,
    BuildContext sheetContext,
  ) async {
    final rootNavigator = Navigator.of(sheetContext, rootNavigator: true);
    showDialog(
      context: sheetContext,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) =>
          const Center(child: CircularProgressIndicator(color: Colors.green)),
    );

    void closeLoadingSpinner() {
      if (mounted && rootNavigator.canPop()) {
        rootNavigator.pop();
      }
    }

    try {
      final HttpsCallable callable = FirebaseFunctions.instance.httpsCallable(
        'verifyJobOTP',
      );
      final response = await callable.call(<String, dynamic>{
        'jobId': widget.jobId,
        'otp': otp,
        'type': type,
      });

      closeLoadingSpinner();
      if (!mounted) return null;

      if (response.data['success'] == true) {
        unawaited(
          AgentNotificationService().dispatchEvent(
            event: type == 'start' ? 'job_started' : 'job_completed',
            jobId: widget.jobId,
          ),
        );
        await HapticFeedback.mediumImpact();
        if (sheetContext.mounted) Navigator.pop(sheetContext);
        if (!mounted) return null;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              response.data['message']?.toString() ?? 'Verified successfully.',
            ),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        return null;
      }
      return response.data['message']?.toString() ?? 'Verification failed.';
    } on FirebaseFunctionsException catch (e) {
      debugPrint(
        'verifyJobOTP failed [${e.code}]: ${e.message} details=${e.details}',
      );

      if (const {
        'internal',
        'not-found',
        'unavailable',
        'unimplemented',
      }.contains(e.code)) {
        final fallbackError = await _verifyOtpViaFirestore(otp, type);
        closeLoadingSpinner();
        if (!mounted) return null;

        if (fallbackError == null) {
          unawaited(
            AgentNotificationService().dispatchEvent(
              event: type == 'start' ? 'job_started' : 'job_completed',
              jobId: widget.jobId,
            ),
          );
          await HapticFeedback.mediumImpact();
          if (sheetContext.mounted) Navigator.pop(sheetContext);
          if (!mounted) return null;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                type == 'start'
                    ? 'Job started successfully.'
                    : 'Job completed successfully.',
              ),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
            ),
          );
          return null;
        }
        return fallbackError;
      }

      closeLoadingSpinner();
      return e.message ?? 'Verification failed.';
    } catch (e) {
      debugPrint('verifyJobOTP unexpected error: $e');
      closeLoadingSpinner();
      return 'Verification failed: $e';
    }
  }

  Future<String?> _verifyOtpViaFirestore(String otp, String type) async {
    try {
      final jobRef = FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId);
      final jobDoc = await jobRef.get();
      if (!jobDoc.exists) {
        return 'Job not found.';
      }

      final jobData = jobDoc.data() ?? {};
      if (jobData['agentId'] != _currentUid) {
        return 'You are not assigned to this job.';
      }

      final trimmedOtp = otp.trim();
      if (type == 'start') {
        final expectedOtp = jobData['startOtp']?.toString().trim() ?? '';
        if (expectedOtp.isEmpty) {
          return 'Start OTP is not available for this job yet.';
        }
        if (expectedOtp != trimmedOtp) {
          return 'Incorrect Start OTP.';
        }
        if (jobData['status'] != 'accepted') {
          return 'Job is not in the correct state to start.';
        }
        await jobRef.update({
          'status': 'in_progress',
          'startedAt': FieldValue.serverTimestamp(),
        });
        return null;
      } else if (type == 'end') {
        final agentRef = FirebaseFirestore.instance
            .collection('agents')
            .doc(_currentUid);
        final txRef = FirebaseFirestore.instance
            .collection('walletTransactions')
            .doc();

        String? validationError;
        await FirebaseFirestore.instance.runTransaction((transaction) async {
          final freshSnap = await transaction.get(jobRef);
          if (!freshSnap.exists) {
            validationError = 'Job not found.';
            return;
          }
          final freshData = freshSnap.data() ?? {};
          if (freshData['agentId'] != _currentUid) {
            validationError = 'You are not assigned to this job.';
            return;
          }
          final expectedOtp = freshData['endOtp']?.toString().trim() ?? '';
          if (expectedOtp.isEmpty) {
            validationError = 'Completion OTP is not available for this job yet.';
            return;
          }
          if (expectedOtp != trimmedOtp) {
            validationError = 'Incorrect Completion OTP.';
            return;
          }
          if (freshData['paymentStatus'] != 'paid') {
            validationError = 'Payment has not been verified yet.';
            return;
          }

          final jobUpdates = <String, dynamic>{
            'status': 'completed',
            'completedAt': FieldValue.serverTimestamp(),
            'settledAt': FieldValue.serverTimestamp(),
          };

          final double jobTotal = (freshData['price'] ?? 0).toDouble();
          if (freshData['walletSettled'] != true && jobTotal > 0) {
            final double platformCommission =
                (jobTotal * 0.10).roundToDouble();
            final double agentEarnings = jobTotal - platformCommission;
            final bool isCash =
                (freshData['paymentMethod'] ?? '').toString().toLowerCase() ==
                'cash';
            final double walletDelta =
                isCash ? -platformCommission : agentEarnings;

            transaction.update(agentRef, {
              'walletBalance': FieldValue.increment(walletDelta),
              'totalEarnings': FieldValue.increment(agentEarnings),
              'completedJobs': FieldValue.increment(1),
            });

            transaction.set(txRef, {
              'agentId': _currentUid,
              'amount': walletDelta,
              'type': isCash ? 'debit' : 'credit',
              'description': isCash
                  ? 'Platform Commission (Cash Job)'
                  : 'Job Earnings (after 10% platform fee)',
              'jobId': widget.jobId,
              'timestamp': FieldValue.serverTimestamp(),
              'status': 'success',
            });

            jobUpdates['walletSettled'] = true;
          }

          transaction.update(jobRef, jobUpdates);
        });

        return validationError;
      }

      return 'Invalid OTP type.';
    } catch (e) {
      return 'Could not verify OTP: $e';
    }
  }

  void _showOtpVerificationSheet(String type) {
    final c = AgentColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _OtpVerificationSheet(
        type: type,
        onVerifyPin: _verifyAgentOTP,
      ),
    );
  }

  Future<void> _cancelJob() async {
    final c = AgentColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: c.border),
        ),
        title: Text(
          'Cancel Job?',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
        content: Text(
          'This will remove you from this job and send it back to the marketplace.',
          style: TextStyle(color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep Job'),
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

    if (confirm != true) return;
    setState(() => _isLoading = true);

    try {
      await FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId)
          .update({
            'status': 'pending_quote',
            'agentId': FieldValue.delete(),
            'agentName': FieldValue.delete(),
            'agentPhone': FieldValue.delete(),
            'agentRating': FieldValue.delete(),
            'acceptedAt': FieldValue.delete(),
            'price': 0.0,
          });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Job cancelled. Open for others.')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _updateStatus(String newStatus, {double? quotePrice}) async {
    await HapticFeedback.mediumImpact();
    setState(() => _isLoading = true);

    try {
      if (newStatus == 'accepted') {
        final agentDoc = await FirebaseFirestore.instance
            .collection('agents')
            .doc(_currentUid)
            .get();

        final double walletBalance =
            (agentDoc.data()?['walletBalance'] ?? 0).toDouble();

        if (walletBalance < 500.0) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Low Balance! You need at least ₹500 in your wallet to accept jobs.',
                ),
                backgroundColor: Colors.red,
                behavior: SnackBarBehavior.floating,
                duration: Duration(seconds: 4),
              ),
            );
          }
          setState(() => _isLoading = false);
          return;
        }
      }

      final docRef = FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId);

      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(docRef);
        if (!snapshot.exists) throw Exception('Job does not exist!');

        final currentStatus = snapshot.get('status') as String;

        if (newStatus == 'accepted' &&
            currentStatus != 'pending' &&
            currentStatus != 'pending_quote') {
          throw Exception('Job is already taken.');
        }

        final Map<String, dynamic> updateData = {};

        if (newStatus == 'accepted') {
          if (quotePrice != null) {
            updateData['price'] = quotePrice;
            updateData['quotedAt'] = FieldValue.serverTimestamp();
            updateData['status'] = 'pending_approval';
            updateData['agentId'] = _currentUid;
          } else {
            updateData['status'] = 'accepted';
            updateData['acceptedAt'] = FieldValue.serverTimestamp();
            updateData['agentId'] = _currentUid;
          }

          final agentSnap = await transaction.get(
            FirebaseFirestore.instance.collection('agents').doc(_currentUid),
          );
          if (agentSnap.exists) {
            updateData['agentName'] = agentSnap.get('name') ?? '';
            updateData['agentPhone'] = agentSnap.get('phone') ?? '';
            updateData['agentRating'] = agentSnap.get('rating') ?? 0.0;
          }
        } else if (newStatus == 'completed') {
          updateData['status'] = 'completed';
          updateData['completedAt'] = FieldValue.serverTimestamp();
          updateData['paymentStatus'] = 'unpaid';
        }

        transaction.update(docRef, updateData);
      });

      if (mounted) {
        final msg = newStatus == 'accepted'
            ? (quotePrice != null ? 'Quote sent!' : 'Job accepted!')
            : 'Job marked as complete! Waiting for customer payment.';

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(widget.jobId)
          .snapshots(),
      builder: (context, snapshot) {
        final data = snapshot.hasData && snapshot.data!.exists
            ? snapshot.data!.data() as Map<String, dynamic>
            : widget.jobData;

        final String title = data['title'] ?? 'Untitled Job';
        final String description = data['description'] ?? 'No description.';
        final String address = data['address'] ?? 'No location';
        final double price = (data['price'] ?? 0).toDouble();
        final bill = JobBillBreakdown.fromJobMap(data);
        final double displayPrice =
            bill.grandTotal > 0 ? bill.grandTotal : price;
        final String category = data['category'] ?? 'General';
        final String customerName = data['customerName'] ?? 'Customer';
        final String status = data['status'] ?? 'pending';
        final String paymentStatus = data['paymentStatus'] ?? 'pending';
        final String? customerPhone = data['customerPhone'];
        final String? imageUrl = data['imageUrl'];
        final String? completionImageUrl =
            data['completionImageUrl']?.toString();
        final GeoPoint? location = data['location'];
        final Timestamp? scheduledTs = data['scheduledTime'];

        final String scheduledStr = scheduledTs != null
            ? DateFormat('MMM d, y • h:mm a').format(scheduledTs.toDate())
            : 'ASAP';

        return Scaffold(
          backgroundColor: c.bg,
          appBar: AppBar(
            backgroundColor: c.surface,
            elevation: 0,
            centerTitle: true,
            leading: IconButton(
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: c.textPrimary,
                size: 20,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            title: Text(
              'Job Details',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
              ),
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StreamBuilder<DocumentSnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('serviceRequests')
                            .doc(widget.jobId)
                            .collection('quotes')
                            .doc(_currentUid)
                            .snapshots(),
                        builder: (context, qSnap) {
                          final bool hasQuote =
                              qSnap.hasData && qSnap.data!.exists;
                          return PartnerJobTimeline(
                            status: status,
                            paymentStatus: paymentStatus,
                            hasSubmittedQuote: hasQuote,
                          );
                        },
                      ),

                      if (imageUrl != null && imageUrl.isNotEmpty) ...[
                        GestureDetector(
                          onTap: () => showDialog(
                            context: context,
                            builder: (_) => Dialog(
                              backgroundColor: Colors.transparent,
                              child: InteractiveViewer(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Image.network(imageUrl),
                                ),
                              ),
                            ),
                          ),
                          child: Container(
                            height: 210,
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: c.border),
                              image: DecorationImage(
                                image: NetworkImage(imageUrl),
                                fit: BoxFit.cover,
                              ),
                            ),
                            child: Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                color: Colors.black26,
                              ),
                              alignment: Alignment.bottomRight,
                              padding: const EdgeInsets.all(12),
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: Colors.black54,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: const Icon(
                                  Icons.fullscreen_rounded,
                                  color: Colors.white,
                                  size: 20,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],

                      if (completionImageUrl != null &&
                          completionImageUrl.isNotEmpty) ...[
                        _buildSectionHeader(c, 'Work Completed Proof'),
                        const SizedBox(height: 8),
                        GestureDetector(
                          onTap: () => showDialog(
                            context: context,
                            builder: (_) => Dialog(
                              backgroundColor: Colors.transparent,
                              child: InteractiveViewer(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(18),
                                  child: Image.network(completionImageUrl),
                                ),
                              ),
                            ),
                          ),
                          child: Container(
                            height: 170,
                            width: double.infinity,
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: c.border),
                              image: DecorationImage(
                                image: NetworkImage(completionImageUrl),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      ],

                      Container(
                        width: double.infinity,
                        margin: const EdgeInsets.only(bottom: 16),
                        padding: const EdgeInsets.symmetric(
                          vertical: 14,
                          horizontal: 16,
                        ),
                        decoration: BoxDecoration(
                          color: c.amber.withValues(
                            alpha: c.isDark ? 0.14 : 0.08,
                          ),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: c.amber.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: c.amber.withValues(alpha: 0.16),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.calendar_today_rounded,
                                color: c.amber,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'SCHEDULED FOR',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: c.amber,
                                      letterSpacing: 0.6,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  Text(
                                    scheduledStr,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14.5,
                                      color: c.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(22),
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFF059669), Color(0xFF0D9488)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Column(
                          children: [
                            Text(
                              category.toUpperCase(),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 1.4,
                                fontSize: 11.5,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              displayPrice > 0
                                  ? '₹${displayPrice.toStringAsFixed(0)}'
                                  : 'Open for Quotes',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              bill.hasAddOns
                                  ? 'Base ₹${bill.basePrice.toStringAsFixed(0)} + Approved Add-ons ₹${bill.approvedExtraTotal.toStringAsFixed(0)}'
                                  : (displayPrice > 0
                                      ? 'Confirmed Job Amount'
                                      : 'Submit your competitive price'),
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      _buildSectionHeader(c, 'Problem Description'),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: c.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              title,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              description,
                              style: TextStyle(
                                fontSize: 14,
                                color: c.textSecondary,
                                height: 1.55,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),

                      _buildSectionHeader(c, 'Location & Customer'),
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: c.border),
                        ),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: _buildDetailRow(
                                    c,
                                    Icons.location_on_rounded,
                                    'Address',
                                    address,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                IconButton.filled(
                                  onPressed: () =>
                                      _launchMap(location, address),
                                  icon: const Icon(
                                    Icons.directions_rounded,
                                    color: Colors.white,
                                  ),
                                  style: IconButton.styleFrom(
                                    backgroundColor: c.accentBlue,
                                  ),
                                  tooltip: 'Navigate',
                                ),
                              ],
                            ),
                            if (status != 'pending' &&
                                status != 'pending_quote') ...[
                              Divider(height: 28, color: c.border),
                              Row(
                                children: [
                                  Expanded(
                                    child: _buildDetailRow(
                                      c,
                                      Icons.person_rounded,
                                      'Customer',
                                      customerName,
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton.filled(
                                        onPressed: () =>
                                            _makePhoneCall(customerPhone),
                                        icon: const Icon(
                                          Icons.phone_rounded,
                                          color: Colors.white,
                                        ),
                                        style: IconButton.styleFrom(
                                          backgroundColor: c.primary,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      IconButton.filled(
                                        onPressed: () => Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) => ChatScreen(
                                              jobId: widget.jobId,
                                              otherUserName: customerName,
                                            ),
                                          ),
                                        ),
                                        icon: const Icon(
                                          Icons.chat_bubble_rounded,
                                          color: Colors.white,
                                        ),
                                        style: IconButton.styleFrom(
                                          backgroundColor: c.indigo,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (status == 'in_progress' || bill.hasAddOns) ...[
                        const SizedBox(height: 20),
                        _buildExtraWorkSection(
                          c: c,
                          bill: bill,
                          canEdit:
                              status == 'in_progress' && paymentStatus != 'paid',
                        ),
                      ],
                      const SizedBox(height: 28),
                    ],
                  ),
                ),
              ),

              Container(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 22),
                decoration: BoxDecoration(
                  color: c.surface,
                  border: Border(top: BorderSide(color: c.border)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _buildActionArea(c, status, paymentStatus, price),
                    if (status == 'accepted') ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: TextButton(
                          onPressed: _isLoading ? null : _cancelJob,
                          style: TextButton.styleFrom(foregroundColor: c.red),
                          child: const Text(
                            'Cancel Job',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildActionArea(
    AgentColors c,
    String status,
    String paymentStatus,
    double price,
  ) {
    if (status == 'pending_quote' || (status == 'pending' && price == 0)) {
      return StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('serviceRequests')
            .doc(widget.jobId)
            .collection('quotes')
            .doc(_currentUid)
            .snapshots(),
        builder: (context, quoteSnap) {
          if (quoteSnap.hasData && quoteSnap.data!.exists) {
            final qData = quoteSnap.data!.data() as Map<String, dynamic>;
            final qPrice = (qData['price'] ?? 0).toDouble();
            final qNote = (qData['note'] ?? '').toString();
            final qStatus = (qData['status'] ?? 'pending').toString();

            if (qStatus == 'declined') {
              return _buildPrimaryButton(
                label: 'QUOTE DECLINED • SEND NEW QUOTE',
                color: c.amber,
                icon: Icons.refresh_rounded,
                onPressed: () => _showQuoteDialog(
                  existingPrice: qPrice,
                  existingNote: qNote,
                ),
              );
            }

            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildStatusContainer(
                  c,
                  'YOUR QUOTE: ₹${qPrice.toStringAsFixed(0)} (WAITING CUSTOMER)',
                  c.amber,
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _isLoading
                        ? null
                        : () => _showQuoteDialog(
                            existingPrice: qPrice,
                            existingNote: qNote,
                          ),
                    icon: const Icon(Icons.edit_rounded, size: 17),
                    label: const Text('Update Quote'),
                  ),
                ),
              ],
            );
          }

          return _buildPrimaryButton(
            label: 'Quote Your Price',
            color: c.primary,
            icon: Icons.currency_rupee_rounded,
            onPressed: _showQuoteDialog,
          );
        },
      );
    }
    if (status == 'pending') {
      return _buildPrimaryButton(
        label: 'Accept Job',
        color: c.primary,
        icon: Icons.check_circle_outline_rounded,
        onPressed: () => _updateStatus('accepted'),
      );
    }
    if (status == 'pending_approval') {
      return _buildStatusContainer(
        c,
        'WAITING FOR CUSTOMER APPROVAL',
        c.amber,
      );
    }
    if (status == 'accepted') {
      return _SliderCompleteButton(
        label: 'Slide to Start',
        onSlideComplete: () => _showOtpVerificationSheet('start'),
      );
    }
    if (status == 'in_progress') {
      if (paymentStatus == 'paid') {
        return _SliderCompleteButton(
          label: 'Slide to Complete',
          onSlideComplete: () => _showOtpVerificationSheet('end'),
        );
      } else if (paymentStatus == 'pending_payment') {
        return _buildStatusContainer(
          c,
          'WAITING FOR CUSTOMER PAYMENT...',
          c.teal,
        );
      } else {
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed:
                    _isUploadingProof ? null : _pickAndUploadCompletionProof,
                icon: _isUploadingProof
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.camera_alt_outlined, size: 18),
                label: Text(
                  _isUploadingProof
                      ? 'Uploading Photo...'
                      : 'Upload Work Proof Photo',
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: c.teal,
                  side: BorderSide(color: c.teal),
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            _buildPrimaryButton(
              label: 'Request Payment',
              color: c.teal,
              icon: Icons.payments_rounded,
              onPressed: _requestPayment,
            ),
          ],
        );
      }
    }
    if (status == 'completed') {
      return _buildStatusContainer(c, 'JOB COMPLETED', c.primary);
    }

    return _buildStatusContainer(c, 'JOB CLOSED', c.textMuted);
  }

  Widget _buildStatusContainer(AgentColors c, String text, Color accent) {
    return Container(
      width: double.infinity,
      height: 52,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: c.isDark ? 0.14 : 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Text(
        text,
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.w800,
          color: accent,
          fontSize: 12.5,
        ),
      ),
    );
  }

  Widget _buildPrimaryButton({
    required String label,
    required Color color,
    required IconData icon,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: ElevatedButton.icon(
        onPressed: _isLoading ? null : onPressed,
        icon: _isLoading
            ? const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Icon(icon, size: 20),
        label: Text(
          label,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(AgentColors c, String title) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w800,
        color: c.textSecondary,
      ),
    );
  }

  Widget _buildExtraWorkSection({
    required AgentColors c,
    required JobBillBreakdown bill,
    required bool canEdit,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            _buildSectionHeader(c, 'Work & Expense Breakdown'),
            if (canEdit)
              TextButton.icon(
                onPressed: _isLoading
                    ? null
                    : () => _showAddExtraWorkSheet(bill),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                icon: Icon(Icons.add_circle_outline_rounded, size: 17, color: c.primary),
                label: Text(
                  'Add Extra Work',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                    color: c.primary,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.border),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Base Accepted Quote',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: c.textSecondary,
                    ),
                  ),
                  Text(
                    '₹${bill.basePrice.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                ],
              ),
              if (!bill.hasAddOns) ...[
                const SizedBox(height: 10),
                Text(
                  canEdit
                      ? 'Customer asked for extra repairs or parts on-site? Tap "Add Extra Work" so the full bill stays protected in-app.'
                      : 'No extra add-ons logged for this visit.',
                  style: TextStyle(fontSize: 12, color: c.textMuted, height: 1.35),
                ),
              ] else ...[
                Divider(height: 22, color: c.border),
                ...bill.items.map((item) {
                  final Color statusColor = item.isApproved
                      ? c.primary
                      : (item.isDeclined ? c.red : c.amber);
                  final String statusLabel = item.isApproved
                      ? 'Approved'
                      : (item.isDeclined ? 'Declined' : 'Awaiting Customer');

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textPrimary,
                                  decoration: item.isDeclined
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: statusColor.withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      statusLabel,
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        fontWeight: FontWeight.w800,
                                        color: statusColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      item.category,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: c.textMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (item.notes.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                Text(
                                  item.notes,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color: c.textSecondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '+₹${item.amount.toStringAsFixed(0)}',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13.5,
                                color: item.isDeclined
                                    ? c.textMuted
                                    : c.textPrimary,
                              ),
                            ),
                            if (canEdit && !item.isApproved)
                              GestureDetector(
                                onTap: _isLoading
                                    ? null
                                    : () => _removeExtraWorkItem(item.id),
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    'Remove',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: c.red,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
                Divider(height: 18, color: c.border),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Approved Total',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      '₹${bill.grandTotal.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        color: c.primary,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDetailRow(
    AgentColors c,
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: c.surfaceElevated,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, size: 20, color: c.textSecondary),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: c.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SliderCompleteButton extends StatefulWidget {
  final VoidCallback onSlideComplete;
  final String label;

  const _SliderCompleteButton({
    required this.onSlideComplete,
    required this.label,
  });

  @override
  State<_SliderCompleteButton> createState() => _SliderCompleteButtonState();
}

class _SliderCompleteButtonState extends State<_SliderCompleteButton>
    with SingleTickerProviderStateMixin {
  double _dragPosition = 0;
  bool _isCompleted = false;

  static const double _thumbSize = 56;
  static const double _trackHeight = 60;

  late AnimationController _shakeController;
  late Animation<double> _shakeAnimation;

  @override
  void initState() {
    super.initState();
    _shakeController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _shakeAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _shakeController, curve: Curves.elasticOut),
    );
  }

  @override
  void dispose() {
    _shakeController.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details, double maxWidth) {
    if (_isCompleted) return;
    setState(() {
      _dragPosition = (_dragPosition + details.delta.dx).clamp(
        0,
        maxWidth - _thumbSize,
      );
    });
  }

  void _onDragEnd(DragEndDetails details, double maxWidth) {
    if (_isCompleted) return;

    final threshold = (maxWidth - _thumbSize) * 0.85;

    if (_dragPosition >= threshold) {
      HapticFeedback.mediumImpact();
      setState(() {
        _dragPosition = maxWidth - _thumbSize;
        _isCompleted = true;
      });
      Future.delayed(const Duration(milliseconds: 260), () {
        widget.onSlideComplete();
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            setState(() {
              _dragPosition = 0;
              _isCompleted = false;
            });
          }
        });
      });
    } else {
      setState(() => _dragPosition = 0);
      _shakeController.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    final primaryColor = c.primary;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxWidth = constraints.maxWidth;
        final progress = _dragPosition / (maxWidth - _thumbSize);

        return AnimatedBuilder(
          animation: _shakeAnimation,
          builder: (context, child) {
            return Transform.translate(
              offset: Offset(
                _isCompleted
                    ? 0
                    : _shakeAnimation.value == 0
                    ? 0
                    : 4 * (0.5 - (_shakeAnimation.value % 0.25) / 0.25),
                0,
              ),
              child: child,
            );
          },
          child: Container(
            height: _trackHeight,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Color.lerp(
                primaryColor.withValues(alpha: 0.14),
                primaryColor.withValues(alpha: 0.28),
                progress,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: primaryColor.withValues(alpha: 0.35)),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(15),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Container(
                        width: _dragPosition + _thumbSize,
                        decoration: BoxDecoration(
                          color: primaryColor.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(15),
                        ),
                      ),
                    ),
                  ),
                ),
                Center(
                  child: AnimatedOpacity(
                    opacity: 1 - progress,
                    duration: const Duration(milliseconds: 100),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const SizedBox(width: _thumbSize),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: primaryColor.withValues(alpha: 0.5),
                          size: 18,
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: primaryColor.withValues(alpha: 0.7),
                          size: 18,
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: primaryColor,
                          size: 18,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          widget.label,
                          style: TextStyle(
                            color: primaryColor,
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Positioned(
                  left: _dragPosition,
                  top: 0,
                  bottom: 0,
                  child: GestureDetector(
                    onHorizontalDragUpdate: (d) => _onDragUpdate(d, maxWidth),
                    onHorizontalDragEnd: (d) => _onDragEnd(d, maxWidth),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 100),
                      width: _thumbSize,
                      height: _thumbSize,
                      margin: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: primaryColor,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Icon(
                        _isCompleted
                            ? Icons.check_rounded
                            : Icons.chevron_right_rounded,
                        color: Colors.white,
                        size: 28,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuoteDialog extends StatefulWidget {
  final double? existingPrice;
  final String? existingNote;

  const _QuoteDialog({this.existingPrice, this.existingNote});

  @override
  State<_QuoteDialog> createState() => _QuoteDialogState();
}

class _QuoteDialogState extends State<_QuoteDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _priceController;
  late final TextEditingController _noteController;

  @override
  void initState() {
    super.initState();
    _priceController = TextEditingController(
      text: widget.existingPrice != null && widget.existingPrice! > 0
          ? widget.existingPrice!.toStringAsFixed(0)
          : '',
    );
    _noteController = TextEditingController(text: widget.existingNote ?? '');
  }

  @override
  void dispose() {
    _priceController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    return AlertDialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: c.border),
      ),
      title: Text(
        widget.existingPrice != null ? 'Update Your Quote' : 'Submit Quote',
        style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
      ),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Review the job details and enter your price quote:',
              style: TextStyle(color: c.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _priceController,
              keyboardType: TextInputType.number,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Amount (₹)',
                prefixText: '₹ ',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              validator: (v) {
                if (v == null || v.isEmpty) return 'Enter an amount';
                final price = double.tryParse(v);
                if (price == null || price <= 0) {
                  return 'Enter a valid amount';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteController,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Note for customer (optional)',
                hintText: 'e.g. Includes inspection & basic spares',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              final price = double.parse(_priceController.text.trim());
              final note = _noteController.text.trim();
              Navigator.pop(context, (price: price, note: note));
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: c.primary,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          child: Text(
            widget.existingPrice != null ? 'Update Quote' : 'Send Quote',
          ),
        ),
      ],
    );
  }
}

class _OtpVerificationSheet extends StatefulWidget {
  final String type;
  final Future<String?> Function(String pin, String type, BuildContext ctx)
  onVerifyPin;

  const _OtpVerificationSheet({required this.type, required this.onVerifyPin});

  @override
  State<_OtpVerificationSheet> createState() => _OtpVerificationSheetState();
}

class _OtpVerificationSheetState extends State<_OtpVerificationSheet> {
  final TextEditingController _pinController = TextEditingController();
  String? _errorMessage;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    final defaultPinTheme = PinTheme(
      width: 48,
      height: 58,
      textStyle: TextStyle(
        fontSize: 22,
        color: c.textPrimary,
        fontWeight: FontWeight.w800,
      ),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        border: Border.all(color: c.borderStrong),
        borderRadius: BorderRadius.circular(12),
      ),
    );

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom + 32,
        top: 24,
        left: 24,
        right: 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: c.borderStrong,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            widget.type == 'start'
                ? 'Verify Start Code'
                : 'Verify Completion Code',
            style: TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
              color: c.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            widget.type == 'start'
                ? 'Ask the customer for the 6-digit START code on their app.'
                : 'Ask the customer for the final 6-digit END code to finish the job.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13.5, color: c.textSecondary),
          ),
          const SizedBox(height: 28),
          Pinput(
            controller: _pinController,
            length: 6,
            defaultPinTheme: defaultPinTheme,
            focusedPinTheme: defaultPinTheme.copyDecorationWith(
              border: Border.all(color: c.primary, width: 2),
            ),
            onChanged: (_) {
              if (_errorMessage != null) {
                setState(() => _errorMessage = null);
              }
            },
            onCompleted: (pin) async {
              final err = await widget.onVerifyPin(pin, widget.type, context);
              if (err != null && mounted) {
                _pinController.clear();
                setState(() => _errorMessage = err);
              }
            },
          ),
          if (_errorMessage != null) ...[
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: c.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: c.red.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline_rounded, color: c.red, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _errorMessage!,
                      style: TextStyle(
                        color: c.red,
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Stateful modal bottom sheet for Partners to log on-site extra work or
/// material costs so controllers dispose cleanly only after the close animation.
class AddExtraWorkSheet extends StatefulWidget {
  const AddExtraWorkSheet({super.key});

  @override
  State<AddExtraWorkSheet> createState() => _AddExtraWorkSheetState();
}

class _AddExtraWorkSheetState extends State<AddExtraWorkSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _notesCtrl = TextEditingController();
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  String _selectedCategory = 'Additional Work';

  @override
  void dispose() {
    _titleCtrl.dispose();
    _amountCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final amount = double.parse(_amountCtrl.text.trim());
    FocusManager.instance.primaryFocus?.unfocus();
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    Navigator.of(context).pop(
      ExtraWorkItem(
        id: 'ext_$nowMs',
        title: _titleCtrl.text.trim(),
        category: _selectedCategory,
        notes: _notesCtrl.text.trim(),
        amount: amount,
        status: 'pending_approval',
        addedAtMs: nowMs,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: c.borderStrong)),
        ),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: c.borderStrong,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Add Extra Work or Expense',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Customer will review and approve this add-on on their Checkout screen.',
                  style: TextStyle(fontSize: 12.5, color: c.textSecondary),
                ),
                const SizedBox(height: 14),
                Wrap(
                  spacing: 8,
                  children: [
                    'Additional Work',
                    'Parts & Materials',
                  ].map((cat) {
                    final active = _selectedCategory == cat;
                    return ChoiceChip(
                      label: Text(cat),
                      selected: active,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                      selectedColor: c.primary.withValues(alpha: 0.16),
                      backgroundColor: c.surfaceElevated,
                      side: BorderSide(color: active ? c.primary : c.border),
                      labelStyle: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: active ? c.primary : c.textSecondary,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _titleCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Work / Item Description',
                    hintText: 'e.g. Sofa leg repair or Lock replacement',
                    prefixIcon: Icon(Icons.build_outlined, size: 20),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty
                      ? 'Enter work or item description'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _amountCtrl,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(
                    labelText: 'Extra Amount (₹)',
                    hintText: 'e.g. 350',
                    prefixIcon: Icon(Icons.currency_rupee_rounded, size: 20),
                  ),
                  validator: (v) {
                    final parsed = double.tryParse((v ?? '').trim()) ?? 0;
                    if (parsed < 1) return 'Enter at least ₹1';
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notesCtrl,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Notes / Breakdown (Optional)',
                    hintText: 'Material details or time estimate',
                    prefixIcon: Icon(Icons.notes_rounded, size: 20),
                  ),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  height: 50,
                  child: ElevatedButton(
                    onPressed: _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: c.primary,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: const Text(
                      'Send to Customer for Approval',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:intl/intl.dart';
import 'package:latlong2/latlong.dart';
import 'package:geocoding/geocoding.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:servicesphere/core/services/notification_service.dart';
import 'package:servicesphere/core/theme/app_theme.dart';
import 'package:servicesphere/core/utils/otp_helper.dart';
import 'package:servicesphere/features/booking/location_picker_screen.dart';

class BookServiceScreen extends StatefulWidget {
  final String categoryName;
  final String? initialTitle;
  final String? initialDescription;
  final String? initialAddress;
  final String? initialPhone;
  final String? preferredAgentId;
  final String? preferredAgentName;

  const BookServiceScreen({
    super.key,
    required this.categoryName,
    this.initialTitle,
    this.initialDescription,
    this.initialAddress,
    this.initialPhone,
    this.preferredAgentId,
    this.preferredAgentName,
  });

  @override
  State<BookServiceScreen> createState() => _BookServiceScreenState();
}

class _BookServiceScreenState extends State<BookServiceScreen> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _descController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();

  DateTime? _selectedDate;
  TimeOfDay? _selectedTime;
  GeoPoint? _selectedGeoPoint;
  String? _selectedAddressId;
  XFile? _selectedImage;

  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialTitle != null) {
      _titleController.text = widget.initialTitle!;
    }
    if (widget.initialDescription != null) {
      _descController.text = widget.initialDescription!;
    }
    if (widget.initialAddress != null) {
      _addressController.text = widget.initialAddress!;
    }
    if (widget.initialPhone != null) {
      _phoneController.text = widget.initialPhone!;
    } else {
      _prefillUserPhone();
    }
  }

  Future<void> _prefillUserPhone() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    String? candidate = user.phoneNumber;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final data = doc.data();
      if (data != null) {
        final stored = (data['phone'] ?? data['phoneNumber'] ?? '').toString();
        if (stored.trim().isNotEmpty) {
          candidate = stored;
        }
      }
    } catch (_) {}
    if (!mounted || _phoneController.text.isNotEmpty) return;
    final digits = (candidate ?? '').replaceAll(RegExp(r'\D'), '');
    if (digits.length >= 10) {
      _phoneController.text = digits.substring(digits.length - 10);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Map<String, String> _getCategoryHints() {
    final category = widget.categoryName.toLowerCase();

    if (category.contains('clean')) {
      return {
        'title': 'e.g. Deep Cleaning 2BHK',
        'desc': 'Need kitchen and 2 bathrooms deep cleaned...',
      };
    } else if (category.contains('plumb')) {
      return {
        'title': 'e.g. Fix Leaking Sink',
        'desc': 'Water leaking from the pipe under the kitchen sink...',
      };
    } else if (category.contains('electr')) {
      return {
        'title': 'e.g. Fix Power Outlet',
        'desc': 'Socket in the bedroom not working, needs inspection...',
      };
    } else if (category.contains('paint')) {
      return {
        'title': 'e.g. Paint Living Room',
        'desc': 'Living room walls need repainting, approx 400 sq ft...',
      };
    } else if (category.contains('ac') || category.contains('repair')) {
      return {
        'title': 'e.g. AC Not Cooling',
        'desc': 'Split AC in bedroom not cooling, making noise...',
      };
    } else if (category.contains('carpent')) {
      return {
        'title': 'e.g. Fix Broken Cabinet',
        'desc': 'Kitchen cabinet door hinge broken, needs replacement...',
      };
    } else if (category.contains('appliance')) {
      return {
        'title': 'e.g. Washing Machine Repair',
        'desc': 'Washing machine not spinning, making loud noise...',
      };
    } else if (category.contains('pest')) {
      return {
        'title': 'e.g. Cockroach Treatment',
        'desc': 'Cockroach infestation in kitchen and bathroom...',
      };
    } else if (category.contains('garden')) {
      return {
        'title': 'e.g. Garden Trimming',
        'desc': 'Need lawn mowed and plants trimmed in backyard...',
      };
    } else if (category.contains('secur')) {
      return {
        'title': 'e.g. Install CCTV Camera',
        'desc': 'Need 2 CCTV cameras installed at entrance and backyard...',
      };
    } else if (category.contains('mov')) {
      return {
        'title': 'e.g. Move 2BHK Furniture',
        'desc': 'Need help moving furniture from 2BHK to new flat nearby...',
      };
    }

    return {
      'title': 'e.g. General Service',
      'desc': 'Describe the issue or service you need...',
    };
  }

  Future<void> _pickImage() async {
    final ImagePicker picker = ImagePicker();
    final c = ServiceSphereColors.of(context);

    showModalBottomSheet(
      context: context,
      backgroundColor: c.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Wrap(
            children: [
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.camera_alt_rounded, color: c.primary),
                ),
                title: const Text(
                  'Take a Picture',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final XFile? image =
                      await picker.pickImage(source: ImageSource.camera);
                  if (image != null) setState(() => _selectedImage = image);
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(Icons.photo_library_rounded, color: c.primary),
                ),
                title: const Text(
                  'Choose from Gallery',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                onTap: () async {
                  Navigator.pop(ctx);
                  final XFile? image =
                      await picker.pickImage(source: ImageSource.gallery);
                  if (image != null) setState(() => _selectedImage = image);
                },
              ),
              if (_selectedImage != null) ...[
                const SizedBox(height: 8),
                ListTile(
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: c.red.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.delete_outline_rounded, color: c.red),
                  ),
                  title: Text(
                    'Remove Photo',
                    style: TextStyle(color: c.red, fontWeight: FontWeight.w600),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    setState(() => _selectedImage = null);
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<String?> _uploadImage(String userId) async {
    if (_selectedImage == null) return null;

    try {
      final compressedBytes = await FlutterImageCompress.compressWithFile(
        _selectedImage!.path,
        minWidth: 800,
        minHeight: 800,
        quality: 75,
      );

      if (compressedBytes == null) return null;

      final storageRef = FirebaseStorage.instance
          .ref()
          .child('job_images')
          .child('${userId}_${DateTime.now().millisecondsSinceEpoch}.jpg');

      await storageRef.putData(compressedBytes);
      return await storageRef.getDownloadURL();
    } catch (e) {
      debugPrint('Image upload error: $e');
      return null;
    }
  }

  Future<void> _pickLocationOnMap() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const LocationPickerScreen()),
    );

    if (result != null && result is LatLng) {
      setState(() => _isLoading = true);
      try {
        _selectedGeoPoint = GeoPoint(result.latitude, result.longitude);
        _selectedAddressId = null;
        final placemarks = await placemarkFromCoordinates(
          result.latitude,
          result.longitude,
        );
        if (placemarks.isNotEmpty) {
          final place = placemarks[0];
          String formatted =
              '${place.name}, ${place.subLocality}, ${place.locality}';
          formatted = formatted.replaceAll(RegExp(r'^, | ,'), '').trim();
          _addressController.text = formatted;
        } else {
          _addressController.text = 'Pinned Location';
        }
      } catch (e) {
        _addressController.text = 'Pinned Location';
      } finally {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  void _applySavedAddress(String docId, Map<String, dynamic> addr) {
    HapticFeedback.selectionClick();
    final fullAddress = (addr['fullAddress'] ?? '').toString().trim();
    final GeoPoint? loc = addr['location'] is GeoPoint
        ? addr['location'] as GeoPoint
        : null;
    setState(() {
      _selectedAddressId = docId;
      _addressController.text = fullAddress;
      if (loc != null) {
        _selectedGeoPoint = loc;
      }
    });
    if (loc == null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            'Address filled! Tap the pin icon to lock GPS coordinates.',
          ),
        ),
      );
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? now,
      firstDate: now,
      lastDate: now.add(const Duration(days: 30)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime ?? TimeOfDay.now(),
    );
    if (picked != null) setState(() => _selectedTime = picked);
  }

  Future<void> _postJob() async {
    if (!_formKey.currentState!.validate()) return;

    if (_selectedDate == null || _selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a Date and Time.'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    if (_selectedGeoPoint == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Please pin your location on the map for accurate agent matching.',
          ),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('You must be logged in to book!')),
      );
      return;
    }

    await HapticFeedback.mediumImpact();
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {

      final String? imageUrl = await _uploadImage(user.uid);

      final scheduledDateTime = DateTime(
        _selectedDate!.year,
        _selectedDate!.month,
        _selectedDate!.day,
        _selectedTime!.hour,
        _selectedTime!.minute,
      );

      final createdJobRef =
          await FirebaseFirestore.instance.collection('serviceRequests').add({
        'title': _titleController.text.trim(),
        'description': _descController.text.trim(),
        'address': _addressController.text.trim(),
        'price': 0.0,
        'customerPhone': _phoneController.text.trim(),
        'category': widget.categoryName,
        'status': 'pending_quote',
        'customerId': user.uid,
        'customerName': user.displayName ?? 'Valued Customer',
        'createdAt': FieldValue.serverTimestamp(),
        'scheduledTime': Timestamp.fromDate(scheduledDateTime),
        'location': _selectedGeoPoint,
        'latitude': _selectedGeoPoint!.latitude,
        'longitude': _selectedGeoPoint!.longitude,
        'imageUrl': imageUrl,
        'startOtp': generateSixDigitOtp(),
        'endOtp': generateSixDigitOtp(),
        'paymentStatus': 'pending',
        if (widget.preferredAgentId != null)
          'preferredAgentId': widget.preferredAgentId,
        if (widget.preferredAgentName != null)
          'preferredAgentName': widget.preferredAgentName,
        'isReadByUser': false,
        'isHiddenFromUser': false,
      });

      unawaited(
        NotificationService().dispatchEvent(
          event: 'new_job',
          jobId: createdJobRef.id,
        ),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Request Sent! Waiting for Agent Quotes.'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error posting job: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  bool _isSameDay(DateTime? a, DateTime b) {
    if (a == null) return false;
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);
    final hints = _getCategoryHints();
    final user = FirebaseAuth.instance.currentUser;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final tomorrow = today.add(const Duration(days: 1));

    return Scaffold(
      backgroundColor: c.bg,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            backgroundColor: c.surface,
            elevation: 0,
            scrolledUnderElevation: 0.5,
            leading: IconButton(
              icon: Icon(
                Icons.arrow_back_ios_new_rounded,
                color: c.textPrimary,
                size: 20,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            centerTitle: true,
            title: Text(
              'Book ${widget.categoryName}',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                color: c.textPrimary,
                fontSize: 17.5,
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.preferredAgentName != null &&
                        widget.preferredAgentName!.isNotEmpty) ...[
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: c.teal.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: c.teal.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.verified_rounded, color: c.teal),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Direct request to ${widget.preferredAgentName}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                    ],
                    Text(
                      'Describe your task',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Share clear task details so verified local partners can send accurate quotes quickly.',
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 13.5,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 24),

                    // ── IMAGE PICKER ───────────────────────────────────
                    GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        height: 150,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: c.border),
                          image: _selectedImage != null
                              ? DecorationImage(
                                  image: FileImage(File(_selectedImage!.path)),
                                  fit: BoxFit.cover,
                                )
                              : null,
                        ),
                        child: _selectedImage == null
                            ? Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: c.primary.withValues(alpha: 0.12),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      Icons.add_photo_alternate_rounded,
                                      size: 28,
                                      color: c.primary,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'Add Reference Photo (Optional)',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              )
                            : Stack(
                                children: [
                                  Positioned(
                                    top: 10,
                                    right: 10,
                                    child: GestureDetector(
                                      onTap: () =>
                                          setState(() => _selectedImage = null),
                                      child: Container(
                                        padding: const EdgeInsets.all(6),
                                        decoration: const BoxDecoration(
                                          color: Colors.black54,
                                          shape: BoxShape.circle,
                                        ),
                                        child: const Icon(
                                          Icons.close_rounded,
                                          color: Colors.white,
                                          size: 18,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(height: 24),

                    // ── JOB TITLE & DESCRIPTION ────────────────────────
                    _buildTextField(
                      c: c,
                      controller: _titleController,
                      label: 'Job Title',
                      hint: hints['title']!,
                      icon: Icons.assignment_outlined,
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                    ),
                    const SizedBox(height: 18),
                    _buildTextField(
                      c: c,
                      controller: _descController,
                      label: 'Detailed Description',
                      hint: hints['desc']!,
                      icon: Icons.description_outlined,
                      maxLines: 3,
                    ),
                    const SizedBox(height: 20),

                    // ── QUICK DATE & TIME PRESETS ──────────────────────
                    Text(
                      'Schedule Visit',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: c.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        _QuickChoiceChip(
                          c: c,
                          label: 'Today',
                          selected: _isSameDay(_selectedDate, today),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedDate = today);
                          },
                        ),
                        _QuickChoiceChip(
                          c: c,
                          label: 'Tomorrow',
                          selected: _isSameDay(_selectedDate, tomorrow),
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(() => _selectedDate = tomorrow);
                          },
                        ),
                        _QuickChoiceChip(
                          c: c,
                          label: '10:00 AM',
                          selected: _selectedTime?.hour == 10 &&
                              _selectedTime?.minute == 0,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(
                              () => _selectedTime =
                                  const TimeOfDay(hour: 10, minute: 0),
                            );
                          },
                        ),
                        _QuickChoiceChip(
                          c: c,
                          label: '2:00 PM',
                          selected: _selectedTime?.hour == 14 &&
                              _selectedTime?.minute == 0,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(
                              () => _selectedTime =
                                  const TimeOfDay(hour: 14, minute: 0),
                            );
                          },
                        ),
                        _QuickChoiceChip(
                          c: c,
                          label: '6:00 PM',
                          selected: _selectedTime?.hour == 18 &&
                              _selectedTime?.minute == 0,
                          onTap: () {
                            HapticFeedback.selectionClick();
                            setState(
                              () => _selectedTime =
                                  const TimeOfDay(hour: 18, minute: 0),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: _pickDate,
                            child: _buildPickerContainer(
                              c,
                              icon: Icons.calendar_today_rounded,
                              label: 'Scheduled Date',
                              value: _selectedDate == null
                                  ? 'Select Date'
                                  : DateFormat('MMM dd, yyyy')
                                      .format(_selectedDate!),
                              isSelected: _selectedDate != null,
                            ),
                          ),
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: GestureDetector(
                            onTap: _pickTime,
                            child: _buildPickerContainer(
                              c,
                              icon: Icons.access_time_rounded,
                              label: 'Preferred Time',
                              value: _selectedTime == null
                                  ? 'Select Time'
                                  : _selectedTime!.format(context),
                              isSelected: _selectedTime != null,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 22),

                    // ── SAVED ADDRESSES QUICK CHIPS ────────────────────
                    if (user != null)
                      StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                        stream: FirebaseFirestore.instance
                            .collection('users')
                            .doc(user.uid)
                            .collection('addresses')
                            .orderBy('createdAt', descending: true)
                            .snapshots(),
                        builder: (context, addrSnap) {
                          final docs = addrSnap.data?.docs ?? [];
                          if (docs.isEmpty) return const SizedBox.shrink();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Saved Addresses',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              SizedBox(
                                height: 38,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: docs.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(width: 8),
                                  itemBuilder: (context, idx) {
                                    final doc = docs[idx];
                                    final data = doc.data();
                                    final label =
                                        (data['label'] ?? 'Saved').toString();
                                    final selected =
                                        _selectedAddressId == doc.id;
                                    return _QuickChoiceChip(
                                      c: c,
                                      icon: label.toLowerCase() == 'home'
                                          ? Icons.home_rounded
                                          : label.toLowerCase() == 'office'
                                              ? Icons.work_rounded
                                              : Icons.location_on_rounded,
                                      label: label,
                                      selected: selected,
                                      onTap: () =>
                                          _applySavedAddress(doc.id, data),
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                          );
                        },
                      ),

                    // ── ADDRESS FIELD ──────────────────────────────────
                    _buildTextField(
                      c: c,
                      controller: _addressController,
                      label: 'Service Address',
                      hint: 'Type address or drop map pin',
                      icon: Icons.map_outlined,
                      validator: (v) =>
                          v == null || v.trim().isEmpty ? 'Required' : null,
                      suffixIcon: _isLoading
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.5,
                                ),
                              ),
                            )
                          : Container(
                              margin: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: c.accentBlue.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: IconButton(
                                icon: Icon(
                                  Icons.pin_drop_rounded,
                                  color: c.accentBlue,
                                ),
                                onPressed: _pickLocationOnMap,
                                tooltip: 'Pin on Map',
                              ),
                            ),
                    ),

                    Padding(
                      padding: const EdgeInsets.only(top: 10, left: 4),
                      child: _selectedGeoPoint != null
                          ? Row(
                              children: [
                                Icon(
                                  Icons.check_circle_rounded,
                                  color: c.emerald,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Precise GPS coordinate locked',
                                  style: TextStyle(
                                    color: c.emerald,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            )
                          : Row(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  color: c.amber,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Drop a map pin or pick a saved GPS address',
                                  style: TextStyle(
                                    color: c.amber,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 18),

                    // ── PHONE NUMBER ───────────────────────────────────
                    _buildTextField(
                      c: c,
                      controller: _phoneController,
                      label: 'Contact Number',
                      hint: '10-digit mobile number',
                      icon: Icons.phone_android_rounded,
                      keyboardType: TextInputType.phone,
                      maxLength: 10,
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return 'Required';
                        if (v.trim().length != 10) return 'Must be 10 digits';
                        return null;
                      },
                    ),

                    const SizedBox(height: 36),

                    SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _postJob,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: c.primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2.5,
                                ),
                              )
                            : const Text(
                                'Request Quotes',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPickerContainer(
    ServiceSphereColors c, {
    required IconData icon,
    required String label,
    required String value,
    bool isSelected = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSelected ? c.primary : c.border,
          width: isSelected ? 1.8 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected ? c.primary : c.textSecondary,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isSelected ? c.primary : c.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: isSelected ? c.textPrimary : c.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required ServiceSphereColors c,
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    Widget? suffixIcon,
    int? maxLength,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, bottom: 7),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: c.textSecondary,
            ),
          ),
        ),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          validator: validator,
          maxLength: maxLength,
          buildCounter: (
            context, {
            required currentLength,
            required isFocused,
            maxLength,
          }) =>
              null,
          style: TextStyle(
            color: c.textPrimary,
            fontWeight: FontWeight.w600,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: c.surface,
            prefixIcon: Icon(icon, color: c.textMuted, size: 21),
            suffixIcon: suffixIcon,
            hintText: hint,
            hintStyle: TextStyle(
              color: c.textMuted,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 16,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: c.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: c.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: c.primary, width: 1.8),
            ),
            errorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: c.red, width: 1.5),
            ),
            focusedErrorBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16),
              borderSide: BorderSide(color: c.red, width: 1.8),
            ),
          ),
        ),
      ],
    );
  }
}

class _QuickChoiceChip extends StatelessWidget {
  final ServiceSphereColors c;
  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  const _QuickChoiceChip({
    required this.c,
    required this.label,
    this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? c.primary.withValues(alpha: 0.14) : c.surface,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: selected ? c.primary : c.border),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? c.primary : c.textSecondary,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  color: selected ? c.primary : c.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

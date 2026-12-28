import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';
import 'package:servicesphereagent/features/auth/services/auth_services.dart';

/// Post-Google-login Partner Profile completion screen.
/// Allows partners to fill remaining details (Phone Number, Service Skill,
/// Service Area) immediately or Skip and get reminders inside Notifications.
class AgentProfileSetupScreen extends StatefulWidget {
  final bool isPostSkipEdit;
  final Map<String, dynamic>? initialData;
  final Future<void> Function({
    required String name,
    required String phone,
    required String category,
    required String address,
  })? onSaveOverride;
  final Future<void> Function(List<String> remainingItems)? onSkipOverride;

  const AgentProfileSetupScreen({
    super.key,
    this.isPostSkipEdit = false,
    this.initialData,
    this.onSaveOverride,
    this.onSkipOverride,
  });

  @override
  State<AgentProfileSetupScreen> createState() =>
      _AgentProfileSetupScreenState();
}

class _AgentProfileSetupScreenState extends State<AgentProfileSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _authService = AgentAuthService();

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _categoryController;
  late final TextEditingController _addressController;
  TextEditingController? _skillFieldController;

  String _email = '';
  bool _isSaving = false;
  bool _isSkipping = false;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialData ?? <String, dynamic>{};
    _nameController = TextEditingController(
      text: (initial['name'] ?? '').toString(),
    );
    _phoneController = TextEditingController(
      text: (initial['phone'] ?? '').toString(),
    );
    _categoryController = TextEditingController(
      text: (initial['category'] ?? '').toString(),
    );
    _addressController = TextEditingController(
      text: (initial['address'] ?? '').toString(),
    );
    _email = (initial['email'] ?? '').toString();

    if (widget.initialData == null && Firebase.apps.isNotEmpty) {
      _hydrateFromFirebase();
    }
  }

  Future<void> _hydrateFromFirebase() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      if (_nameController.text.isEmpty && (user.displayName ?? '').isNotEmpty) {
        _nameController.text = user.displayName!.trim();
      }
      if (_email.isEmpty && (user.email ?? '').isNotEmpty) {
        _email = user.email!.trim();
      }

      final doc = await FirebaseFirestore.instance
          .collection('agents')
          .doc(user.uid)
          .get();
      if (!doc.exists || !mounted) return;

      final data = doc.data() ?? <String, dynamic>{};
      setState(() {
        if ((data['name'] ?? '').toString().trim().isNotEmpty) {
          _nameController.text = data['name'].toString().trim();
        }
        if ((data['phone'] ?? '').toString().trim().isNotEmpty) {
          _phoneController.text = data['phone'].toString().trim();
        }
        if ((data['category'] ?? '').toString().trim().isNotEmpty) {
          final savedCat = data['category'].toString().trim();
          _categoryController.text = savedCat;
          _skillFieldController?.text = savedCat;
        }
        if ((data['address'] ?? '').toString().trim().isNotEmpty) {
          _addressController.text = data['address'].toString().trim();
        }
      });
    } catch (e) {
      debugPrint('Failed hydrating partner setup fields: $e');
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _categoryController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  List<String> _computeCurrentRemaining() {
    return [
      if (_nameController.text.trim().isEmpty) 'Full Name',
      if (_phoneController.text.trim().isEmpty) 'Phone Number',
      if (_categoryController.text.trim().isEmpty) 'Primary Service Skill',
      if (_addressController.text.trim().isEmpty) 'Service Address',
    ];
  }

  void _selectSkillChip(String skill) {
    HapticFeedback.selectionClick();
    setState(() {
      _categoryController.text = skill;
      _skillFieldController?.value = TextEditingValue(
        text: skill,
        selection: TextSelection.collapsed(offset: skill.length),
      );
    });
  }

  Future<void> _saveDetails() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;

    if (_categoryController.text.trim().isEmpty) {
      _showSnack('Please select or type your primary service skill.', isError: true);
      return;
    }

    HapticFeedback.lightImpact();
    setState(() => _isSaving = true);

    try {
      final name = _nameController.text.trim();
      final phone = _phoneController.text.trim();
      final category = _categoryController.text.trim();
      final address = _addressController.text.trim();

      if (widget.onSaveOverride != null) {
        await widget.onSaveOverride!(
          name: name,
          phone: phone,
          category: category,
          address: address,
        );
      } else {
        await _authService.savePartnerProfile(
          name: name,
          phone: phone,
          category: category,
          address: address,
        );
      }

      if (!mounted) return;
      _showSnack('Partner profile completed! Welcome to ServiceSphere.');
      if (widget.isPostSkipEdit || Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) {
        _showSnack(
          e.toString().replaceAll('Exception:', '').trim(),
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _skipForNow() async {
    FocusScope.of(context).unfocus();
    HapticFeedback.selectionClick();
    setState(() => _isSkipping = true);

    final remaining = _computeCurrentRemaining();
    try {
      if (widget.onSkipOverride != null) {
        await widget.onSkipOverride!(remaining);
      } else {
        await _authService.markProfileSetupSkipped(
          remainingItems: remaining,
          name: _nameController.text,
          phone: _phoneController.text,
          category: _categoryController.text,
          address: _addressController.text,
        );
      }

      if (!mounted) return;
      final summary = remaining.isEmpty
          ? 'optional details'
          : remaining.join(', ');
      _showSnack(
        'Skipped for now · Check Notifications anytime to complete: $summary',
      );
      if (widget.isPostSkipEdit || Navigator.of(context).canPop()) {
        Navigator.of(context).pop(false);
      }
    } catch (e) {
      if (mounted) {
        _showSnack(
          'Could not skip right now: ${e.toString().replaceAll('Exception:', '').trim()}',
          isError: true,
        );
      }
    } finally {
      if (mounted) setState(() => _isSkipping = false);
    }
  }

  void _showSnack(String message, {bool isError = false}) {
    final c = AgentColors.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? c.red : c.primary,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    final remaining = _computeCurrentRemaining();
    final busy = _isSaving || _isSkipping;

    return Scaffold(
      backgroundColor: c.bg,
      body: Stack(
        children: [
          Container(
            height: 230,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Color(0xFF061410),
                  Color(0xFF064E3B),
                  Color(0xFF059669),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32)),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.isPostSkipEdit ||
                          Navigator.of(context).canPop())
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Material(
                            color: Colors.white.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              onTap: () => Navigator.of(context).pop(),
                              borderRadius: BorderRadius.circular(12),
                              child: const Padding(
                                padding: EdgeInsets.all(9),
                                child: Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  color: Colors.white,
                                  size: 18,
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 8),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(18),
                              color: Colors.white.withValues(alpha: 0.16),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3),
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(15),
                              child: Image.asset(
                                'lib/assets/images/icon.png',
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(
                                  Icons.handyman_rounded,
                                  color: Colors.white,
                                  size: 28,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Complete Partner Profile',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 22,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _email.isNotEmpty
                                      ? 'Signed in as $_email'
                                      : 'Add your contact & skill so customers can book you',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.84),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(color: c.border),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: c.isDark ? 0.42 : 0.08,
                              ),
                              blurRadius: 26,
                              offset: const Offset(0, 12),
                            ),
                          ],
                        ),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: (remaining.isEmpty
                                          ? c.primary
                                          : c.amber)
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: (remaining.isEmpty
                                            ? c.primary
                                            : c.amber)
                                        .withValues(alpha: 0.28),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      remaining.isEmpty
                                          ? Icons.check_circle_rounded
                                          : Icons.info_outline_rounded,
                                      size: 18,
                                      color: remaining.isEmpty
                                          ? c.primary
                                          : c.amber,
                                    ),
                                    const SizedBox(width: 9),
                                    Expanded(
                                      child: Text(
                                        remaining.isEmpty
                                            ? 'All partner details are filled! Save to finish setup.'
                                            : 'Remaining to fill: ${remaining.join(', ')}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w700,
                                          color: c.textPrimary,
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 18),
                              TextFormField(
                                controller: _nameController,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.next,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Full Name',
                                  prefixIcon: Icon(
                                    Icons.person_outline_rounded,
                                    size: 20,
                                  ),
                                ),
                                validator: (val) =>
                                    val == null || val.trim().isEmpty
                                        ? 'Please enter your full name'
                                        : null,
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _phoneController,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                inputFormatters: [
                                  FilteringTextInputFormatter.digitsOnly,
                                ],
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Phone Number',
                                  hintText: '10-digit mobile number',
                                  prefixIcon: Icon(
                                    Icons.phone_outlined,
                                    size: 20,
                                  ),
                                ),
                                validator: (val) =>
                                    val == null || val.trim().length < 10
                                        ? 'Enter valid 10-digit phone'
                                        : null,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Primary Service Skill',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                  color: c.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 7,
                                runSpacing: 7,
                                children: PartnerCategoryCatalog.quickSkills
                                    .map((skill) {
                                  final selected =
                                      _categoryController.text.trim() == skill;
                                  return ChoiceChip(
                                    label: Text(skill),
                                    selected: selected,
                                    onSelected: (_) => _selectSkillChip(skill),
                                    selectedColor:
                                        c.primary.withValues(alpha: 0.16),
                                    backgroundColor: c.surfaceElevated,
                                    side: BorderSide(
                                      color: selected ? c.primary : c.border,
                                    ),
                                    labelStyle: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: selected
                                          ? c.primary
                                          : c.textSecondary,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                  );
                                }).toList(),
                              ),
                              const SizedBox(height: 10),
                              Autocomplete<String>(
                                initialValue: TextEditingValue(
                                  text: _categoryController.text,
                                ),
                                optionsBuilder: (val) {
                                  if (val.text.isEmpty) {
                                    return const Iterable<String>.empty();
                                  }
                                  return PartnerCategoryCatalog
                                      .suggestedCategories
                                      .where(
                                    (opt) => opt.toLowerCase().contains(
                                          val.text.toLowerCase(),
                                        ),
                                  );
                                },
                                onSelected: (selection) => setState(
                                  () => _categoryController.text = selection,
                                ),
                                fieldViewBuilder:
                                    (context, textController, focusNode, _) {
                                  _skillFieldController = textController;
                                  if (textController.text !=
                                          _categoryController.text &&
                                      !focusNode.hasFocus) {
                                    textController.text =
                                        _categoryController.text;
                                  }
                                  return TextFormField(
                                    controller: textController,
                                    focusNode: focusNode,
                                    onChanged: (val) => setState(
                                      () => _categoryController.text = val,
                                    ),
                                    decoration: const InputDecoration(
                                      labelText: 'Service Category',
                                      hintText: 'Or type custom category...',
                                      prefixIcon: Icon(
                                        Icons.work_outline_rounded,
                                        size: 20,
                                      ),
                                    ),
                                    validator: (val) =>
                                        val == null || val.trim().isEmpty
                                            ? 'Service category is required'
                                            : null,
                                  );
                                },
                              ),
                              const SizedBox(height: 14),
                              TextFormField(
                                controller: _addressController,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.done,
                                onChanged: (_) => setState(() {}),
                                decoration: const InputDecoration(
                                  labelText: 'Service Area / Address (Optional)',
                                  hintText: 'e.g. Kalawad Road, Rajkot',
                                  prefixIcon: Icon(
                                    Icons.location_on_outlined,
                                    size: 20,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 22),
                              SizedBox(
                                height: 52,
                                child: ElevatedButton(
                                  onPressed: busy ? null : _saveDetails,
                                  child: _isSaving
                                      ? const SizedBox(
                                          width: 22,
                                          height: 22,
                                          child: CircularProgressIndicator(
                                            color: Colors.white,
                                            strokeWidth: 2.5,
                                          ),
                                        )
                                      : const Text(
                                          'Save & Continue to Hub',
                                          style: TextStyle(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 48,
                                child: OutlinedButton.icon(
                                  onPressed: busy ? null : _skipForNow,
                                  style: OutlinedButton.styleFrom(
                                    side: BorderSide(color: c.borderStrong),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: _isSkipping
                                      ? SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: c.textSecondary,
                                          ),
                                        )
                                      : Icon(
                                          Icons.schedule_rounded,
                                          size: 18,
                                          color: c.textSecondary,
                                        ),
                                  label: Text(
                                    'Skip for Now · Fill Later',
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'If you skip now, we will remind you in Notifications which details still remain.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: c.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

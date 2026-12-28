import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';

class PromotionsScreen extends StatefulWidget {
  final VoidCallback? onBack;
  final bool embedded;

  const PromotionsScreen({
    super.key,
    this.onBack,
    this.embedded = false,
  });

  @override
  State<PromotionsScreen> createState() => _PromotionsScreenState();
}

class _PromotionsScreenState extends State<PromotionsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _discountController = TextEditingController();
  final _validityController = TextEditingController();

  bool _isActive = true;
  bool _isSaving = false;
  bool _loadedOnce = false;

  @override
  void dispose() {
    _titleController.dispose();
    _discountController.dispose();
    _validityController.dispose();
    super.dispose();
  }

  Future<void> _savePromotion() async {
    if (!_formKey.currentState!.validate()) return;
    final c = AdminColors.of(context);
    setState(() => _isSaving = true);
    try {
      await FirebaseFirestore.instance
          .collection('promotions')
          .doc('active')
          .set({
            'title': _titleController.text.trim(),
            'discount': _discountController.text.trim(),
            'validity': _validityController.text.trim(),
            'isActive': _isActive,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Promotion banner updated live!'),
            backgroundColor: c.emerald,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving: $e'), backgroundColor: c.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    final body = Column(
      children: [
        if (!widget.embedded)
          HqPageHeader(
            title: 'Promo Banner Studio',
            subtitle: 'Publish live promotional offers to Customer Home',
            onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
          ),
        Expanded(
          child: StreamBuilder<DocumentSnapshot>(
            stream: FirebaseFirestore.instance
                .collection('promotions')
                .doc('active')
                .snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !_loadedOnce) {
                return const Center(child: CircularProgressIndicator());
              }

              if (!_loadedOnce) {
                final data = snapshot.data?.data() as Map<String, dynamic>?;
                _titleController.text =
                    (data?['title'] ?? 'Home Cleaning').toString();
                _discountController.text =
                    (data?['discount'] ?? '20% OFF').toString();
                _validityController.text =
                    (data?['validity'] ?? 'Valid until Oct 30').toString();
                _isActive = (data?['isActive'] as bool?) ?? true;
                _loadedOnce = true;
              }

              final previewTitle = _titleController.text.trim().isEmpty
                  ? 'Home Cleaning'
                  : _titleController.text.trim();
              final previewDiscount = _discountController.text.trim().isEmpty
                  ? '20% OFF'
                  : _discountController.text.trim();
              final previewValidity = _validityController.text.trim().isEmpty
                  ? 'Limited time offer'
                  : _validityController.text.trim();

              return SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      HqSectionTitle(
                        title: 'Live Customer App Preview',
                        accent: c.accentBlue,
                      ),
                      const SizedBox(height: 12),
                      AnimatedOpacity(
                        duration: const Duration(milliseconds: 200),
                        opacity: _isActive ? 1.0 : 0.45,
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1D3B5E), Color(0xFF2F5C8A)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF2F5C8A)
                                    .withValues(alpha: 0.25),
                                blurRadius: 16,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white.withValues(
                                          alpha: 0.2,
                                        ),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        previewDiscount,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      previewTitle,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 20,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      _isActive
                                          ? previewValidity
                                          : 'Banner hidden in Customer app',
                                      style: const TextStyle(
                                        color: Colors.white70,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.16),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.local_offer_rounded,
                                  color: Colors.white,
                                  size: 26,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: c.border),
                        ),
                        child: Column(
                          children: [
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Show Banner in Customer App',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                _isActive
                                    ? 'Visible on Customer Home screen'
                                    : 'Paused / Hidden from customers',
                                style: TextStyle(
                                  color: c.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                              value: _isActive,
                              onChanged: (val) =>
                                  setState(() => _isActive = val),
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _discountController,
                              style: TextStyle(color: c.textPrimary),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Badge / Discount (e.g. 20% OFF)',
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                  ? 'Enter discount badge'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _titleController,
                              style: TextStyle(color: c.textPrimary),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Headline (e.g. Home Cleaning)',
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                  ? 'Enter headline'
                                  : null,
                            ),
                            const SizedBox(height: 14),
                            TextFormField(
                              controller: _validityController,
                              style: TextStyle(color: c.textPrimary),
                              onChanged: (_) => setState(() {}),
                              decoration: const InputDecoration(
                                labelText: 'Subtitle / Validity',
                              ),
                              validator: (v) =>
                                  (v == null || v.trim().isEmpty)
                                  ? 'Enter validity text'
                                  : null,
                            ),
                            const SizedBox(height: 20),
                            SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: ElevatedButton.icon(
                                onPressed: _isSaving ? null : _savePromotion,
                                icon: _isSaving
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                          color: Colors.white,
                                          strokeWidth: 2,
                                        ),
                                      )
                                    : const Icon(Icons.publish_rounded),
                                label: Text(
                                  _isSaving
                                      ? 'Publishing...'
                                      : 'Publish Promotion',
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );

    if (widget.embedded) return Container(color: c.bg, child: body);
    return Scaffold(backgroundColor: c.bg, body: body);
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';

class CategoriesScreen extends StatefulWidget {
  final VoidCallback? onBack;
  final bool embedded;

  const CategoriesScreen({
    super.key,
    this.onBack,
    this.embedded = false,
  });

  @override
  State<CategoriesScreen> createState() => _CategoriesScreenState();
}

class _CategoriesScreenState extends State<CategoriesScreen> {
  static const List<IconData> _iconOptions = [
    Icons.home_repair_service_rounded,
    Icons.water_drop,
    Icons.cleaning_services,
    Icons.electrical_services,
    Icons.format_paint,
    Icons.microwave,
    Icons.carpenter,
    Icons.ac_unit,
    Icons.pest_control,
    Icons.security,
    Icons.local_florist,
    Icons.local_shipping,
  ];

  static const List<Color> _colorOptions = [
    Color(0xFF2196F3),
    Color(0xFF00BCD4),
    Color(0xFFFF9800),
    Color(0xFF9C27B0),
    Color(0xFFF44336),
    Color(0xFF795548),
    Color(0xFF4CAF50),
    Color(0xFF3F51B5),
  ];

  static final Map<int, IconData> _iconMap = {
    for (final icon in _iconOptions) icon.codePoint: icon,
  };

  Future<void> _addCategory() async {
    final c = AdminColors.of(context);
    final result = await showDialog<({String name, int iconCode, int color})>(
      context: context,
      builder: (_) => const _CategoryFormDialog(
        title: 'New Category',
        submitLabel: 'Add Category',
        iconOptions: _iconOptions,
        colorOptions: _colorOptions,
      ),
    );
    if (result == null) return;

    try {
      await FirebaseFirestore.instance.collection('categories').add({
        'name': result.name,
        'iconCode': result.iconCode,
        'color': result.color,
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error adding category: $e'),
            backgroundColor: c.red,
          ),
        );
      }
    }
  }

  Future<void> _editCategory(
    DocumentReference ref,
    String currentName,
    IconData currentIcon,
    Color currentColor,
  ) async {
    final c = AdminColors.of(context);
    final result = await showDialog<({String name, int iconCode, int color})>(
      context: context,
      builder: (_) => _CategoryFormDialog(
        title: 'Edit Category',
        submitLabel: 'Save Changes',
        initialName: currentName,
        initialIcon: currentIcon,
        initialColor: currentColor,
        iconOptions: _iconOptions,
        colorOptions: _colorOptions,
      ),
    );
    if (result == null) return;

    try {
      await ref.update({
        'name': result.name,
        'iconCode': result.iconCode,
        'color': result.color,
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating category: $e'),
            backgroundColor: c.red,
          ),
        );
      }
    }
  }

  Future<void> _confirmDelete(DocumentReference ref, String name) async {
    final c = AdminColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(
          'Delete Category?',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
        content: Text(
          'Remove "$name" from the platform categories?',
          style: TextStyle(color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: c.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm == true) {
      await ref.delete();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    final body = Scaffold(
      backgroundColor: c.bg,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addCategory,
        backgroundColor: c.primary,
        foregroundColor: c.isDark ? const Color(0xFF0B0E14) : Colors.white,
        elevation: 2,
        icon: const Icon(Icons.add_rounded),
        label: const Text(
          'New Category',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: Column(
        children: [
          if (!widget.embedded)
            HqPageHeader(
              title: 'Service Catalog',
              subtitle: 'Manage active categories synced with Customer app',
              onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
            ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('categories')
                  .snapshots(),
              builder: (context, catSnap) {
                if (!catSnap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('serviceRequests')
                      .snapshots(),
                  builder: (context, jobSnap) {
                    final Map<String, int> jobCounts = {};
                    for (final jDoc in (jobSnap.data?.docs ?? const [])) {
                      final cat =
                          ((jDoc.data() as Map<String, dynamic>)['category'] ??
                                  '')
                              .toString()
                              .trim()
                              .toLowerCase();
                      if (cat.isNotEmpty) {
                        jobCounts[cat] = (jobCounts[cat] ?? 0) + 1;
                      }
                    }

                    final docs = catSnap.data!.docs;
                    if (docs.isEmpty) {
                      return const HqEmptyState(
                        icon: Icons.category_outlined,
                        title: 'No categories added yet',
                        subtitle:
                            'Tap "New Category" below to publish your first service offering.',
                      );
                    }

                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final int cols = constraints.maxWidth >= 900
                            ? 4
                            : (constraints.maxWidth >= 600 ? 3 : 2);
                        final double textScale = MediaQuery.textScalerOf(context)
                            .scale(1.0)
                            .clamp(1.0, 1.35);
                        return GridView.builder(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 92),
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: cols,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                mainAxisExtent: 146.0 * textScale,
                              ),
                          itemCount: docs.length,
                          itemBuilder: (context, index) {
                            final doc = docs[index];
                            final data = doc.data() as Map<String, dynamic>;
                            final Color catColor = Color(
                              (data['color'] as num?)?.toInt() ?? 0xFF2196F3,
                            );
                            final int? iconCode =
                                (data['iconCode'] as num?)?.toInt();
                            final IconData catIcon =
                                (iconCode != null ? _iconMap[iconCode] : null) ??
                                Icons.home_repair_service_rounded;
                            final String name =
                                (data['name'] ?? 'Service').toString();
                            final int count =
                                jobCounts[name.trim().toLowerCase()] ?? 0;

                            return Material(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(18),
                              child: InkWell(
                                onTap: () => _editCategory(
                                  doc.reference,
                                  name,
                                  catIcon,
                                  catColor,
                                ),
                                borderRadius: BorderRadius.circular(18),
                                child: Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(color: c.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(10),
                                            decoration: BoxDecoration(
                                              color: catColor.withValues(
                                                alpha: 0.14,
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                            child: Icon(
                                              catIcon,
                                              color: catColor,
                                              size: 24,
                                            ),
                                          ),
                                          Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              InkWell(
                                                onTap: () => _editCategory(
                                                  doc.reference,
                                                  name,
                                                  catIcon,
                                                  catColor,
                                                ),
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.all(4),
                                                  child: Icon(
                                                    Icons.edit_outlined,
                                                    color: c.textMuted,
                                                    size: 17,
                                                  ),
                                                ),
                                              ),
                                              InkWell(
                                                onTap: () => _confirmDelete(
                                                  doc.reference,
                                                  name,
                                                ),
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.all(4),
                                                  child: Icon(
                                                    Icons.delete_outline_rounded,
                                                    color: c.red,
                                                    size: 18,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                      const Spacer(),
                                      Text(
                                        name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                          color: c.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '$count bookings logged',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color: c.textSecondary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );

    return body;
  }
}

class _CategoryFormDialog extends StatefulWidget {
  final String title;
  final String submitLabel;
  final String? initialName;
  final IconData? initialIcon;
  final Color? initialColor;
  final List<IconData> iconOptions;
  final List<Color> colorOptions;

  const _CategoryFormDialog({
    required this.title,
    required this.submitLabel,
    required this.iconOptions,
    required this.colorOptions,
    this.initialName,
    this.initialIcon,
    this.initialColor,
  });

  @override
  State<_CategoryFormDialog> createState() => _CategoryFormDialogState();
}

class _CategoryFormDialogState extends State<_CategoryFormDialog> {
  late final TextEditingController _controller;
  late IconData _selectedIcon;
  late Color _selectedColor;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName ?? '');
    _selectedIcon = widget.initialIcon ?? widget.iconOptions.first;
    _selectedColor = widget.initialColor ?? widget.colorOptions.first;
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return AlertDialog(
      backgroundColor: c.surface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Text(
        widget.title,
        style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              style: TextStyle(color: c.textPrimary),
              decoration: InputDecoration(
                labelText: 'Service Name',
                filled: true,
                fillColor: c.surfaceElevated,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Pick Icon',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.iconOptions.map((icon) {
                final isChosen = icon.codePoint == _selectedIcon.codePoint;
                return GestureDetector(
                  onTap: () => setState(() => _selectedIcon = icon),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: isChosen
                          ? _selectedColor.withValues(alpha: 0.2)
                          : c.surfaceElevated,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isChosen ? _selectedColor : c.border,
                        width: 1.5,
                      ),
                    ),
                    child: Icon(
                      icon,
                      size: 20,
                      color: isChosen ? _selectedColor : c.textSecondary,
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            Text(
              'Pick Accent Color',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: c.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: widget.colorOptions.map((color) {
                final isChosen = color.toARGB32() == _selectedColor.toARGB32();
                return GestureDetector(
                  onTap: () => setState(() => _selectedColor = color),
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: color,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: isChosen ? c.textPrimary : Colors.transparent,
                        width: 2.5,
                      ),
                    ),
                    child: isChosen
                        ? const Icon(Icons.check, color: Colors.white, size: 16)
                        : null,
                  ),
                );
              }).toList(),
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
            final name = _controller.text.trim();
            if (name.isEmpty) return;
            Navigator.pop(context, (
              name: name,
              iconCode: _selectedIcon.codePoint,
              color: _selectedColor.toARGB32(),
            ));
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: _selectedColor,
            foregroundColor: Colors.white,
          ),
          child: Text(widget.submitLabel),
        ),
      ],
    );
  }
}

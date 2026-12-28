import 'package:flutter/material.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';

class SkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
  });

  @override
  State<SkeletonBox> createState() => _SkeletonBoxState();
}

class _SkeletonBoxState extends State<SkeletonBox>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final alpha = 0.45 + (_controller.value * 0.45);
          return Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: c.surfaceElevated.withValues(alpha: alpha),
              borderRadius: widget.borderRadius,
            ),
          );
        },
      ),
    );
  }
}

class AdminDashboardSkeleton extends StatelessWidget {
  const AdminDashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 60, 16, 24),
      children: const [
        SkeletonBox(height: 54),
        SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: SkeletonBox(
                height: 136,
                borderRadius: BorderRadius.all(Radius.circular(22)),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: SkeletonBox(
                height: 136,
                borderRadius: BorderRadius.all(Radius.circular(22)),
              ),
            ),
          ],
        ),
        SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: SkeletonBox(
                height: 136,
                borderRadius: BorderRadius.all(Radius.circular(22)),
              ),
            ),
            SizedBox(width: 12),
            Expanded(
              child: SkeletonBox(
                height: 136,
                borderRadius: BorderRadius.all(Radius.circular(22)),
              ),
            ),
          ],
        ),
        SizedBox(height: 18),
        SkeletonBox(
          height: 240,
          borderRadius: BorderRadius.all(Radius.circular(22)),
        ),
      ],
    );
  }
}

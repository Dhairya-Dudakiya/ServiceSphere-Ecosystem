import 'package:flutter/material.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';

class SkeletonBox extends StatefulWidget {
  final double? width;
  final double height;
  final BorderRadius borderRadius;

  const SkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = const BorderRadius.all(Radius.circular(10)),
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
    final c = AgentColors.of(context);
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

class JobSkeletonCard extends StatelessWidget {
  const JobSkeletonCard({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SkeletonBox(
                width: 44,
                height: 44,
                borderRadius: BorderRadius.all(Radius.circular(12)),
              ),
              SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonBox(width: 84, height: 14),
                    SizedBox(height: 8),
                    SkeletonBox(width: 160, height: 12),
                  ],
                ),
              ),
              SkeletonBox(
                width: 68,
                height: 24,
                borderRadius: BorderRadius.all(Radius.circular(8)),
              ),
            ],
          ),
          SizedBox(height: 14),
          SkeletonBox(height: 12),
        ],
      ),
    );
  }
}

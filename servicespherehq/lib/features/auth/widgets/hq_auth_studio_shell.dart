import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';

/// Animated Royal-Indigo Studio backdrop and elevated command-card shell for
/// ServiceSphere HQ Founder authentication screens.
class HqAuthStudioShell extends StatefulWidget {
  final String title;
  final String subtitle;
  final String badgeLabel;
  final Widget child;
  final Widget? footer;

  const HqAuthStudioShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.child,
    this.badgeLabel = 'FOUNDER ACCESS',
    this.footer,
  });

  @override
  State<HqAuthStudioShell> createState() => _HqAuthStudioShellState();
}

class _HqAuthStudioShellState extends State<HqAuthStudioShell>
    with TickerProviderStateMixin {
  late final AnimationController _ambientController;
  late final AnimationController _entranceController;
  late final Animation<double> _fadeIn;
  late final Animation<Offset> _slideUp;

  @override
  void initState() {
    super.initState();
    _ambientController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat(reverse: true);

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _fadeIn = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOut,
    );
    _slideUp = Tween<Offset>(
      begin: const Offset(0, 0.05),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: Curves.easeOutCubic,
      ),
    );
    _entranceController.forward();
  }

  @override
  void dispose() {
    _ambientController.dispose();
    _entranceController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return Scaffold(
      backgroundColor: c.bg,
      body: Stack(
        children: [
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 360,
            child: AnimatedBuilder(
              animation: _ambientController,
              builder: (context, _) => CustomPaint(
                painter: _HqAmbientHeaderPainter(
                  progress: _ambientController.value,
                  isDark: c.isDark,
                ),
              ),
            ),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 20,
                  vertical: 28,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: FadeTransition(
                    opacity: _fadeIn,
                    child: SlideTransition(
                      position: _slideUp,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeaderIdentity(c),
                          const SizedBox(height: 22),
                          Container(
                            padding: const EdgeInsets.all(24),
                            decoration: BoxDecoration(
                              color: c.surface,
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(color: c.borderStrong),
                              boxShadow: [
                                BoxShadow(
                                  color: const Color(
                                    0xFF1E1B4B,
                                  ).withValues(alpha: c.isDark ? 0.35 : 0.12),
                                  blurRadius: 34,
                                  offset: const Offset(0, 16),
                                ),
                              ],
                            ),
                            child: widget.child,
                          ),
                          if (widget.footer != null) ...[
                            const SizedBox(height: 18),
                            widget.footer!,
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderIdentity(AdminColors c) {
    return Column(
      children: [
        Container(
          width: 72,
          height: 72,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              colors: [Color(0xFF312E81), Color(0xFF2563EB)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.22),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF4F46E5).withValues(alpha: 0.38),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Image.asset(
            'lib/assets/images/logo.png',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) => const Center(
              child: Icon(
                Icons.admin_panel_settings_rounded,
                color: Colors.white,
                size: 36,
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 6,
          children: [
            HqStatusBadge(
              label: widget.badgeLabel,
              color: c.indigo,
              icon: Icons.verified_user_rounded,
              compact: true,
            ),
            HqStatusBadge(
              label: 'SINGLE-OPERATOR',
              color: c.teal,
              icon: Icons.lock_outline_rounded,
              compact: true,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          widget.title,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 27,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.6,
            color: c.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          widget.subtitle,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            height: 1.4,
            color: c.textSecondary,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _HqAmbientHeaderPainter extends CustomPainter {
  final double progress;
  final bool isDark;

  const _HqAmbientHeaderPainter({
    required this.progress,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bgShader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: isDark
          ? const [
              Color(0xFF131836),
              Color(0xFF0E1325),
              Color(0x000B0E14),
            ]
          : const [
              Color(0xFFE0E7FF),
              Color(0xFFEEF2FF),
              Color(0x00F6F8FC),
            ],
      stops: const [0.0, 0.56, 1.0],
    ).createShader(rect);
    canvas.drawRect(rect, Paint()..shader = bgShader);

    final angle = progress * math.pi;
    final primaryOrbCenter = Offset(
      size.width * (0.24 + 0.08 * math.sin(angle)),
      size.height * 0.28,
    );
    final secondaryOrbCenter = Offset(
      size.width * (0.78 - 0.07 * math.cos(angle)),
      size.height * 0.22,
    );

    canvas.drawCircle(
      primaryOrbCenter,
      130,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF6366F1).withValues(alpha: isDark ? 0.26 : 0.22),
            Colors.transparent,
          ],
        ).createShader(Rect.fromCircle(center: primaryOrbCenter, radius: 130)),
    );

    canvas.drawCircle(
      secondaryOrbCenter,
      115,
      Paint()
        ..shader = RadialGradient(
          colors: [
            const Color(0xFF14B8A6).withValues(alpha: isDark ? 0.18 : 0.16),
            Colors.transparent,
          ],
        ).createShader(
          Rect.fromCircle(center: secondaryOrbCenter, radius: 115),
        ),
    );
  }

  @override
  bool shouldRepaint(covariant _HqAmbientHeaderPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.isDark != isDark;
}

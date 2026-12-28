import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:servicesphere/core/theme/app_theme.dart';

/// Shared animated Studio header, glowing brand emblem, and staggered card
/// container for Customer Login and Signup flows.
class CustomerAuthShell extends StatefulWidget {
  final String title;
  final String subtitle;
  final bool isSignupTab;
  final VoidCallback onSwitchMode;
  final Widget? backButton;
  final Widget child;

  const CustomerAuthShell({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isSignupTab,
    required this.onSwitchMode,
    required this.child,
    this.backButton,
  });

  @override
  State<CustomerAuthShell> createState() => _CustomerAuthShellState();
}

class _CustomerAuthShellState extends State<CustomerAuthShell>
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
      duration: const Duration(seconds: 7),
    )..repeat(reverse: true);

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
    );
    _fadeIn = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOut,
    );
    _slideUp = Tween<Offset>(
      begin: const Offset(0, 0.06),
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
    final c = ServiceSphereColors.of(context);

    return Scaffold(
      backgroundColor: c.bg,
      body: Stack(
        children: [
          // Animated atmospheric Studio header backdrop
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 330,
            child: AnimatedBuilder(
              animation: _ambientController,
              builder: (context, _) {
                final t = _ambientController.value;
                return CustomPaint(
                  painter: _AmbientStudioHeaderPainter(
                    progress: t,
                    isDark: c.isDark,
                  ),
                );
              },
            ),
          ),

          SafeArea(
            child: Column(
              children: [
                if (widget.backButton != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(left: 12, top: 6),
                      child: widget.backButton!,
                    ),
                  )
                else
                  const SizedBox(height: 10),
                Expanded(
                  child: Center(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 28),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 440),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // Hero brand emblem
                            Center(
                              child: Hero(
                                tag: 'customer-auth-brand',
                                child: Container(
                                  width: 82,
                                  height: 82,
                                  padding: const EdgeInsets.all(4),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(24),
                                    color: Colors.white.withValues(alpha: 0.14),
                                    border: Border.all(
                                      color: Colors.white.withValues(alpha: 0.3),
                                      width: 1.4,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF0B1220)
                                            .withValues(alpha: 0.35),
                                        blurRadius: 24,
                                        offset: const Offset(0, 12),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(20),
                                    child: Image.asset(
                                      'lib/assets/images/logo.png',
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, __, ___) => const Icon(
                                        Icons.home_repair_service_rounded,
                                        color: Colors.white,
                                        size: 38,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              widget.title,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -0.6,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              widget.subtitle,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: Colors.white.withValues(alpha: 0.82),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const SizedBox(height: 14),
                            // Trust badges row
                            Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: const [
                                _HeroBadge(
                                  icon: Icons.verified_rounded,
                                  label: 'Verified Pros',
                                ),
                                _HeroBadge(
                                  icon: Icons.request_quote_rounded,
                                  label: 'Live Quotes',
                                ),
                                _HeroBadge(
                                  icon: Icons.lock_clock_rounded,
                                  label: 'OTP Safe',
                                ),
                              ],
                            ),
                            const SizedBox(height: 22),

                            // Animated card container
                            FadeTransition(
                              opacity: _fadeIn,
                              child: SlideTransition(
                                position: _slideUp,
                                child: Container(
                                  padding: const EdgeInsets.all(22),
                                  decoration: BoxDecoration(
                                    color: c.surface,
                                    borderRadius: BorderRadius.circular(24),
                                    border: Border.all(color: c.border),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withValues(
                                          alpha: c.isDark ? 0.45 : 0.08,
                                        ),
                                        blurRadius: 28,
                                        offset: const Offset(0, 12),
                                      ),
                                    ],
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      _AuthModeSegmentedPill(
                                        isSignup: widget.isSignupTab,
                                        onSwitch: widget.onSwitchMode,
                                      ),
                                      const SizedBox(height: 22),
                                      widget.child,
                                    ],
                                  ),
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
          ),
        ],
      ),
    );
  }
}

class _HeroBadge extends StatelessWidget {
  final IconData icon;
  final String label;

  const _HeroBadge({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: const Color(0xFF2DD4BF)),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _AuthModeSegmentedPill extends StatelessWidget {
  final bool isSignup;
  final VoidCallback onSwitch;

  const _AuthModeSegmentedPill({
    required this.isSignup,
    required this.onSwitch,
  });

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: c.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: _SegmentButton(
              label: 'Sign In',
              active: !isSignup,
              accent: c.primary,
              onTap: isSignup ? onSwitch : null,
            ),
          ),
          Expanded(
            child: _SegmentButton(
              label: 'Create Account',
              active: isSignup,
              accent: c.primary,
              onTap: isSignup ? null : onSwitch,
            ),
          ),
        ],
      ),
    );
  }
}

class _SegmentButton extends StatelessWidget {
  final String label;
  final bool active;
  final Color accent;
  final VoidCallback? onTap;

  const _SegmentButton({
    required this.label,
    required this.active,
    required this.accent,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: active ? c.surface : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: active
              ? [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: c.isDark ? 0.25 : 0.06,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ]
              : null,
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active
                ? (c.isDark ? Colors.white : accent)
                : c.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _AmbientStudioHeaderPainter extends CustomPainter {
  final double progress;
  final bool isDark;

  _AmbientStudioHeaderPainter({
    required this.progress,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final bgPaint = Paint()
      ..shader = const LinearGradient(
        colors: [Color(0xFF0B1220), Color(0xFF1D3B5E), Color(0xFF2F5C8A)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(rect);

    final path = Path()
      ..lineTo(0, size.height - 46)
      ..quadraticBezierTo(
        size.width * 0.5,
        size.height + 14,
        size.width,
        size.height - 46,
      )
      ..lineTo(size.width, 0)
      ..close();

    canvas.save();
    canvas.clipPath(path);
    canvas.drawRect(rect, bgPaint);

    // Subtle drifting Studio radial orbs
    final orb1Center = Offset(
      size.width * (0.2 + 0.08 * math.sin(progress * math.pi)),
      size.height * 0.26,
    );
    final orb2Center = Offset(
      size.width * (0.82 - 0.08 * math.cos(progress * math.pi)),
      size.height * 0.52,
    );

    canvas.drawCircle(
      orb1Center,
      110,
      Paint()
        ..color = const Color(0xFF2DD4BF).withValues(alpha: 0.14)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 48),
    );
    canvas.drawCircle(
      orb2Center,
      120,
      Paint()
        ..color = const Color(0xFF60A5FA).withValues(alpha: 0.16)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 52),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _AmbientStudioHeaderPainter oldDelegate) {
    return oldDelegate.progress != progress || oldDelegate.isDark != isDark;
  }
}

/// Crisp custom-drawn Google 'G' mark for the social sign-in CTA.
class GoogleMarkBadge extends StatelessWidget {
  final double size;

  const GoogleMarkBadge({super.key, this.size = 20});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _GoogleMarkPainter(),
    );
  }
}

class _GoogleMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r = size.width * 0.42;
    final stroke = size.width * 0.18;

    Paint arcPaint(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawArc(rect, -0.35, 1.45, false, arcPaint(const Color(0xFF4285F4)));
    canvas.drawArc(rect, 1.1, 1.15, false, arcPaint(const Color(0xFF34A853)));
    canvas.drawArc(rect, 2.25, 0.9, false, arcPaint(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, 3.15, 1.9, false, arcPaint(const Color(0xFFEA4335)));

    canvas.drawLine(
      Offset(c.dx, c.dy),
      Offset(c.dx + r + stroke * 0.35, c.dy),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.butt,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Shows password strength live on Signup screens.
class PasswordStrengthBar extends StatelessWidget {
  final String password;

  const PasswordStrengthBar({super.key, required this.password});

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);
    if (password.isEmpty) return const SizedBox.shrink();

    int score = 0;
    if (password.length >= 6) score++;
    if (password.length >= 8 && RegExp(r'[0-9]').hasMatch(password)) score++;
    if (RegExp(r'[A-Z]').hasMatch(password) ||
        RegExp(r'[!@#\$%^&*(),.?":{}|<>]').hasMatch(password)) {
      score++;
    }

    final (label, color, fill) = switch (score) {
      <= 1 => ('Weak · Add 6+ chars & numbers', c.amber, 0.34),
      2 => ('Good password', c.accentBlue, 0.68),
      _ => ('Strong password', c.emerald, 1.0),
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: fill,
            minHeight: 5,
            backgroundColor: c.surfaceElevated,
            valueColor: AlwaysStoppedAnimation<Color>(color),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ],
    );
  }
}

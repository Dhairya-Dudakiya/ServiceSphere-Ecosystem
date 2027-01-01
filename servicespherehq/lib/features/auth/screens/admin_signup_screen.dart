import 'package:flutter/material.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/features/auth/screens/admin_login_screen.dart';
import 'package:servicespherehq/features/auth/widgets/hq_auth_studio_shell.dart';

/// Public Admin registration is disabled; HQ is restricted strictly to Founder.
class AdminSignupScreen extends StatelessWidget {
  const AdminSignupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return HqAuthStudioShell(
      title: 'Access Restricted',
      subtitle:
          'ServiceSphere HQ is locked to the authorized Founder account. Public registration is disabled.',
      badgeLabel: 'INVITE ONLY',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: c.amber.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.amber.withValues(alpha: 0.3)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_rounded, color: c.amber, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Only the registered Founder credentials can open HQ treasury, partner KYC, and live wallet controls.',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 13,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 50,
            child: ElevatedButton.icon(
              onPressed: () {
                Navigator.of(context).pushReplacement(
                  MaterialPageRoute(builder: (_) => const AdminLoginScreen()),
                );
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              label: const Text(
                'Return to Founder Login',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

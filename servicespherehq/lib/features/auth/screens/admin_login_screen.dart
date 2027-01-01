import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:servicespherehq/core/config/hq_access_config.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/features/auth/widgets/hq_auth_studio_shell.dart';

/// Founder-only Studio login screen for ServiceSphere HQ.
///
/// Validates both the authorized Founder email and the static SHA-256
/// passcode before establishing an authenticated Firebase session.
class AdminLoginScreen extends StatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  State<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends State<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController(
    text: HqAccessConfig.founderEmail,
  );
  final _passwordCtrl = TextEditingController();

  bool _obscurePassword = true;
  bool _isLoading = false;
  String? _inlineError;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _inlineError = null);

    if (!_formKey.currentState!.validate()) return;

    final normalizedEmail = HqAccessConfig.normalizeEmail(_emailCtrl.text);
    final rawPassword = _passwordCtrl.text;

    if (!HqAccessConfig.isAuthorizedFounderEmail(normalizedEmail)) {
      _showAuthError(
        'Access restricted to Founder (${HqAccessConfig.founderEmail}).',
      );
      return;
    }

    if (!HqAccessConfig.verifyFounderPasscode(rawPassword)) {
      _showAuthError('Incorrect Founder password. Access denied.');
      return;
    }

    setState(() => _isLoading = true);
    try {
      UserCredential cred;
      try {
        cred = await FirebaseAuth.instance.signInWithEmailAndPassword(
          email: HqAccessConfig.founderEmail,
          password: rawPassword,
        );
      } on FirebaseAuthException catch (e) {
        if (e.code == 'user-not-found') {
          cred = await FirebaseAuth.instance.createUserWithEmailAndPassword(
            email: HqAccessConfig.founderEmail,
            password: rawPassword,
          );
        } else if (e.code == 'wrong-password' ||
            e.code == 'invalid-credential') {
          throw Exception(
            'Founder passcode matched, but Firebase Auth rejected the existing credentials for ${HqAccessConfig.founderEmail}. Update/link Email & Password in Firebase Console Authentication if this email previously used Google Sign-In.',
          );
        } else {
          rethrow;
        }
      }

      final user = cred.user;
      if (user == null ||
          !HqAccessConfig.isAuthorizedFounderEmail(user.email)) {
        await FirebaseAuth.instance.signOut();
        throw Exception('Authenticated session is not an authorized Founder.');
      }

      // Ensure HQ admin metadata stays synced without overwriting customer/partner fields if any.
      try {
        await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
          'email': HqAccessConfig.founderEmail,
          'name': HqAccessConfig.founderDisplayName,
          'role': 'admin',
          'isFounder': true,
          'lastHqLoginAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Founder role sync note: $e');
      }

      if (mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on FirebaseAuthException catch (e) {
      _showAuthError(e.message ?? 'Authentication failed (${e.code}).');
    } catch (e) {
      _showAuthError(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showAuthError(String message) {
    setState(() => _inlineError = message);
    if (!mounted) return;
    final c = AdminColors.of(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: c.red,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return HqAuthStudioShell(
      title: 'ServiceSphere HQ',
      subtitle:
          'Founder command deck for partner KYC, live dispatch oversight, and Razorpay wallet treasury.',
      footer: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.shield_outlined, size: 15, color: c.textMuted),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              'Public signup disabled • Founder credentials required',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: c.textMuted,
              ),
            ),
          ),
        ],
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 10,
              runSpacing: 8,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Operator Sign In',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      HqAccessConfig.founderRoleLabel,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
                ActionChip(
                  avatar: Icon(
                    Icons.person_pin_rounded,
                    size: 16,
                    color: c.indigo,
                  ),
                  label: Text(
                    'Use Founder ID',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: c.indigo,
                    ),
                  ),
                  backgroundColor: c.indigo.withValues(alpha: 0.12),
                  side: BorderSide(color: c.indigo.withValues(alpha: 0.3)),
                  onPressed: () {
                    setState(() {
                      _emailCtrl.text = HqAccessConfig.founderEmail;
                      _inlineError = null;
                    });
                  },
                ),
              ],
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              textInputAction: TextInputAction.next,
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: 'Founder Email',
                hintText: HqAccessConfig.founderEmail,
                prefixIcon: Icon(
                  Icons.alternate_email_rounded,
                  color: c.accentBlue,
                ),
              ),
              validator: (val) {
                final clean = HqAccessConfig.normalizeEmail(val);
                if (clean.isEmpty) return 'Enter your Founder email';
                if (!HqAccessConfig.isAuthorizedFounderEmail(clean)) {
                  return 'Only authorized Founder email is allowed';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _passwordCtrl,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              onFieldSubmitted: (_) => _isLoading ? null : _login(),
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w600,
              ),
              decoration: InputDecoration(
                labelText: 'Static HQ Password',
                hintText: 'Enter Founder password',
                prefixIcon: Icon(
                  Icons.vpn_key_outlined,
                  color: c.indigo,
                ),
                suffixIcon: IconButton(
                  tooltip: _obscurePassword ? 'Show password' : 'Hide password',
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    color: c.textSecondary,
                  ),
                ),
              ),
              validator: (val) {
                if ((val ?? '').isEmpty) return 'Enter your Founder password';
                return null;
              },
            ),
            if (_inlineError != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: c.red.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: c.red.withValues(alpha: 0.35)),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.gpp_bad_rounded, color: c.red, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _inlineError!,
                        style: TextStyle(
                          color: c.red,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            SizedBox(
              height: 52,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _login,
                style: ElevatedButton.styleFrom(
                  backgroundColor: c.accentBlue,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                icon: _isLoading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.2,
                        ),
                      )
                    : const Icon(Icons.lock_open_rounded, size: 20),
                label: Text(
                  _isLoading ? 'Verifying Session...' : 'Enter Command Center',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

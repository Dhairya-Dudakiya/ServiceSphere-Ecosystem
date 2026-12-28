import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';
import 'package:servicesphereagent/core/widgets/shimmer_box.dart';
import 'package:servicesphereagent/features/auth/screens/agent_profile_setup_screen.dart';
import 'package:servicesphereagent/features/auth/services/auth_services.dart';
import 'package:servicesphereagent/features/notification/agent_notification_screen.dart';
import 'package:servicesphereagent/features/wallet/screens/wallet_screen.dart';
import '../../auth/screens/agent_login_screen.dart';

import 'edit_profile_screen.dart';
import 'verification_screen.dart';
import 'bank_details_screen.dart';
import 'my_reviews_screen.dart';

class AgentProfileScreen extends StatelessWidget {
  const AgentProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    await AgentAuthService().signOut();
    if (context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AgentLoginScreen()),
        (route) => false,
      );
    }
  }

  double _calculateCompletion(Map<String, dynamic> data) {
    const int totalFields = 5;
    int filledFields = 0;

    if ((data['name'] ?? '').toString().isNotEmpty) filledFields++;
    if ((data['email'] ?? '').toString().isNotEmpty) filledFields++;
    if ((data['phone'] ?? '').toString().isNotEmpty) filledFields++;
    if ((data['category'] ?? '').toString().isNotEmpty) filledFields++;
    if (data['isVerified'] == true) filledFields++;

    return filledFields / totalFields;
  }

  @override
  Widget build(BuildContext context) {
    final User? user = FirebaseAuth.instance.currentUser;
    final c = AgentColors.of(context);

    if (user == null) {
      return Center(
        child: Text('Not Logged In', style: TextStyle(color: c.textPrimary)),
      );
    }

    return Scaffold(
      backgroundColor: c.bg,
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('agents')
            .doc(user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 60, 16, 20),
              children: const [
                SkeletonBox(
                  height: 180,
                  borderRadius: BorderRadius.all(Radius.circular(20)),
                ),
                SizedBox(height: 16),
                JobSkeletonCard(),
                JobSkeletonCard(),
              ],
            );
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(
              child: Text(
                'Profile not found',
                style: TextStyle(color: c.textPrimary),
              ),
            );
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final String name = (data['name'] ?? 'Partner').toString();
          final String email = (data['email'] ?? user.email ?? '').toString();
          final String rawCategory = (data['category'] ?? '').toString().trim();
          final String category =
              rawCategory.isNotEmpty ? rawCategory : 'Skill not set';
          final bool isVerified = data['isVerified'] ?? false;
          final double rating = (data['rating'] ?? 0).toDouble();
          final int jobsCompleted =
              ((data['completedJobs'] ?? data['jobsCompleted'] ?? 0) as num)
                  .toInt();

          final profileStatus = PartnerProfileStatus.fromMap(data);
          final double completion = _calculateCompletion(data);
          final int completionPercent = (completion * 100).toInt();

          return CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              SliverAppBar(
                automaticallyImplyLeading: false,
                expandedHeight: 246,
                pinned: true,
                backgroundColor: c.surface,
                elevation: 0,
                surfaceTintColor: Colors.transparent,
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    padding: const EdgeInsets.only(top: 54, bottom: 18),
                    decoration: BoxDecoration(
                      color: c.surface,
                      border: Border(bottom: BorderSide(color: c.border)),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        GestureDetector(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const EditProfileScreen(),
                            ),
                          ),
                          child: Stack(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: c.primary.withValues(alpha: 0.3),
                                    width: 2,
                                  ),
                                ),
                                child: CircleAvatar(
                                  radius: 40,
                                  backgroundColor:
                                      c.primary.withValues(alpha: 0.14),
                                  child: Text(
                                    name.isNotEmpty
                                        ? name[0].toUpperCase()
                                        : 'A',
                                    style: TextStyle(
                                      fontSize: 32,
                                      color: c.primary,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ),
                              Positioned(
                                bottom: 0,
                                right: 0,
                                child: Container(
                                  padding: const EdgeInsets.all(7),
                                  decoration: BoxDecoration(
                                    color: c.primary,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: c.surface,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.edit_rounded,
                                    size: 13,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w800,
                                  color: c.textPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.verified_rounded,
                              size: 19,
                              color: isVerified ? c.accentBlue : c.textMuted,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '$category · $email',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                  child: Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Profile Strength',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: c.textPrimary,
                              ),
                            ),
                            Text(
                              '$completionPercent%',
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14.5,
                                color: _getProgressColor(c, completion),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: completion,
                            minHeight: 8,
                            backgroundColor: c.surfaceElevated,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              _getProgressColor(c, completion),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          profileStatus.hasPendingDetails
                              ? 'Remaining: ${profileStatus.remainingItems.join(', ')}'
                              : completion < 1.0
                                  ? 'Complete your profile & KYC to unlock instant trust.'
                                  : 'Your partner profile is 100% verified.',
                          style: TextStyle(
                            color: profileStatus.hasPendingDetails
                                ? c.amber
                                : (completion < 1.0
                                    ? c.textSecondary
                                    : c.primary),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (profileStatus.hasPendingDetails) ...[
                          const SizedBox(height: 10),
                          TextButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AgentProfileSetupScreen(
                                  isPostSkipEdit: true,
                                ),
                              ),
                            ),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.zero,
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            icon: Icon(
                              Icons.edit_note_rounded,
                              size: 17,
                              color: c.primary,
                            ),
                            label: Text(
                              'Fill Missing Details',
                              style: TextStyle(
                                color: c.primary,
                                fontWeight: FontWeight.w800,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildStatItem(
                          c,
                          'Rating',
                          rating.toStringAsFixed(1),
                          Icons.star_rounded,
                          c.amber,
                        ),
                        _buildDivider(c),
                        _buildStatItem(
                          c,
                          'Jobs',
                          '$jobsCompleted',
                          Icons.work_rounded,
                          c.accentBlue,
                        ),
                        _buildDivider(c),
                        _buildStatItem(
                          c,
                          'KYC',
                          isVerified ? 'Verified' : 'Pending',
                          Icons.shield_rounded,
                          isVerified ? c.primary : c.amber,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Column(
                    children: [
                      _buildSectionTitle(c, 'Account & Payouts'),
                      _buildMenuTile(
                        c: c,
                        icon: Icons.account_balance_wallet_outlined,
                        title: 'Wallet & Withdrawals',
                        subtitle: 'Recharge balance & request payouts',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const WalletScreen(),
                          ),
                        ),
                      ),
                      _buildMenuTile(
                        c: c,
                        icon: Icons.person_outline_rounded,
                        title: 'Personal Information',
                        subtitle: 'Edit name, phone, skills',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const EditProfileScreen(),
                          ),
                        ),
                      ),
                      _buildMenuTile(
                        c: c,
                        icon: Icons.document_scanner_outlined,
                        title: 'Verification Center',
                        subtitle: 'Upload ID & Licenses',
                        trailing: Icon(
                          isVerified
                              ? Icons.check_circle_rounded
                              : Icons.error_rounded,
                          color: isVerified ? c.primary : c.amber,
                          size: 20,
                        ),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const VerificationScreen(),
                          ),
                        ),
                      ),
                      _buildMenuTile(
                        c: c,
                        icon: Icons.account_balance_outlined,
                        title: 'Bank & UPI Details',
                        subtitle: 'Manage saved payout destinations',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const BankDetailsScreen(),
                          ),
                        ),
                      ),
                      _buildMenuTile(
                        c: c,
                        icon: Icons.star_outline_rounded,
                        title: 'My Reviews',
                        subtitle: 'See customer feedback',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MyReviewsScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      _buildSectionTitle(c, 'Activity'),
                      _buildMenuTile(
                        c: c,
                        icon: Icons.notifications_outlined,
                        title: 'Notifications',
                        subtitle: 'Job updates & payment alerts',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AgentNotificationScreen(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: TextButton.icon(
                          onPressed: () => _logout(context),
                          icon: Icon(Icons.logout_rounded, color: c.red),
                          label: Text(
                            'Log Out',
                            style: TextStyle(
                              color: c.red,
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            backgroundColor: c.red.withValues(alpha: 0.1),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 36),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Color _getProgressColor(AgentColors c, double percent) {
    if (percent < 0.4) return c.red;
    if (percent < 0.7) return c.amber;
    if (percent < 1.0) return c.accentBlue;
    return c.primary;
  }

  Widget _buildStatItem(
    AgentColors c,
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 23),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 17.5,
            color: c.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: c.textSecondary,
            fontSize: 11.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildDivider(AgentColors c) => Container(
        height: 40,
        width: 1,
        color: c.border,
      );

  Widget _buildSectionTitle(AgentColors c, String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, left: 4, top: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title.toUpperCase(),
          style: TextStyle(
            color: c.textMuted,
            fontSize: 11.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 1.1,
          ),
        ),
      ),
    );
  }

  Widget _buildMenuTile({
    required AgentColors c,
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: c.surfaceElevated,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: c.textPrimary, size: 21),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14.5,
            color: c.textPrimary,
          ),
        ),
        subtitle: subtitle != null
            ? Text(
                subtitle,
                style: TextStyle(
                  color: c.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              )
            : null,
        trailing: trailing ??
            Icon(Icons.arrow_forward_ios_rounded, color: c.textMuted, size: 15),
      ),
    );
  }
}

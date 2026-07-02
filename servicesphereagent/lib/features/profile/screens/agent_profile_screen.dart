import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../auth/screens/agent_login_screen.dart';

import 'edit_profile_screen.dart';
import 'verification_screen.dart';
import 'bank_details_screen.dart';
import 'my_reviews_screen.dart';

class AgentProfileScreen extends StatelessWidget {
  const AgentProfileScreen({super.key});

  Future<void> _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    if (context.mounted) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const AgentLoginScreen()),
        (route) => false,
      );
    }
  }

  double _calculateCompletion(Map<String, dynamic> data) {
    int totalFields = 5;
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
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    // Dynamic Theme Colors
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF4F7FC);
    final cardColor = isDark ? const Color(0xFF2A2A2A) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final subTextColor = isDark ? Colors.grey[400] : const Color(0xFF64748B);

    if (user == null)
      return Center(
        child: Text("Not Logged In", style: TextStyle(color: textColor)),
      );

    return Scaffold(
      backgroundColor: bgColor,
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('agents')
            .doc(user.uid)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || !snapshot.data!.exists) {
            return Center(
              child: Text(
                "Profile not found",
                style: TextStyle(color: textColor),
              ),
            );
          }

          final data = snapshot.data!.data() as Map<String, dynamic>;
          final String name = data['name'] ?? 'Partner';
          final String email = data['email'] ?? user.email ?? '';
          final String category = data['category'] ?? 'General';
          final bool isVerified = data['isVerified'] ?? false;
          final double rating = (data['rating'] ?? 0).toDouble();

          final double completion = _calculateCompletion(data);
          final int completionPercent = (completion * 100).toInt();

          return CustomScrollView(
            slivers: [
              // --- 1. PREMIUM HEADER SECTION ---
              SliverAppBar(
                expandedHeight: 260,
                pinned: true,
                backgroundColor: cardColor,
                elevation: 0,
                surfaceTintColor: Colors.transparent,
                flexibleSpace: FlexibleSpaceBar(
                  background: Container(
                    padding: const EdgeInsets.only(top: 60, bottom: 20),
                    decoration: BoxDecoration(
                      color: cardColor,
                      border: Border(
                        bottom: BorderSide(
                          color: isDark ? Colors.white10 : Colors.grey.shade200,
                        ),
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Stack(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(4),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: theme.primaryColor.withOpacity(0.3),
                                  width: 2,
                                ),
                              ),
                              child: CircleAvatar(
                                radius: 42,
                                backgroundColor: theme.primaryColor.withOpacity(
                                  0.15,
                                ),
                                child: Text(
                                  name.isNotEmpty ? name[0].toUpperCase() : 'A',
                                  style: TextStyle(
                                    fontSize: 34,
                                    color: theme.primaryColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 0,
                              right: 0,
                              child: Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color: theme.primaryColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: cardColor,
                                    width: 3,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.edit_rounded,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.verified_rounded,
                              size: 20,
                              color: isVerified ? Colors.blue : Colors.grey,
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          category,
                          style: TextStyle(
                            color: textColor,
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          email,
                          style: TextStyle(
                            color: subTextColor,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // --- 2. PROFILE COMPLETION BAR ---
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.2 : 0.04),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              "Profile Strength",
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                                color: textColor,
                              ),
                            ),
                            Text(
                              "$completionPercent%",
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: _getProgressColor(completion),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: LinearProgressIndicator(
                            value: completion,
                            minHeight: 10,
                            backgroundColor: isDark
                                ? Colors.white10
                                : Colors.grey.shade100,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              _getProgressColor(completion),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          completion < 1.0
                              ? "Complete your profile to get verified faster."
                              : "Great job! Your profile is complete.",
                          style: TextStyle(
                            color: completion < 1.0
                                ? subTextColor
                                : Colors.green,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // --- 3. STATS ROW ---
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 20),
                    decoration: BoxDecoration(
                      color: cardColor,
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(isDark ? 0.2 : 0.04),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildStatItem(
                          "Rating",
                          rating.toStringAsFixed(1),
                          Icons.star_rounded,
                          Colors.orange,
                          textColor,
                          subTextColor!,
                        ),
                        _buildDivider(isDark),
                        _buildStatItem(
                          "Jobs",
                          "${data['jobsCompleted'] ?? 0}",
                          Icons.work_rounded,
                          Colors.blue,
                          textColor,
                          subTextColor,
                        ),
                        _buildDivider(isDark),
                        _buildStatItem(
                          "Status",
                          isVerified ? "Verified" : "Pending",
                          Icons.shield_rounded,
                          isVerified ? Colors.green : Colors.orange,
                          textColor,
                          subTextColor,
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // --- 4. MENU OPTIONS ---
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: [
                      _buildSectionTitle("Account Settings", subTextColor),
                      _buildMenuTile(
                        icon: Icons.person_outline_rounded,
                        title: "Personal Information",
                        subtitle: "Edit name, phone, address",
                        isDark: isDark,
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const EditProfileScreen(),
                          ),
                        ),
                      ),
                      _buildMenuTile(
                        icon: Icons.document_scanner_outlined,
                        title: "Verification Center",
                        subtitle: "Upload ID & Licenses",
                        isDark: isDark,
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        trailing: Icon(
                          isVerified
                              ? Icons.check_circle_rounded
                              : Icons.error_rounded,
                          color: isVerified ? Colors.green : Colors.orange,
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
                        icon: Icons.account_balance_wallet_outlined,
                        title: "Bank Details",
                        subtitle: "Manage payout methods",
                        isDark: isDark,
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const BankDetailsScreen(),
                          ),
                        ),
                      ),
                      _buildMenuTile(
                        icon: Icons.star_outline_rounded,
                        title: "My Reviews",
                        subtitle: "See customer feedback",
                        isDark: isDark,
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const MyReviewsScreen(),
                          ),
                        ),
                      ),

                      const SizedBox(height: 24),
                      _buildSectionTitle("System", subTextColor),
                      _buildMenuTile(
                        icon: Icons.notifications_outlined,
                        title: "Notifications",
                        isDark: isDark,
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        onTap: () {},
                      ),
                      _buildMenuTile(
                        icon: Icons.help_outline_rounded,
                        title: "Help & Support",
                        isDark: isDark,
                        cardColor: cardColor,
                        textColor: textColor,
                        subTextColor: subTextColor,
                        onTap: () {},
                      ),

                      const SizedBox(height: 30),
                      SizedBox(
                        width: double.infinity,
                        height: 56,
                        child: TextButton.icon(
                          onPressed: () => _logout(context),
                          icon: const Icon(
                            Icons.logout_rounded,
                            color: Colors.redAccent,
                          ),
                          label: const Text(
                            "Log Out",
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.redAccent.withOpacity(0.1),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 40),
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

  Color _getProgressColor(double percent) {
    if (percent < 0.4) return Colors.redAccent;
    if (percent < 0.7) return Colors.orangeAccent;
    if (percent < 1.0) return Colors.blueAccent;
    return Colors.green;
  }

  Widget _buildStatItem(
    String label,
    String value,
    IconData icon,
    Color color,
    Color textColor,
    Color subTextColor,
  ) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: textColor,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            color: subTextColor,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildDivider(bool isDark) => Container(
    height: 40,
    width: 1,
    color: isDark ? Colors.white10 : Colors.grey.shade200,
  );

  Widget _buildSectionTitle(String title, Color subTextColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, left: 4, top: 8),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          title.toUpperCase(),
          style: TextStyle(
            color: subTextColor,
            fontSize: 12,
            fontWeight: FontWeight.bold,
            letterSpacing: 1.2,
          ),
        ),
      ),
    );
  }

  Widget _buildMenuTile({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    required VoidCallback onTap,
    required bool isDark,
    required Color cardColor,
    required Color textColor,
    required Color subTextColor,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.1 : 0.02),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        onTap: onTap,
        leading: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: textColor, size: 22),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: textColor,
          ),
        ),
        subtitle: subtitle != null
            ? Text(
                subtitle,
                style: TextStyle(
                  color: subTextColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              )
            : null,
        trailing:
            trailing ??
            Icon(
              Icons.arrow_forward_ios_rounded,
              color: subTextColor,
              size: 16,
            ),
      ),
    );
  }
}

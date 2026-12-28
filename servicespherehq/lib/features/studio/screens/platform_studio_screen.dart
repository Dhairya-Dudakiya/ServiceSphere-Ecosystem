import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';
import 'package:servicespherehq/features/categories/screens/categories_screen.dart';
import 'package:servicespherehq/features/dashboard/screens/executive_overview_tab.dart';
import 'package:servicespherehq/features/dashboard/screens/promotions_screen.dart';

class PlatformStudioScreen extends StatefulWidget {
  final int initialSubTab;
  final HqNavigateCallback onNavigate;
  final VoidCallback onLogout;

  const PlatformStudioScreen({
    super.key,
    this.initialSubTab = 0,
    required this.onNavigate,
    required this.onLogout,
  });

  @override
  State<PlatformStudioScreen> createState() => _PlatformStudioScreenState();
}

class _PlatformStudioScreenState extends State<PlatformStudioScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: widget.initialSubTab.clamp(0, 2),
    );
  }

  @override
  void didUpdateWidget(covariant PlatformStudioScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSubTab != widget.initialSubTab) {
      final target = widget.initialSubTab.clamp(0, 2);
      if (_tabController.index != target) {
        _tabController.animateTo(target);
      }
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return Scaffold(
      backgroundColor: c.bg,
      body: Column(
        children: [
          HqPageHeader(
            title: 'Platform Studio',
            subtitle: 'Catalog, live promotions & executive controls',
            bottom: TabBar(
              controller: _tabController,
              labelColor: c.primary,
              unselectedLabelColor: c.textSecondary,
              indicatorColor: c.primary,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
              ),
              tabs: const [
                Tab(text: 'Categories'),
                Tab(text: 'Promotions'),
                Tab(text: 'HQ Admin'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                const CategoriesScreen(embedded: true),
                const PromotionsScreen(embedded: true),
                _HqControlPanel(
                  onNavigate: widget.onNavigate,
                  onLogout: widget.onLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HqControlPanel extends StatelessWidget {
  final HqNavigateCallback onNavigate;
  final VoidCallback onLogout;

  const _HqControlPanel({
    required this.onNavigate,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final User? admin = FirebaseAuth.instance.currentUser;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  'lib/assets/images/logo.png',
                  width: 52,
                  height: 52,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      admin?.displayName?.isNotEmpty == true
                          ? admin!.displayName!
                          : 'ServiceSphere Owner HQ',
                      style: TextStyle(
                        color: c.textPrimary,
                        fontSize: 16.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      admin?.email ?? 'Authenticated Admin Session',
                      style: TextStyle(color: c.textSecondary, fontSize: 12.5),
                    ),
                    const SizedBox(height: 6),
                    HqStatusBadge(
                      label: 'ROLE: ADMIN VERIFIED',
                      color: c.emerald,
                      compact: true,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        HqSectionTitle(title: 'Quick Workspace Jumps', accent: c.indigo),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: c.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.border),
          ),
          child: Column(
            children: [
              _JumpTile(
                icon: Icons.bolt_rounded,
                color: c.accentBlue,
                title: 'Live Active Bookings',
                subtitle: 'Inspect, release, complete, or force cancel jobs',
                onTap: () => onNavigate(1, subTab: 0),
              ),
              Divider(height: 1, color: c.border),
              _JumpTile(
                icon: Icons.verified_user_rounded,
                color: c.amber,
                title: 'KYC Verification Queue',
                subtitle: 'Approve or reject incoming partner documents',
                onTap: () => onNavigate(2, subTab: 1),
              ),
              Divider(height: 1, color: c.border),
              _JumpTile(
                icon: Icons.people_alt_rounded,
                color: c.teal,
                title: 'Customers Directory',
                subtitle: 'Inspect customer lifetime spend & booking history',
                onTap: () => onNavigate(2, subTab: 2),
              ),
              Divider(height: 1, color: c.border),
              _JumpTile(
                icon: Icons.receipt_long_rounded,
                color: c.emerald,
                title: 'Wallet Audit Ledger',
                subtitle: 'Review all recharges, payouts, & admin credits',
                onTap: () => onNavigate(3, subTab: 3),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('categories').snapshots(),
          builder: (context, catSnap) {
            final count = catSnap.data?.docs.length ?? 0;
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: c.surface,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: c.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.cloud_done_rounded, color: c.emerald),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Firestore Connected',
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '$count active service categories synced live',
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 50,
          child: OutlinedButton.icon(
            onPressed: onLogout,
            style: OutlinedButton.styleFrom(
              foregroundColor: c.red,
              side: BorderSide(color: c.red),
            ),
            icon: const Icon(Icons.logout_rounded),
            label: const Text(
              'Sign Out of ServiceSphere HQ',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ],
    );
  }
}

class _JumpTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _JumpTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    return ListTile(
      onTap: onTap,
      leading: Container(
        padding: const EdgeInsets.all(9),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: c.textPrimary,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: TextStyle(color: c.textSecondary, fontSize: 12),
      ),
      trailing: Icon(Icons.chevron_right_rounded, color: c.textMuted),
    );
  }
}

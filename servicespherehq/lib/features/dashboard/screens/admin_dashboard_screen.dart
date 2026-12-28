import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/features/auth/screens/admin_login_screen.dart';
import 'package:servicespherehq/features/dashboard/screens/executive_overview_tab.dart';
import 'package:servicespherehq/features/finance/screens/finance_hub_screen.dart';
import 'package:servicespherehq/features/job/screens/jobs_hub_screen.dart';
import 'package:servicespherehq/features/network/screens/network_hub_screen.dart';
import 'package:servicespherehq/features/studio/screens/platform_studio_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _mainTab = 0;
  int _jobsSubTab = 0;
  int _networkSubTab = 0;
  int _financeSubTab = 0;
  int _studioSubTab = 0;

  void _navigateToTab(int mainTab, {int subTab = 0}) {
    HapticFeedback.selectionClick();
    setState(() {
      _mainTab = mainTab.clamp(0, 4);
      if (_mainTab == 1) _jobsSubTab = subTab;
      if (_mainTab == 2) _networkSubTab = subTab;
      if (_mainTab == 3) _financeSubTab = subTab;
      if (_mainTab == 4) _studioSubTab = subTab;
    });
  }

  Future<void> _logout() async {
    final c = AdminColors.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text(
          'Sign Out?',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
        content: Text(
          'Sign out of ServiceSphere HQ Admin Console?',
          style: TextStyle(color: c.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Stay'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: c.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sign Out'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const AdminLoginScreen()),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final bool isWide = MediaQuery.of(context).size.width >= 840;

    return PopScope(
      canPop: _mainTab == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _mainTab != 0) {
          setState(() => _mainTab = 0);
        }
      },
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('agents')
            .where('verificationSubmitted', isEqualTo: true)
            .where('isVerified', isEqualTo: false)
            .snapshots(),
        builder: (context, kycSnap) {
          final int pendingKyc = kycSnap.data?.docs.length ?? 0;

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('withdrawals')
                .where('status', isEqualTo: 'pending')
                .snapshots(),
            builder: (context, payoutSnap) {
              final int pendingPayouts = payoutSnap.data?.docs.length ?? 0;

              final body = IndexedStack(
                index: _mainTab,
                children: [
                  ExecutiveOverviewTab(
                    onNavigate: _navigateToTab,
                    onLogout: _logout,
                  ),
                  JobsHubScreen(initialSubTab: _jobsSubTab),
                  NetworkHubScreen(initialSubTab: _networkSubTab),
                  FinanceHubScreen(initialSubTab: _financeSubTab),
                  PlatformStudioScreen(
                    initialSubTab: _studioSubTab,
                    onNavigate: _navigateToTab,
                    onLogout: _logout,
                  ),
                ],
              );

              if (isWide) {
                return Scaffold(
                  backgroundColor: c.bg,
                  body: Row(
                    children: [
                      _ExecutiveSidebar(
                        selectedIndex: _mainTab,
                        pendingKyc: pendingKyc,
                        pendingPayouts: pendingPayouts,
                        onSelect: (idx) => _navigateToTab(idx),
                        onLogout: _logout,
                      ),
                      Expanded(child: body),
                    ],
                  ),
                );
              }

              return Scaffold(
                backgroundColor: c.bg,
                body: body,
                bottomNavigationBar: Container(
                  decoration: BoxDecoration(
                    color: c.surface,
                    border: Border(top: BorderSide(color: c.border)),
                  ),
                  child: NavigationBar(
                    selectedIndex: _mainTab,
                    backgroundColor: c.surface,
                    indicatorColor: c.primary.withValues(alpha: 0.14),
                    height: 68,
                    labelBehavior:
                        NavigationDestinationLabelBehavior.alwaysShow,
                    onDestinationSelected: (idx) => _navigateToTab(idx),
                    destinations: [
                      NavigationDestination(
                        icon: Icon(
                          Icons.dashboard_outlined,
                          color: c.textSecondary,
                        ),
                        selectedIcon: Icon(
                          Icons.dashboard_rounded,
                          color: c.primary,
                        ),
                        label: 'Overview',
                      ),
                      NavigationDestination(
                        icon: Icon(
                          Icons.work_outline_rounded,
                          color: c.textSecondary,
                        ),
                        selectedIcon: Icon(
                          Icons.work_rounded,
                          color: c.primary,
                        ),
                        label: 'Jobs',
                      ),
                      NavigationDestination(
                        icon: _NavBadgeIcon(
                          icon: Icons.groups_outlined,
                          color: c.textSecondary,
                          count: pendingKyc,
                          badgeColor: c.amber,
                        ),
                        selectedIcon: _NavBadgeIcon(
                          icon: Icons.groups_rounded,
                          color: c.primary,
                          count: pendingKyc,
                          badgeColor: c.amber,
                        ),
                        label: 'Network',
                      ),
                      NavigationDestination(
                        icon: _NavBadgeIcon(
                          icon: Icons.account_balance_wallet_outlined,
                          color: c.textSecondary,
                          count: pendingPayouts,
                          badgeColor: c.red,
                        ),
                        selectedIcon: _NavBadgeIcon(
                          icon: Icons.account_balance_wallet_rounded,
                          color: c.primary,
                          count: pendingPayouts,
                          badgeColor: c.red,
                        ),
                        label: 'Finance',
                      ),
                      NavigationDestination(
                        icon: Icon(
                          Icons.tune_rounded,
                          color: c.textSecondary,
                        ),
                        selectedIcon: Icon(
                          Icons.tune_rounded,
                          color: c.primary,
                        ),
                        label: 'Studio',
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _NavBadgeIcon extends StatelessWidget {
  final IconData icon;
  final Color color;
  final int count;
  final Color badgeColor;

  const _NavBadgeIcon({
    required this.icon,
    required this.color,
    required this.count,
    required this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return Icon(icon, color: color);
    return Badge(
      label: Text(
        count > 99 ? '99+' : count.toString(),
        style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800),
      ),
      backgroundColor: badgeColor,
      textColor: Colors.white,
      child: Icon(icon, color: color),
    );
  }
}

class _ExecutiveSidebar extends StatelessWidget {
  final int selectedIndex;
  final int pendingKyc;
  final int pendingPayouts;
  final ValueChanged<int> onSelect;
  final VoidCallback onLogout;

  const _ExecutiveSidebar({
    required this.selectedIndex,
    required this.pendingKyc,
    required this.pendingPayouts,
    required this.onSelect,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final email = FirebaseAuth.instance.currentUser?.email ?? 'Admin Session';

    return Container(
      width: 248,
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(right: BorderSide(color: c.border)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(14),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                gradient: const LinearGradient(
                  colors: [Color(0xFF0F172A), Color(0xFF1E3A8A)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.asset(
                      'lib/assets/images/logo.png',
                      width: 42,
                      height: 42,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'ServiceSphere HQ',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Executive Command Suite',
                    style: TextStyle(color: Colors.white70, fontSize: 11.5),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                children: [
                  _SidebarTile(
                    index: 0,
                    selected: selectedIndex == 0,
                    icon: Icons.dashboard_rounded,
                    label: 'Overview',
                    onTap: () => onSelect(0),
                  ),
                  _SidebarTile(
                    index: 1,
                    selected: selectedIndex == 1,
                    icon: Icons.work_rounded,
                    label: 'Jobs & Ops',
                    onTap: () => onSelect(1),
                  ),
                  _SidebarTile(
                    index: 2,
                    selected: selectedIndex == 2,
                    icon: Icons.groups_rounded,
                    label: 'Network & KYC',
                    badgeCount: pendingKyc,
                    badgeColor: c.amber,
                    onTap: () => onSelect(2),
                  ),
                  _SidebarTile(
                    index: 3,
                    selected: selectedIndex == 3,
                    icon: Icons.account_balance_wallet_rounded,
                    label: 'Treasury & Payouts',
                    badgeCount: pendingPayouts,
                    badgeColor: c.red,
                    onTap: () => onSelect(3),
                  ),
                  _SidebarTile(
                    index: 4,
                    selected: selectedIndex == 4,
                    icon: Icons.tune_rounded,
                    label: 'Platform Studio',
                    onTap: () => onSelect(4),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: c.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: c.border),
                    ),
                    child: Text(
                      email,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: c.textSecondary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  ListTile(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    tileColor: c.red.withValues(alpha: 0.1),
                    leading: Icon(Icons.logout_rounded, color: c.red, size: 20),
                    title: Text(
                      'Sign Out',
                      style: TextStyle(
                        color: c.red,
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    onTap: onLogout,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SidebarTile extends StatelessWidget {
  final int index;
  final bool selected;
  final IconData icon;
  final String label;
  final int badgeCount;
  final Color? badgeColor;
  final VoidCallback onTap;

  const _SidebarTile({
    required this.index,
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
    this.badgeCount = 0,
    this.badgeColor,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final activeBg = c.primary.withValues(alpha: 0.14);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: ListTile(
        onTap: onTap,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
        tileColor: selected ? activeBg : Colors.transparent,
        leading: Icon(
          icon,
          color: selected ? c.primary : c.textSecondary,
          size: 20,
        ),
        title: Text(
          label,
          style: TextStyle(
            color: selected ? c.primary : c.textPrimary,
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            fontSize: 13.5,
          ),
        ),
        trailing: badgeCount > 0
            ? Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: badgeColor ?? c.amber,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  badgeCount.toString(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              )
            : null,
      ),
    );
  }
}

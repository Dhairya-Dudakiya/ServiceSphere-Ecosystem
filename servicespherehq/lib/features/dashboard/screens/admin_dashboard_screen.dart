import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../auth/screens/admin_login_screen.dart';

// --- FEATURE SCREENS IMPORTS ---
import '../../agents/screens/agent_verification_screen.dart';
import '../../job/screens/all_jobs_screen.dart';
import '../../categories/screens/categories_screen.dart';
import '../../agents/screens/all_agents_screen.dart';
import '../../job/screens/active_jobs_screen.dart';
import 'revenue_details_screen.dart';
import 'payouts_screen.dart';
import 'promotions_screen.dart';

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;
  final _key = GlobalKey<ScaffoldState>();

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (mounted) {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const AdminLoginScreen()),
      );
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    Navigator.pop(context); // Close the drawer
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF4F7FC);

    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      },
      child: Scaffold(
        key: _key,
        backgroundColor: bgColor,
        drawer: _buildPremiumDrawer(isDark),
        body: _getScreen(_selectedIndex),
      ),
    );
  }

  // --- PREMIUM DRAWER ---
  Widget _buildPremiumDrawer(bool isDark) {
    final drawerBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);

    return Drawer(
      backgroundColor: drawerBg,
      child: Column(
        children: [
          UserAccountsDrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            accountName: const Text(
              "Super Admin",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Colors.white,
              ),
            ),
            accountEmail: const Text(
              "admin@servicesphere.com",
              style: TextStyle(color: Colors.white70),
            ),
            currentAccountPicture: Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 2),
                color: const Color(0xFF334155),
              ),
              child: const Icon(
                Icons.admin_panel_settings_rounded,
                size: 40,
                color: Colors.white,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              children: [
                _buildDrawerItem(
                  0,
                  "Dashboard",
                  Icons.dashboard_rounded,
                  isDark,
                  textColor,
                ),
                _buildDrawerItem(
                  1,
                  "Verifications",
                  Icons.verified_user_rounded,
                  isDark,
                  textColor,
                ),
                _buildDrawerItem(
                  2,
                  "All Jobs",
                  Icons.work_rounded,
                  isDark,
                  textColor,
                ),
                _buildDrawerItem(
                  3,
                  "Categories",
                  Icons.category_rounded,
                  isDark,
                  textColor,
                ),
                _buildDrawerItem(
                  4,
                  "Payout Requests",
                  Icons.payments_rounded,
                  isDark,
                  textColor,
                ),
                _buildDrawerItem(
                  5,
                  "Promotions",
                  Icons.local_offer_rounded,
                  isDark,
                  textColor,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              tileColor: isDark
                  ? Colors.redAccent.withOpacity(0.1)
                  : Colors.red.shade50,
              leading: Icon(
                Icons.logout_rounded,
                color: isDark ? Colors.redAccent : Colors.red.shade600,
                size: 22,
              ),
              title: Text(
                'Logout',
                style: TextStyle(
                  color: isDark ? Colors.redAccent : Colors.red.shade700,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onTap: _logout,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawerItem(
    int index,
    String title,
    IconData icon,
    bool isDark,
    Color textColor,
  ) {
    final isSelected = _selectedIndex == index;
    final selectedBgColor = isDark
        ? Colors.blueAccent.withOpacity(0.15)
        : const Color(0xFF0F172A);
    final unselectedIconColor = isDark
        ? Colors.grey[400]
        : const Color(0xFF64748B);

    return Padding(
      padding: const EdgeInsets.only(bottom: 4.0),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        tileColor: isSelected ? selectedBgColor : Colors.transparent,
        leading: Icon(
          icon,
          color: isSelected
              ? (isDark ? Colors.blueAccent : Colors.white)
              : unselectedIconColor,
        ),
        title: Text(
          title,
          style: TextStyle(
            color: isSelected
                ? (isDark ? Colors.blueAccent : Colors.white)
                : textColor,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
          ),
        ),
        onTap: () => _onItemTapped(index),
      ),
    );
  }

  void _goToDashboard() => setState(() => _selectedIndex = 0);

  Widget _getScreen(int index) {
    switch (index) {
      case 0:
        return const _DashboardHome();
      case 1:
        return AgentVerificationScreen(onBack: _goToDashboard);
      case 2:
        return AllJobsScreen(onBack: _goToDashboard);
      case 3:
        return CategoriesScreen(onBack: _goToDashboard);
      case 4:
        return PayoutsScreen(onBack: _goToDashboard);
      case 5:
        return PromotionsScreen(onBack: _goToDashboard);
      default:
        return const Center(child: Text("Page Not Found"));
    }
  }
}

// --- DASHBOARD HOME WIDGET ---
class _DashboardHome extends StatelessWidget {
  const _DashboardHome();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final subTextColor = isDark ? Colors.grey[400] : const Color(0xFF64748B);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .snapshots(),
      builder: (context, jobSnapshot) {
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('agents').snapshots(),
          builder: (context, agentSnapshot) {
            if (!jobSnapshot.hasData || !agentSnapshot.hasData) {
              return Center(
                child: CircularProgressIndicator(
                  color: isDark ? Colors.blueAccent : const Color(0xFF0F172A),
                ),
              );
            }

            int activeJobs = 0;
            int pendingAgents = 0;
            double totalRevenue = 0.0;
            int totalAgents = agentSnapshot.data!.docs.length;
            List<Map<String, dynamic>> completedJobs = [];

            for (var doc in jobSnapshot.data!.docs) {
              final data = doc.data() as Map<String, dynamic>;
              final status = data['status'];

              // FIX 1: Robust String/Num parsing to prevent crash loops
              final price = double.tryParse(data['price'].toString()) ?? 0.0;

              if ([
                'accepted',
                'in_progress',
                'pending_approval',
              ].contains(status)) {
                activeJobs++;
              }

              if (status == 'completed') {
                double commission = price * 0.10;
                totalRevenue += commission;

                if (data['completedAt'] != null &&
                    data['completedAt'] is Timestamp) {
                  completedJobs.add({
                    'date': (data['completedAt'] as Timestamp).toDate(),
                    'revenue': commission,
                  });
                }
              }
            }

            for (var doc in agentSnapshot.data!.docs) {
              final data = doc.data() as Map<String, dynamic>;
              if (data['verificationSubmitted'] == true &&
                  data['isVerified'] == false) {
                pendingAgents++;
              }
            }

            completedJobs.sort(
              (a, b) =>
                  (a['date'] as DateTime).compareTo(b['date'] as DateTime),
            );
            List<FlSpot> spots = [const FlSpot(0, 0)];
            List<String> dateLabels = [""];
            double runningTotal = 0;

            for (int i = 0; i < completedJobs.length; i++) {
              runningTotal += (completedJobs[i]['revenue'] as double);
              spots.add(FlSpot((i + 1).toDouble(), runningTotal));
              dateLabels.add(
                DateFormat('d MMM').format(completedJobs[i]['date']),
              );
            }

            return CustomScrollView(
              slivers: [
                // --- SLIVER APP BAR ---
                SliverAppBar(
                  expandedHeight: 120.0,
                  floating: true,
                  pinned: true,
                  backgroundColor: const Color(0xFF0F172A),
                  elevation: 0,
                  iconTheme: const IconThemeData(color: Colors.white),
                  flexibleSpace: FlexibleSpaceBar(
                    titlePadding: const EdgeInsets.only(left: 60, bottom: 16),
                    title: const Text(
                      "Command Center",
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    background: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Color(0xFF0F172A), Color(0xFF1E293B)],
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                        ),
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            right: -20,
                            top: -20,
                            child: Icon(
                              Icons.data_usage_rounded,
                              size: 150,
                              color: Colors.white.withOpacity(0.05),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  actions: [
                    Container(
                      margin: const EdgeInsets.only(
                        right: 16,
                        top: 12,
                        bottom: 12,
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.greenAccent.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: Colors.greenAccent.withOpacity(0.5),
                        ),
                      ),
                      child: const Row(
                        children: [
                          Icon(
                            Icons.circle,
                            size: 8,
                            color: Colors.greenAccent,
                          ),
                          SizedBox(width: 6),
                          Text(
                            "SYSTEM LIVE",
                            style: TextStyle(
                              color: Colors.greenAccent,
                              fontWeight: FontWeight.bold,
                              fontSize: 10,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // --- STATS GRID ---
                SliverPadding(
                  padding: const EdgeInsets.all(16.0),
                  sliver: SliverGrid.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.1,
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const RevenueDetailsScreen(),
                          ),
                        ),
                        child: _buildAnimatedStatCard(
                          "Total Revenue",
                          totalRevenue,
                          Icons.account_balance_wallet_rounded,
                          Colors.greenAccent,
                          isDark,
                          cardColor,
                          textColor,
                          subTextColor!,
                          true,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const ActiveJobsScreen(),
                          ),
                        ),
                        child: _buildAnimatedStatCard(
                          "Active Jobs",
                          activeJobs.toDouble(),
                          Icons.bolt_rounded,
                          Colors.blueAccent,
                          isDark,
                          cardColor,
                          textColor,
                          subTextColor!,
                          false,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AgentVerificationScreen(),
                          ),
                        ),
                        child: _buildAnimatedStatCard(
                          "Pending Agents",
                          pendingAgents.toDouble(),
                          Icons.shield_rounded,
                          Colors.orangeAccent,
                          isDark,
                          cardColor,
                          textColor,
                          subTextColor,
                          false,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AllAgentsScreen(),
                          ),
                        ),
                        child: _buildAnimatedStatCard(
                          "Total Agents",
                          totalAgents.toDouble(),
                          Icons.group_rounded,
                          Colors.indigoAccent,
                          isDark,
                          cardColor,
                          textColor,
                          subTextColor!,
                          false,
                        ),
                      ),
                    ],
                  ),
                ),

                // --- CHART SECTION ---
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16.0),
                    child: Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: cardColor,
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(
                              isDark ? 0.3 : 0.03,
                            ),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.auto_graph_rounded,
                                color: textColor,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                "Revenue Trajectory",
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w800,
                                  color: textColor,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 24),
                          SizedBox(
                            height: 220,
                            child: spots.length > 1
                                ? LineChart(
                                    LineChartData(
                                      gridData: FlGridData(
                                        show: true,
                                        drawVerticalLine: false,
                                        getDrawingHorizontalLine: (value) =>
                                            FlLine(
                                              color: isDark
                                                  ? Colors.white10
                                                  : Colors.grey.shade100,
                                              strokeWidth: 1.5,
                                              dashArray: [5, 5],
                                            ),
                                      ),
                                      titlesData: FlTitlesData(
                                        topTitles: const AxisTitles(
                                          sideTitles: SideTitles(
                                            showTitles: false,
                                          ),
                                        ),
                                        rightTitles: const AxisTitles(
                                          sideTitles: SideTitles(
                                            showTitles: false,
                                          ),
                                        ),
                                        leftTitles: const AxisTitles(
                                          sideTitles: SideTitles(
                                            showTitles: false,
                                          ),
                                        ),
                                        bottomTitles: AxisTitles(
                                          sideTitles: SideTitles(
                                            showTitles: true,
                                            getTitlesWidget: (value, meta) {
                                              int index = value.toInt();
                                              if (index > 0 &&
                                                  index < dateLabels.length) {
                                                return Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        top: 10.0,
                                                      ),
                                                  child: Text(
                                                    dateLabels[index],
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      color: subTextColor,
                                                      fontWeight:
                                                          FontWeight.bold,
                                                    ),
                                                  ),
                                                );
                                              }
                                              return const SizedBox();
                                            },
                                          ),
                                        ),
                                      ),
                                      borderData: FlBorderData(show: false),
                                      lineBarsData: [
                                        LineChartBarData(
                                          spots: spots,
                                          isCurved: true,
                                          curveSmoothness: 0.35,
                                          color: const Color(0xFF3B82F6),
                                          barWidth: 4,
                                          isStrokeCapRound: true,
                                          dotData: FlDotData(
                                            show: true,
                                            getDotPainter:
                                                (
                                                  spot,
                                                  percent,
                                                  barData,
                                                  index,
                                                ) => FlDotCirclePainter(
                                                  radius: 4,
                                                  color: cardColor,
                                                  strokeWidth: 3,
                                                  strokeColor: const Color(
                                                    0xFF3B82F6,
                                                  ),
                                                ),
                                          ),
                                          belowBarData: BarAreaData(
                                            show: true,
                                            gradient: LinearGradient(
                                              colors: [
                                                const Color(
                                                  0xFF3B82F6,
                                                ).withOpacity(0.3),
                                                const Color(
                                                  0xFF3B82F6,
                                                ).withOpacity(0.0),
                                              ],
                                              begin: Alignment.topCenter,
                                              end: Alignment.bottomCenter,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  )
                                : Center(
                                    child: Column(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.show_chart_rounded,
                                          size: 48,
                                          color: isDark
                                              ? Colors.white24
                                              : Colors.grey[300],
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          "Awaiting first transaction data",
                                          style: TextStyle(
                                            color: subTextColor,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                // --- LIVE ACTIVITY FEED ---
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 32, 20, 16),
                    child: Row(
                      children: [
                        Container(
                          width: 4,
                          height: 20,
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.blueAccent
                                : const Color(0xFF0F172A),
                            borderRadius: BorderRadius.circular(2),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          "Live Pulse",
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            color: textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('serviceRequests')
                      .orderBy('createdAt', descending: true)
                      .limit(5)
                      .snapshots(),
                  builder: (context, recentJobs) {
                    if (!recentJobs.hasData)
                      return const SliverToBoxAdapter(
                        child: Center(child: CircularProgressIndicator()),
                      );
                    if (recentJobs.data!.docs.isEmpty) {
                      return SliverToBoxAdapter(
                        child: Center(
                          child: Text(
                            "No activity yet",
                            style: TextStyle(color: textColor),
                          ),
                        ),
                      );
                    }

                    return SliverList(
                      delegate: SliverChildBuilderDelegate((context, index) {
                        final jobData =
                            recentJobs.data!.docs[index].data()
                                as Map<String, dynamic>;
                        final String title =
                            jobData['title'] ?? 'Service Booked';
                        final String status = jobData['status'] ?? 'pending';
                        final Timestamp? time = jobData['createdAt'];
                        final String timeStr = time != null
                            ? DateFormat('h:mm a').format(time.toDate())
                            : 'Now';

                        return Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16.0,
                            vertical: 6.0,
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: cardColor,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(
                                    isDark ? 0.2 : 0.02,
                                  ),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: _getStatusColor(
                                      status,
                                    ).withOpacity(0.15),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    _getStatusIcon(status),
                                    color: _getStatusColor(status),
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: textColor,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        status
                                            .replaceAll('_', ' ')
                                            .toUpperCase(),
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w700,
                                          color: _getStatusColor(status),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  timeStr,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: subTextColor,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      }, childCount: recentJobs.data!.docs.length),
                    );
                  },
                ),
                const SliverToBoxAdapter(child: SizedBox(height: 40)),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildAnimatedStatCard(
    String title,
    double value,
    IconData icon,
    MaterialAccentColor color,
    bool isDark,
    Color cardColor,
    Color textColor,
    Color subTextColor,
    bool isCurrency,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: isDark
                ? Colors.black.withOpacity(0.3)
                : color.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: isDark ? color.shade100 : color.shade700,
                  size: 22,
                ),
              ),
              Icon(
                Icons.arrow_forward_ios_rounded,
                size: 14,
                color: isDark ? Colors.white24 : Colors.grey.shade300,
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // FIX 2: Removed 'begin: 0' so it animates from its current value cleanly on re-streams
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: value),
                duration: const Duration(milliseconds: 1000),
                curve: Curves.easeOutCubic,
                builder: (context, animValue, child) {
                  String displayStr = isCurrency
                      ? "₹ ${NumberFormat('#,##0').format(animValue)}"
                      : animValue.toInt().toString();
                  return Text(
                    displayStr,
                    style: TextStyle(
                      color: textColor,
                      fontSize: 24,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.5,
                    ),
                  );
                },
              ),
              const SizedBox(height: 4),
              Text(
                title,
                style: TextStyle(
                  color: subTextColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    if (status == 'completed') return Colors.greenAccent;
    if (status == 'accepted' || status == 'in_progress')
      return Colors.blueAccent;
    if (status == 'cancelled') return Colors.redAccent;
    return Colors.orangeAccent;
  }

  IconData _getStatusIcon(String status) {
    if (status == 'completed') return Icons.check_circle_rounded;
    if (status == 'accepted') return Icons.handshake_rounded;
    if (status == 'in_progress') return Icons.build_circle_rounded;
    if (status == 'cancelled') return Icons.cancel_rounded;
    return Icons.schedule_rounded;
  }
}

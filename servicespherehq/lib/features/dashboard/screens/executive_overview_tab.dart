import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';
import 'package:servicespherehq/core/widgets/shimmer_box.dart';
import 'package:servicespherehq/features/job/widgets/job_inspector_sheet.dart';

typedef HqNavigateCallback = void Function(int mainTab, {int subTab});

enum _ChartRange { d7, d30, all }

class ExecutiveOverviewTab extends StatefulWidget {
  final HqNavigateCallback onNavigate;
  final VoidCallback onLogout;

  const ExecutiveOverviewTab({
    super.key,
    required this.onNavigate,
    required this.onLogout,
  });

  @override
  State<ExecutiveOverviewTab> createState() => _ExecutiveOverviewTabState();
}

class _ExecutiveOverviewTabState extends State<ExecutiveOverviewTab> {
  _ChartRange _range = _ChartRange.d30;

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .snapshots(),
      builder: (context, jobSnap) {
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('agents').snapshots(),
          builder: (context, agentSnap) {
            return StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('withdrawals')
                  .where('status', isEqualTo: 'pending')
                  .snapshots(),
              builder: (context, payoutSnap) {
                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('users')
                      .snapshots(),
                  builder: (context, userSnap) {
                    if (!jobSnap.hasData || !agentSnap.hasData) {
                      return const AdminDashboardSkeleton();
                    }

                    final jobDocs = jobSnap.data!.docs;
                    final agentDocs = agentSnap.data!.docs;
                    final payoutDocs = payoutSnap.data?.docs ?? const [];
                    final userDocs = userSnap.data?.docs ?? const [];

                    final stats = _PlatformAnalytics.compute(
                      jobDocs: jobDocs,
                      agentDocs: agentDocs,
                      payoutDocs: payoutDocs,
                      userDocs: userDocs,
                      range: _range,
                    );

                    return CustomScrollView(
                      physics: const BouncingScrollPhysics(),
                      slivers: [
                        _buildExecutiveHeader(c),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          sliver: SliverToBoxAdapter(
                            child: _TreasuryHeroCard(
                              stats: stats,
                              onOpenFinance: () =>
                                  widget.onNavigate(3, subTab: 2),
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 18, 16, 0),
                          sliver: SliverToBoxAdapter(
                            child: _ActionQueueStrip(
                              stats: stats,
                              onNavigate: widget.onNavigate,
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                          sliver: SliverToBoxAdapter(
                            child: _ResponsiveKpiGrid(
                              stats: stats,
                              onNavigate: widget.onNavigate,
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
                          sliver: SliverToBoxAdapter(
                            child: _AnalyticsChartsSection(
                              stats: stats,
                              selectedRange: _range,
                              onRangeChanged: (r) =>
                                  setState(() => _range = r),
                            ),
                          ),
                        ),
                        if (stats.topPartners.isNotEmpty)
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(16, 22, 16, 0),
                            sliver: SliverToBoxAdapter(
                              child: _TopPartnersSection(
                                partners: stats.topPartners,
                                onViewAll: () =>
                                    widget.onNavigate(2, subTab: 0),
                              ),
                            ),
                          ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                          sliver: SliverToBoxAdapter(
                            child: HqSectionTitle(
                              title: 'Live Operations Pulse',
                              accent: c.accentBlue,
                              actionLabel: 'All Jobs',
                              onAction: () => widget.onNavigate(1, subTab: 3),
                            ),
                          ),
                        ),
                        if (stats.recentJobs.isEmpty)
                          const SliverToBoxAdapter(
                            child: Padding(
                              padding: EdgeInsets.all(20),
                              child: HqEmptyState(
                                icon: Icons.bolt_rounded,
                                title: 'No bookings recorded yet',
                                subtitle:
                                    'New customer service requests will stream here in real time.',
                              ),
                            ),
                          )
                        else
                          SliverPadding(
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            sliver: SliverList.separated(
                              itemCount: stats.recentJobs.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, idx) {
                                final item = stats.recentJobs[idx];
                                return _PulseJobRow(
                                  jobId: item.id,
                                  data: item.data,
                                );
                              },
                            ),
                          ),
                        const SliverToBoxAdapter(child: SizedBox(height: 36)),
                      ],
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildExecutiveHeader(AdminColors c) {
    return SliverToBoxAdapter(
      child: Container(
        decoration: BoxDecoration(
          color: c.surface,
          border: Border(bottom: BorderSide(color: c.border)),
        ),
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Image.asset(
                    'lib/assets/images/logo.png',
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Command Center',
                        style: TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                          letterSpacing: -0.4,
                        ),
                      ),
                      Text(
                        'ServiceSphere Ecosystem Overview',
                        style: TextStyle(
                          fontSize: 12,
                          color: c.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: c.emerald.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: c.emerald.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.circle, size: 7, color: c.emerald),
                      const SizedBox(width: 5),
                      Text(
                        'LIVE',
                        style: TextStyle(
                          color: c.emerald,
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
                if (MediaQuery.of(context).size.width < 840) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    onPressed: widget.onLogout,
                    tooltip: 'Logout',
                    icon: Icon(Icons.logout_rounded, color: c.red, size: 20),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TreasuryHeroCard extends StatelessWidget {
  final _PlatformAnalytics stats;
  final VoidCallback onOpenFinance;

  const _TreasuryHeroCard({
    required this.stats,
    required this.onOpenFinance,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(22),
      child: InkWell(
        onTap: onOpenFinance,
        borderRadius: BorderRadius.circular(22),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            gradient: const LinearGradient(
              colors: [Color(0xFF0F172A), Color(0xFF1E3A8A), Color(0xFF312E81)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF1E3A8A).withValues(alpha: 0.25),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: const Text(
                      'PLATFORM NET COMMISSION (10%)',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.arrow_outward_rounded,
                    color: Colors.white70,
                    size: 18,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: stats.totalCommission),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) {
                  return Text(
                    formatHqCurrency(value, withSpace: true),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 34,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.1,
                    ),
                  );
                },
              ),
              const SizedBox(height: 4),
              Text(
                '${stats.completedCount} completed jobs • Avg ticket ${formatHqCurrency(stats.avgTicket)}',
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 18),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: _HeroMiniStat(
                        label: 'GROSS GMV',
                        value: formatHqCurrency(stats.grossGmv),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 28,
                      color: Colors.white24,
                    ),
                    Expanded(
                      child: _HeroMiniStat(
                        label: 'PAYOUT QUEUE',
                        value: formatHqCurrency(stats.pendingPayoutAmount),
                      ),
                    ),
                    Container(
                      width: 1,
                      height: 28,
                      color: Colors.white24,
                    ),
                    Expanded(
                      child: _HeroMiniStat(
                        label: 'COMPLETION',
                        value: '${stats.completionRate.toStringAsFixed(0)}%',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroMiniStat extends StatelessWidget {
  final String label;
  final String value;

  const _HeroMiniStat({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: Colors.white60,
            fontSize: 9.5,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14.5,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

class _ActionQueueStrip extends StatelessWidget {
  final _PlatformAnalytics stats;
  final HqNavigateCallback onNavigate;

  const _ActionQueueStrip({
    required this.stats,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final items = <Widget>[];

    if (stats.pendingKyc > 0) {
      items.add(
        _QueueChip(
          icon: Icons.verified_user_rounded,
          label: '${stats.pendingKyc} KYC pending',
          color: c.amber,
          onTap: () => onNavigate(2, subTab: 1),
        ),
      );
    }
    if (stats.pendingPayoutCount > 0) {
      items.add(
        _QueueChip(
          icon: Icons.payments_rounded,
          label:
              '${stats.pendingPayoutCount} payouts (${formatHqCurrency(stats.pendingPayoutAmount)})',
          color: c.red,
          onTap: () => onNavigate(3, subTab: 0),
        ),
      );
    }
    if (stats.pendingJobs > 0) {
      items.add(
        _QueueChip(
          icon: Icons.hourglass_top_rounded,
          label: '${stats.pendingJobs} open quotes',
          color: c.indigo,
          onTap: () => onNavigate(1, subTab: 1),
        ),
      );
    }
    if (stats.negativeWalletAgents > 0) {
      items.add(
        _QueueChip(
          icon: Icons.account_balance_wallet_rounded,
          label: '${stats.negativeWalletAgents} due wallet dues',
          color: c.teal,
          onTap: () => onNavigate(2, subTab: 0),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HqSectionTitle(
          title: 'Attention Queue',
          accent: items.isEmpty ? c.emerald : c.amber,
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            decoration: BoxDecoration(
              color: c.emerald.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: c.emerald.withValues(alpha: 0.25)),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle_rounded, color: c.emerald, size: 18),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'All queues clear — no pending KYC approvals or payouts right now.',
                    style: TextStyle(
                      color: c.textPrimary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Wrap(spacing: 8, runSpacing: 8, children: items),
      ],
    );
  }
}

class _QueueChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QueueChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.35)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 7),
              Text(
                label,
                style: TextStyle(
                  color: c.textPrimary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, size: 16, color: color),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResponsiveKpiGrid extends StatelessWidget {
  final _PlatformAnalytics stats;
  final HqNavigateCallback onNavigate;

  const _ResponsiveKpiGrid({
    required this.stats,
    required this.onNavigate,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final int crossAxisCount = w >= 980 ? 3 : 2;
        final double textScale =
            MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.35);
        final double tileHeight = (w >= 980 ? 142.0 : 152.0) * textScale;

        final tiles = [
          HqMetricTile(
            title: 'Live Jobs',
            value: stats.activeJobs.toDouble(),
            subtitle: '${stats.pendingJobs} waiting quotes',
            icon: Icons.bolt_rounded,
            accent: c.accentBlue,
            onTap: () => onNavigate(1, subTab: 0),
          ),
          HqMetricTile(
            title: 'Total Bookings',
            value: stats.totalJobs.toDouble(),
            subtitle: '${stats.completedCount} completed',
            icon: Icons.work_history_rounded,
            accent: c.indigo,
            onTap: () => onNavigate(1, subTab: 3),
          ),
          HqMetricTile(
            title: 'Verified Partners',
            value: stats.verifiedAgents.toDouble(),
            subtitle: '${stats.totalAgents} total registered',
            icon: Icons.engineering_rounded,
            accent: c.emerald,
            onTap: () => onNavigate(2, subTab: 0),
          ),
          HqMetricTile(
            title: 'Pending KYC',
            value: stats.pendingKyc.toDouble(),
            subtitle: stats.pendingKyc > 0 ? 'Tap to verify' : 'Inbox zero',
            icon: Icons.shield_rounded,
            accent: c.amber,
            onTap: () => onNavigate(2, subTab: 1),
          ),
          HqMetricTile(
            title: 'Customers',
            value: stats.customerCount.toDouble(),
            subtitle: 'Active platform users',
            icon: Icons.people_alt_rounded,
            accent: c.teal,
            onTap: () => onNavigate(2, subTab: 2),
          ),
          HqMetricTile(
            title: 'Pending Payouts',
            value: stats.pendingPayoutAmount,
            subtitle: '${stats.pendingPayoutCount} requests waiting',
            icon: Icons.payments_rounded,
            accent: c.red,
            isCurrency: true,
            onTap: () => onNavigate(3, subTab: 0),
          ),
        ];

        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: tiles.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: crossAxisCount,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            mainAxisExtent: tileHeight,
          ),
          itemBuilder: (_, index) => tiles[index],
        );
      },
    );
  }
}

class _AnalyticsChartsSection extends StatelessWidget {
  final _PlatformAnalytics stats;
  final _ChartRange selectedRange;
  final ValueChanged<_ChartRange> onRangeChanged;

  const _AnalyticsChartsSection({
    required this.stats,
    required this.selectedRange,
    required this.onRangeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final isWide = MediaQuery.of(context).size.width >= 900;

    final revenueCard = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.auto_graph_rounded, color: c.indigo, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Commission Trajectory',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: c.textPrimary,
                  ),
                ),
              ),
              _RangeSelector(
                selected: selectedRange,
                onChanged: onRangeChanged,
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 200,
            child: stats.revenueSpots.length > 1
                ? LineChart(
                    LineChartData(
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: c.border,
                          strokeWidth: 1,
                          dashArray: [5, 5],
                        ),
                      ),
                      lineTouchData: LineTouchData(
                        touchTooltipData: LineTouchTooltipData(
                          tooltipBgColor: const Color(0xFF0F172A),
                          getTooltipItems: (touchedSpots) {
                            return touchedSpots.map((spot) {
                              final idx = spot.x.toInt();
                              final lbl =
                                  (idx >= 0 &&
                                      idx < stats.revenueDateLabels.length)
                                  ? stats.revenueDateLabels[idx]
                                  : '';
                              return LineTooltipItem(
                                '${lbl.isEmpty ? 'Start' : lbl}\n${formatHqCurrency(spot.y)}',
                                const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              );
                            }).toList();
                          },
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            getTitlesWidget: (value, meta) {
                              final int index = value.toInt();
                              final int len = stats.revenueDateLabels.length;
                              if (index > 0 &&
                                  index < len &&
                                  (len <= 7 ||
                                      index == 1 ||
                                      index == len - 1 ||
                                      index % (len ~/ 4 + 1) == 0)) {
                                return Padding(
                                  padding: const EdgeInsets.only(top: 8),
                                  child: Text(
                                    stats.revenueDateLabels[index],
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: c.textSecondary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                );
                              }
                              return const SizedBox.shrink();
                            },
                          ),
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      lineBarsData: [
                        LineChartBarData(
                          spots: stats.revenueSpots,
                          isCurved: true,
                          curveSmoothness: 0.3,
                          color: c.indigo,
                          barWidth: 3.2,
                          isStrokeCapRound: true,
                          dotData: FlDotData(
                            show: stats.revenueSpots.length <= 15,
                            getDotPainter: (_, __, ___, ____) =>
                                FlDotCirclePainter(
                                  radius: 3.5,
                                  color: c.surface,
                                  strokeWidth: 2.5,
                                  strokeColor: c.indigo,
                                ),
                          ),
                          belowBarData: BarAreaData(
                            show: true,
                            gradient: LinearGradient(
                              colors: [
                                c.indigo.withValues(alpha: 0.25),
                                c.indigo.withValues(alpha: 0.0),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : const HqEmptyState(
                    icon: Icons.show_chart_rounded,
                    title: 'No completed jobs in this range',
                    subtitle:
                        'Switch timeframe or wait for completed bookings to chart.',
                  ),
          ),
        ],
      ),
    );

    final categoryCard = Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bar_chart_rounded, color: c.teal, size: 20),
              const SizedBox(width: 8),
              Text(
                'Category Demand',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (stats.topCategories.isEmpty)
            const SizedBox(
              height: 180,
              child: HqEmptyState(
                icon: Icons.category_outlined,
                title: 'No category volume yet',
                subtitle: 'Job counts per category will populate automatically.',
              ),
            )
          else
            Column(
              children: stats.topCategories.map((entry) {
                final double ratio = stats.totalJobs > 0
                    ? (entry.count / stats.totalJobs).clamp(0.05, 1.0)
                    : 0.1;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              entry.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: c.textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            '${entry.count} jobs  •  ${formatHqCurrency(entry.gmv)}',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 8,
                          backgroundColor: c.surfaceElevated,
                          valueColor: AlwaysStoppedAnimation<Color>(c.teal),
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 3, child: revenueCard),
          const SizedBox(width: 14),
          Expanded(flex: 2, child: categoryCard),
        ],
      );
    }

    return Column(
      children: [
        revenueCard,
        const SizedBox(height: 14),
        categoryCard,
      ],
    );
  }
}

class _RangeSelector extends StatelessWidget {
  final _ChartRange selected;
  final ValueChanged<_ChartRange> onChanged;

  const _RangeSelector({
    required this.selected,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final entries = const [
      (_ChartRange.d7, '7D'),
      (_ChartRange.d30, '30D'),
      (_ChartRange.all, 'All'),
    ];

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.surfaceElevated,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: c.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: entries.map((item) {
          final bool active = item.$1 == selected;
          return GestureDetector(
            onTap: () => onChanged(item.$1),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
              decoration: BoxDecoration(
                color: active ? c.surface : Colors.transparent,
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                item.$2,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: active ? c.indigo : c.textSecondary,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

class _TopPartnersSection extends StatelessWidget {
  final List<_PartnerPerformance> partners;
  final VoidCallback onViewAll;

  const _TopPartnersSection({
    required this.partners,
    required this.onViewAll,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        HqSectionTitle(
          title: 'Top Partners',
          accent: c.emerald,
          actionLabel: 'Directory',
          onAction: onViewAll,
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 112,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: partners.length,
            separatorBuilder: (_, __) => const SizedBox(width: 10),
            itemBuilder: (context, idx) {
              final p = partners[idx];
              return Container(
                width: 195,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: c.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: c.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: c.emerald.withValues(alpha: 0.14),
                          child: Text(
                            p.name.isNotEmpty ? p.name[0].toUpperCase() : 'P',
                            style: TextStyle(
                              color: c.emerald,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            p.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: c.textPrimary,
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                        ),
                        Text(
                          '#${idx + 1}',
                          style: TextStyle(
                            color: c.textMuted,
                            fontWeight: FontWeight.w800,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '${p.completedJobs} jobs',
                          style: TextStyle(
                            color: c.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          formatHqCurrency(p.gmv),
                          style: TextStyle(
                            color: c.emerald,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

class _PulseJobRow extends StatelessWidget {
  final String jobId;
  final Map<String, dynamic> data;

  const _PulseJobRow({required this.jobId, required this.data});

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final title = (data['title'] ?? 'Service Request').toString();
    final status = (data['status'] ?? 'pending').toString();
    final category = (data['category'] ?? 'General').toString();
    final price = (data['price'] as num?)?.toDouble() ?? 0.0;
    final DateTime? created = parseHqTimestamp(data['createdAt']);
    final String timeStr = created != null
        ? DateFormat('MMM d, h:mm a').format(created)
        : 'Live';
    final Color stColor = resolveHqStatusColor(c, status);

    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => showJobInspectorSheet(
          context,
          jobId: jobId,
          initialData: data,
        ),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: stColor.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(Icons.work_outline_rounded, color: stColor, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: c.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '$category • $timeStr',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  if (price > 0)
                    Text(
                      formatHqCurrency(price),
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: c.textPrimary,
                      ),
                    ),
                  const SizedBox(height: 4),
                  HqStatusBadge.forStatus(c, status, compact: true),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryStat {
  final String name;
  final int count;
  final double gmv;

  const _CategoryStat({
    required this.name,
    required this.count,
    required this.gmv,
  });
}

class _PartnerPerformance {
  final String name;
  final int completedJobs;
  final double gmv;

  const _PartnerPerformance({
    required this.name,
    required this.completedJobs,
    required this.gmv,
  });
}

class _JobEntry {
  final String id;
  final Map<String, dynamic> data;
  final int ms;

  const _JobEntry({
    required this.id,
    required this.data,
    required this.ms,
  });
}

class _PlatformAnalytics {
  final double totalCommission;
  final double grossGmv;
  final double avgTicket;
  final double completionRate;
  final int totalJobs;
  final int activeJobs;
  final int pendingJobs;
  final int completedCount;
  final int totalAgents;
  final int verifiedAgents;
  final int pendingKyc;
  final int negativeWalletAgents;
  final int customerCount;
  final int pendingPayoutCount;
  final double pendingPayoutAmount;
  final List<FlSpot> revenueSpots;
  final List<String> revenueDateLabels;
  final List<_CategoryStat> topCategories;
  final List<_PartnerPerformance> topPartners;
  final List<_JobEntry> recentJobs;

  const _PlatformAnalytics({
    required this.totalCommission,
    required this.grossGmv,
    required this.avgTicket,
    required this.completionRate,
    required this.totalJobs,
    required this.activeJobs,
    required this.pendingJobs,
    required this.completedCount,
    required this.totalAgents,
    required this.verifiedAgents,
    required this.pendingKyc,
    required this.negativeWalletAgents,
    required this.customerCount,
    required this.pendingPayoutCount,
    required this.pendingPayoutAmount,
    required this.revenueSpots,
    required this.revenueDateLabels,
    required this.topCategories,
    required this.topPartners,
    required this.recentJobs,
  });

  factory _PlatformAnalytics.compute({
    required List<QueryDocumentSnapshot> jobDocs,
    required List<QueryDocumentSnapshot> agentDocs,
    required List<QueryDocumentSnapshot> payoutDocs,
    required List<QueryDocumentSnapshot> userDocs,
    required _ChartRange range,
  }) {
    final now = DateTime.now();
    final DateTime? cutoff = range == _ChartRange.d7
        ? now.subtract(const Duration(days: 7))
        : (range == _ChartRange.d30
              ? now.subtract(const Duration(days: 30))
              : null);

    double totalCommission = 0;
    double grossGmv = 0;
    int activeJobs = 0;
    int pendingJobs = 0;
    int completedCount = 0;
    int cancelledCount = 0;

    final Map<String, ({int count, double gmv})> categoryAgg = {};
    final Map<String, ({String name, int jobs, double gmv})> partnerAgg = {};
    final List<({DateTime date, double fee})> completedInRange = [];
    final List<_JobEntry> allEntries = [];

    for (final doc in jobDocs) {
      final data = doc.data() as Map<String, dynamic>;
      final status = (data['status'] ?? 'pending').toString();
      final double price = double.tryParse(data['price'].toString()) ?? 0.0;
      final String category = (data['category'] ?? 'General').toString();
      final DateTime? created = parseHqTimestamp(data['createdAt']);

      allEntries.add(
        _JobEntry(
          id: doc.id,
          data: data,
          ms: created?.millisecondsSinceEpoch ?? 0,
        ),
      );

      final prevCat = categoryAgg[category] ?? (count: 0, gmv: 0.0);
      categoryAgg[category] = (
        count: prevCat.count + 1,
        gmv: prevCat.gmv + (status == 'completed' ? price : 0.0),
      );

      if (status == 'accepted' ||
          status == 'in_progress' ||
          status == 'pending_approval') {
        activeJobs++;
      } else if (status == 'pending' || status == 'pending_quote') {
        pendingJobs++;
      } else if (status == 'cancelled') {
        cancelledCount++;
      } else if (status == 'completed') {
        completedCount++;
        grossGmv += price;
        final double fee = price * 0.10;
        totalCommission += fee;

        final String agentId = (data['agentId'] ?? '').toString();
        final String agentName = (data['agentName'] ?? 'Partner').toString();
        if (agentId.isNotEmpty) {
          final prevP = partnerAgg[agentId] ?? (name: agentName, jobs: 0, gmv: 0.0);
          partnerAgg[agentId] = (
            name: prevP.name.isNotEmpty ? prevP.name : agentName,
            jobs: prevP.jobs + 1,
            gmv: prevP.gmv + price,
          );
        }

        final DateTime? compDate =
            parseHqTimestamp(data['completedAt']) ?? created;
        if (compDate != null && (cutoff == null || compDate.isAfter(cutoff))) {
          completedInRange.add((date: compDate, fee: fee));
        }
      }
    }

    int verifiedAgents = 0;
    int pendingKyc = 0;
    int negativeWallet = 0;

    for (final doc in agentDocs) {
      final data = doc.data() as Map<String, dynamic>;
      final bool isVer = data['isVerified'] == true;
      final bool sub = data['verificationSubmitted'] == true;
      final double bal = (data['walletBalance'] as num?)?.toDouble() ?? 0.0;
      if (isVer) verifiedAgents++;
      if (sub && !isVer) pendingKyc++;
      if (bal < 0) negativeWallet++;
    }

    double pendingPayoutAmt = 0;
    for (final doc in payoutDocs) {
      final data = doc.data() as Map<String, dynamic>;
      pendingPayoutAmt += (data['amount'] as num?)?.toDouble() ?? 0.0;
    }

    int customerCount = 0;
    for (final doc in userDocs) {
      final data = doc.data() as Map<String, dynamic>;
      if (data['role'] != 'admin') {
        customerCount++;
      }
    }

    completedInRange.sort((a, b) => a.date.compareTo(b.date));
    final List<FlSpot> spots = [const FlSpot(0, 0)];
    final List<String> dateLabels = [''];
    double running = 0;
    for (int i = 0; i < completedInRange.length; i++) {
      running += completedInRange[i].fee;
      spots.add(FlSpot((i + 1).toDouble(), running));
      dateLabels.add(DateFormat('d MMM').format(completedInRange[i].date));
    }

    final categoriesList =
        categoryAgg.entries
            .map(
              (e) => _CategoryStat(
                name: e.key,
                count: e.value.count,
                gmv: e.value.gmv,
              ),
            )
            .toList()
          ..sort((a, b) => b.count.compareTo(a.count));

    final partnersList =
        partnerAgg.values
            .map(
              (p) => _PartnerPerformance(
                name: p.name,
                completedJobs: p.jobs,
                gmv: p.gmv,
              ),
            )
            .toList()
          ..sort((a, b) => b.gmv.compareTo(a.gmv));

    allEntries.sort((a, b) => b.ms.compareTo(a.ms));

    final int closedTotal = completedCount + cancelledCount;
    final double completionRate = closedTotal > 0
        ? (completedCount / closedTotal) * 100
        : (jobDocs.isEmpty ? 0 : 100);
    final double avgTicket =
        completedCount > 0 ? grossGmv / completedCount : 0.0;

    return _PlatformAnalytics(
      totalCommission: totalCommission,
      grossGmv: grossGmv,
      avgTicket: avgTicket,
      completionRate: completionRate,
      totalJobs: jobDocs.length,
      activeJobs: activeJobs,
      pendingJobs: pendingJobs,
      completedCount: completedCount,
      totalAgents: agentDocs.length,
      verifiedAgents: verifiedAgents,
      pendingKyc: pendingKyc,
      negativeWalletAgents: negativeWallet,
      customerCount: customerCount,
      pendingPayoutCount: payoutDocs.length,
      pendingPayoutAmount: pendingPayoutAmt,
      revenueSpots: spots,
      revenueDateLabels: dateLabels,
      topCategories: categoriesList.take(5).toList(),
      topPartners: partnersList.take(6).toList(),
      recentJobs: allEntries.take(8).toList(),
    );
  }
}

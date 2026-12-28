import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';
import 'package:servicespherehq/features/dashboard/screens/payouts_screen.dart';
import 'package:servicespherehq/features/dashboard/screens/revenue_details_screen.dart';
import 'package:servicespherehq/features/finance/screens/wallet_ledger_tab.dart';

class FinanceHubScreen extends StatefulWidget {
  final int initialSubTab;
  final VoidCallback? onBack;

  const FinanceHubScreen({
    super.key,
    this.initialSubTab = 0,
    this.onBack,
  });

  @override
  State<FinanceHubScreen> createState() => _FinanceHubScreenState();
}

class _FinanceHubScreenState extends State<FinanceHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 4,
      vsync: this,
      initialIndex: widget.initialSubTab.clamp(0, 3),
    );
  }

  @override
  void didUpdateWidget(covariant FinanceHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSubTab != widget.initialSubTab) {
      final target = widget.initialSubTab.clamp(0, 3);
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
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('withdrawals')
            .snapshots(),
        builder: (context, wdSnap) {
          int pendingCount = 0;
          double pendingAmt = 0;
          double paidAmt = 0;

          for (final doc in (wdSnap.data?.docs ?? const [])) {
            final d = doc.data() as Map<String, dynamic>;
            final status = (d['status'] ?? 'pending').toString();
            final amt = (d['amount'] as num?)?.toDouble() ?? 0.0;
            if (status == 'pending') {
              pendingCount++;
              pendingAmt += amt;
            } else if (status == 'completed') {
              paidAmt += amt;
            }
          }

          return Column(
            children: [
              HqPageHeader(
                title: 'Treasury & Payouts',
                subtitle:
                    'Pending ${formatHqCurrency(pendingAmt)} • Total Paid ${formatHqCurrency(paidAmt)}',
                onBack: widget.onBack,
                bottom: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  labelColor: c.primary,
                  unselectedLabelColor: c.textSecondary,
                  indicatorColor: c.primary,
                  labelStyle: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                  ),
                  tabs: [
                    Tab(
                      text: pendingCount > 0
                          ? 'Pending ($pendingCount)'
                          : 'Pending',
                    ),
                    const Tab(text: 'Payout History'),
                    const Tab(text: 'Revenue (10%)'),
                    const Tab(text: 'Wallet Ledger'),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: const [
                    PayoutsListView(isPendingTab: true),
                    PayoutsListView(isPendingTab: false),
                    RevenueDetailsScreen(embedded: true),
                    WalletLedgerTab(),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

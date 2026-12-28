import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';
import 'package:servicespherehq/features/agents/screens/agent_verification_screen.dart';
import 'package:servicespherehq/features/agents/screens/all_agents_screen.dart';
import 'package:servicespherehq/features/network/screens/customers_tab.dart';

class NetworkHubScreen extends StatefulWidget {
  final int initialSubTab;
  final VoidCallback? onBack;

  const NetworkHubScreen({
    super.key,
    this.initialSubTab = 0,
    this.onBack,
  });

  @override
  State<NetworkHubScreen> createState() => _NetworkHubScreenState();
}

class _NetworkHubScreenState extends State<NetworkHubScreen>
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
  void didUpdateWidget(covariant NetworkHubScreen oldWidget) {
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
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('agents').snapshots(),
        builder: (context, agentSnap) {
          final agentDocs = agentSnap.data?.docs ?? const [];
          int pendingKyc = 0;
          for (final d in agentDocs) {
            final m = d.data() as Map<String, dynamic>;
            if (m['verificationSubmitted'] == true && m['isVerified'] == false) {
              pendingKyc++;
            }
          }

          return StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('users').snapshots(),
            builder: (context, userSnap) {
              final customerCount = (userSnap.data?.docs ?? const [])
                  .where((d) => (d.data() as Map<String, dynamic>)['role'] != 'admin')
                  .length;

              return Column(
                children: [
                  HqPageHeader(
                    title: 'Partners & Customers',
                    subtitle:
                        '${agentDocs.length} partners • $pendingKyc KYC pending • $customerCount customers',
                    onBack: widget.onBack,
                    bottom: TabBar(
                      controller: _tabController,
                      labelColor: c.primary,
                      unselectedLabelColor: c.textSecondary,
                      indicatorColor: c.primary,
                      labelStyle: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                      ),
                      tabs: [
                        Tab(text: 'Partners (${agentDocs.length})'),
                        Tab(
                          text: pendingKyc > 0
                              ? 'KYC Queue ($pendingKyc)'
                              : 'KYC Queue',
                        ),
                        Tab(text: 'Customers ($customerCount)'),
                      ],
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController,
                      children: const [
                        AllAgentsScreen(embedded: true),
                        AgentVerificationScreen(embedded: true),
                        CustomersTab(),
                      ],
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

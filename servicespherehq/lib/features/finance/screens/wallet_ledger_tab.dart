import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';

enum _LedgerFilter { all, credits, debits }

class WalletLedgerTab extends StatefulWidget {
  const WalletLedgerTab({super.key});

  @override
  State<WalletLedgerTab> createState() => _WalletLedgerTabState();
}

class _WalletLedgerTabState extends State<WalletLedgerTab> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  _LedgerFilter _filter = _LedgerFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return Container(
      color: c.bg,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: HqSearchField(
              controller: _searchController,
              hintText: 'Search partner, description, or Razorpay ID...',
              onChanged: (val) =>
                  setState(() => _searchQuery = val.trim().toLowerCase()),
              onClear: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
              },
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              scrollDirection: Axis.horizontal,
              children: [
                _LedgerChip(
                  label: 'All Entries',
                  selected: _filter == _LedgerFilter.all,
                  onTap: () => setState(() => _filter = _LedgerFilter.all),
                ),
                const SizedBox(width: 8),
                _LedgerChip(
                  label: 'Credits & Topups',
                  selected: _filter == _LedgerFilter.credits,
                  onTap: () => setState(() => _filter = _LedgerFilter.credits),
                ),
                const SizedBox(width: 8),
                _LedgerChip(
                  label: 'Debits & Withdrawals',
                  selected: _filter == _LedgerFilter.debits,
                  onTap: () => setState(() => _filter = _LedgerFilter.debits),
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('walletTransactions')
                  .snapshots(),
              builder: (context, txSnap) {
                if (txSnap.connectionState == ConnectionState.waiting &&
                    !txSnap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('agents')
                      .snapshots(),
                  builder: (context, agentSnap) {
                    final Map<String, String> agentNames = {
                      for (final doc in (agentSnap.data?.docs ?? const []))
                        doc.id:
                            ((doc.data() as Map<String, dynamic>)['name'] ??
                                    'Partner')
                                .toString(),
                    };

                    final docs = List<QueryDocumentSnapshot>.from(
                      txSnap.data?.docs ?? [],
                    );
                    docs.sort((a, b) {
                      final aMs =
                          parseHqTimestamp(
                            (a.data() as Map<String, dynamic>)['timestamp'] ??
                                (a.data() as Map<String, dynamic>)['createdAt'],
                          )?.millisecondsSinceEpoch ??
                          0;
                      final bMs =
                          parseHqTimestamp(
                            (b.data() as Map<String, dynamic>)['timestamp'] ??
                                (b.data() as Map<String, dynamic>)['createdAt'],
                          )?.millisecondsSinceEpoch ??
                          0;
                      return bMs.compareTo(aMs);
                    });

                    final filtered = docs.where((doc) {
                      final d = doc.data() as Map<String, dynamic>;
                      final type = (d['type'] ?? '').toString().toLowerCase();
                      final isCredit = type == 'credit';
                      if (_filter == _LedgerFilter.credits && !isCredit) {
                        return false;
                      }
                      if (_filter == _LedgerFilter.debits && isCredit) {
                        return false;
                      }

                      if (_searchQuery.isEmpty) return true;
                      final agentId =
                          (d['agentId'] ?? d['userId'] ?? '').toString();
                      final agentName = agentNames[agentId] ?? '';
                      final haystack = [
                        agentName,
                        d['description'],
                        d['razorpayPaymentId'],
                        d['status'],
                        d['type'],
                      ].whereType<Object>().join(' ').toLowerCase();
                      return haystack.contains(_searchQuery);
                    }).toList();

                    if (filtered.isEmpty) {
                      return const HqEmptyState(
                        icon: Icons.receipt_long_outlined,
                        title: 'No wallet transactions match',
                        subtitle:
                            'Recharges, payouts, commissions, and adjustments are logged here.',
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final d = filtered[idx].data() as Map<String, dynamic>;
                        final String type =
                            (d['type'] ?? 'debit').toString().toLowerCase();
                        final bool isCredit = type == 'credit';
                        final double amount =
                            (d['amount'] as num?)?.toDouble() ?? 0.0;
                        final String agentId =
                            (d['agentId'] ?? d['userId'] ?? '').toString();
                        final String partner =
                            agentNames[agentId] ?? 'Ecosystem Account';
                        final String desc =
                            (d['description'] ?? 'Wallet transaction')
                                .toString();
                        final String status =
                            (d['status'] ?? 'success').toString();
                        final String rzp =
                            (d['razorpayPaymentId'] ?? '').toString().trim();
                        final DateTime? dt = parseHqTimestamp(
                          d['timestamp'] ?? d['createdAt'],
                        );
                        final String timeStr = dt != null
                            ? DateFormat('MMM d, h:mm a').format(dt)
                            : 'Recent';
                        final Color tint = isCredit ? c.emerald : c.red;

                        return Container(
                          padding: const EdgeInsets.all(15),
                          decoration: BoxDecoration(
                            color: c.surface,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: c.border),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: tint.withValues(alpha: 0.13),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  isCredit
                                      ? Icons.south_west_rounded
                                      : Icons.north_east_rounded,
                                  color: tint,
                                  size: 19,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      partner,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textPrimary,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14.5,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      desc,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textSecondary,
                                        fontSize: 12.5,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      rzp.isNotEmpty
                                          ? '$timeStr • RZP: $rzp'
                                          : timeStr,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: c.textMuted,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${isCredit ? '+' : '-'}${formatHqCurrency(amount)}',
                                    style: TextStyle(
                                      color: tint,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 15,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  HqStatusBadge.forStatus(
                                    c,
                                    status,
                                    compact: true,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LedgerChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _LedgerChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: (_) => onTap(),
      selectedColor: c.primary.withValues(alpha: 0.16),
      backgroundColor: c.surface,
      side: BorderSide(color: selected ? c.primary : c.border),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: selected ? c.primary : c.textSecondary,
      ),
      visualDensity: VisualDensity.compact,
    );
  }
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';
import 'package:servicespherehq/features/job/widgets/job_inspector_sheet.dart';

class JobsHubScreen extends StatefulWidget {
  final int initialSubTab;
  final VoidCallback? onBack;

  const JobsHubScreen({
    super.key,
    this.initialSubTab = 0,
    this.onBack,
  });

  @override
  State<JobsHubScreen> createState() => _JobsHubScreenState();
}

class _JobsHubScreenState extends State<JobsHubScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategory = 'All';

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
  void didUpdateWidget(covariant JobsHubScreen oldWidget) {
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
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return Scaffold(
      backgroundColor: c.bg,
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('serviceRequests')
            .snapshots(),
        builder: (context, snapshot) {
          final docs = List<QueryDocumentSnapshot>.from(
            snapshot.data?.docs ?? [],
          );
          docs.sort((a, b) {
            final aMs =
                parseHqTimestamp(
                  (a.data() as Map<String, dynamic>)['createdAt'],
                )?.millisecondsSinceEpoch ??
                0;
            final bMs =
                parseHqTimestamp(
                  (b.data() as Map<String, dynamic>)['createdAt'],
                )?.millisecondsSinceEpoch ??
                0;
            return bMs.compareTo(aMs);
          });

          int liveCount = 0;
          int pendingCount = 0;
          int completedCount = 0;
          final Set<String> categories = {'All'};

          for (final doc in docs) {
            final d = doc.data() as Map<String, dynamic>;
            final st = (d['status'] ?? 'pending').toString();
            final cat = (d['category'] ?? '').toString().trim();
            if (cat.isNotEmpty) categories.add(cat);
            if (st == 'accepted' ||
                st == 'in_progress' ||
                st == 'pending_approval') {
              liveCount++;
            } else if (st == 'pending' || st == 'pending_quote') {
              pendingCount++;
            } else if (st == 'completed') {
              completedCount++;
            }
          }

          if (!categories.contains(_selectedCategory)) {
            _selectedCategory = 'All';
          }

          return Column(
            children: [
              HqPageHeader(
                title: 'Jobs & Operations',
                subtitle:
                    '${docs.length} total • $liveCount live • $pendingCount awaiting quotes',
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
                    Tab(text: 'Live ($liveCount)'),
                    Tab(text: 'Open Quotes ($pendingCount)'),
                    Tab(text: 'Completed ($completedCount)'),
                    Tab(text: 'All (${docs.length})'),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                child: HqSearchField(
                  controller: _searchController,
                  hintText: 'Search job title, customer, partner, or location...',
                  onChanged: (val) =>
                      setState(() => _searchQuery = val.trim().toLowerCase()),
                  onClear: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                  },
                ),
              ),
              if (categories.length > 1)
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    scrollDirection: Axis.horizontal,
                    itemCount: categories.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 8),
                    itemBuilder: (context, idx) {
                      final cat = categories.elementAt(idx);
                      final selected = _selectedCategory == cat;
                      return ChoiceChip(
                        label: Text(cat),
                        selected: selected,
                        onSelected: (_) =>
                            setState(() => _selectedCategory = cat),
                        selectedColor: c.primary.withValues(alpha: 0.16),
                        backgroundColor: c.surface,
                        side: BorderSide(
                          color: selected ? c.primary : c.border,
                        ),
                        labelStyle: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: selected ? c.primary : c.textSecondary,
                        ),
                        visualDensity: VisualDensity.compact,
                      );
                    },
                  ),
                ),
              Expanded(
                child: snapshot.connectionState == ConnectionState.waiting &&
                        docs.isEmpty
                    ? const Center(child: CircularProgressIndicator())
                    : TabBarView(
                        controller: _tabController,
                        children: [
                          _JobListPane(
                            docs: _filterDocs(docs, (st) =>
                                st == 'accepted' ||
                                st == 'in_progress' ||
                                st == 'pending_approval'),
                            emptyTitle: 'No live jobs right now',
                            emptySubtitle:
                                'Accepted or in-progress bookings appear here with dispatch controls.',
                          ),
                          _JobListPane(
                            docs: _filterDocs(docs, (st) =>
                                st == 'pending' || st == 'pending_quote'),
                            emptyTitle: 'No pending requests',
                            emptySubtitle:
                                'All customer requests currently have partners assigned or closed.',
                          ),
                          _JobListPane(
                            docs: _filterDocs(docs, (st) => st == 'completed'),
                            emptyTitle: 'No completed jobs yet',
                            emptySubtitle:
                                'Completed service deliveries and 10% commission entries show here.',
                          ),
                          _JobListPane(
                            docs: _filterDocs(docs, (_) => true),
                            emptyTitle: 'No bookings match your filters',
                            emptySubtitle:
                                'Try clearing the search bar or category chip.',
                          ),
                        ],
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  List<QueryDocumentSnapshot> _filterDocs(
    List<QueryDocumentSnapshot> allDocs,
    bool Function(String status) statusPredicate,
  ) {
    return allDocs.where((doc) {
      final d = doc.data() as Map<String, dynamic>;
      final st = (d['status'] ?? 'pending').toString();
      if (!statusPredicate(st)) return false;

      if (_selectedCategory != 'All' &&
          (d['category'] ?? '').toString() != _selectedCategory) {
        return false;
      }

      if (_searchQuery.isEmpty) return true;
      final haystack = [
        d['title'],
        d['customerName'],
        d['agentName'],
        d['category'],
        d['address'],
        d['customerPhone'],
      ].whereType<Object>().join(' ').toLowerCase();
      return haystack.contains(_searchQuery);
    }).toList();
  }
}

class _JobListPane extends StatelessWidget {
  final List<QueryDocumentSnapshot> docs;
  final String emptyTitle;
  final String emptySubtitle;

  const _JobListPane({
    required this.docs,
    required this.emptyTitle,
    required this.emptySubtitle,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    if (docs.isEmpty) {
      return HqEmptyState(
        icon: Icons.work_outline_rounded,
        title: emptyTitle,
        subtitle: emptySubtitle,
        accent: c.accentBlue,
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
      itemCount: docs.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, idx) {
        final doc = docs[idx];
        final data = doc.data() as Map<String, dynamic>;
        return _HqJobCard(jobId: doc.id, data: data);
      },
    );
  }
}

class _HqJobCard extends StatelessWidget {
  final String jobId;
  final Map<String, dynamic> data;

  const _HqJobCard({required this.jobId, required this.data});

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final title = (data['title'] ?? 'Service Request').toString();
    final category = (data['category'] ?? 'General').toString();
    final status = (data['status'] ?? 'pending').toString();
    final customerName = (data['customerName'] ?? 'Customer').toString();
    final agentName = (data['agentName'] ?? '').toString().trim();
    final address = (data['address'] ?? '').toString().trim();
    final double price = (data['price'] as num?)?.toDouble() ?? 0.0;
    final DateTime? created = parseHqTimestamp(data['createdAt']);
    final String dateStr = created != null
        ? DateFormat('MMM d, h:mm a').format(created)
        : 'Just now';
    final Color stColor = resolveHqStatusColor(c, status);

    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => showJobInspectorSheet(
          context,
          jobId: jobId,
          initialData: data,
        ),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: c.indigo.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      category.toUpperCase(),
                      style: TextStyle(
                        color: c.indigo,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  const Spacer(),
                  HqStatusBadge.forStatus(c, status, compact: true),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    price > 0 ? formatHqCurrency(price) : 'Quote Open',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: price > 0 ? c.emerald : c.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.person_outline_rounded,
                    size: 14,
                    color: c.textMuted,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      customerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: c.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text('  •  ', style: TextStyle(color: c.textMuted)),
                  Icon(
                    Icons.engineering_outlined,
                    size: 14,
                    color: stColor,
                  ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      agentName.isNotEmpty ? agentName : 'Unassigned',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: agentName.isNotEmpty
                            ? c.textPrimary
                            : c.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              if (address.isNotEmpty || dateStr.isNotEmpty) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    if (address.isNotEmpty) ...[
                      Icon(
                        Icons.location_on_outlined,
                        size: 13,
                        color: c.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          address,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 11.5, color: c.textMuted),
                        ),
                      ),
                    ] else
                      const Spacer(),
                    const SizedBox(width: 8),
                    Text(
                      dateStr,
                      style: TextStyle(
                        fontSize: 11,
                        color: c.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

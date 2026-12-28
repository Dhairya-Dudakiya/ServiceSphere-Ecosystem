import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';
import 'package:servicesphereagent/core/widgets/shimmer_box.dart';
import 'job_details_screen.dart';

class JobsFeedScreen extends StatefulWidget {
  const JobsFeedScreen({super.key});

  @override
  State<JobsFeedScreen> createState() => _JobsFeedScreenState();
}

class _JobsFeedScreenState extends State<JobsFeedScreen> {
  String _selectedFilter = 'All';
  static const List<String> _fallbackCategories = [
    'Plumbing',
    'Electrical',
    'Cleaning',
    'AC Repair',
    'Carpentry',
    'Painting',
    'Appliance',
  ];

  bool _matchesCategoryFilter(String jobCategory, String filter) {
    final jobLower = jobCategory.toLowerCase().trim();
    final filterLower = filter.toLowerCase().trim();
    if (jobLower == filterLower ||
        jobLower.contains(filterLower) ||
        filterLower.contains(jobLower)) {
      return true;
    }
    const stemPairs = ['plumb', 'electr', 'clean', 'paint', 'carpent', 'garden'];
    for (final stem in stemPairs) {
      if (jobLower.contains(stem) && filterLower.contains(stem)) {
        return true;
      }
    }
    return false;
  }

  Future<void> _onRefresh() async {
    await HapticFeedback.lightImpact();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);

    return Scaffold(
      backgroundColor: c.bg,
      body: RefreshIndicator(
        onRefresh: _onRefresh,
        color: c.primary,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics(),
          ),
          slivers: [
            SliverAppBar(
              floating: true,
              pinned: true,
              snap: false,
              elevation: 0,
              scrolledUnderElevation: 0.5,
              automaticallyImplyLeading: false,
              backgroundColor: c.surface,
              title: Text(
                'Marketplace',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                  color: c.textPrimary,
                ),
              ),
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(56),
                child: Container(
                  height: 56,
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: c.border)),
                  ),
                  child: StreamBuilder<QuerySnapshot>(
                    stream: FirebaseFirestore.instance
                        .collection('categories')
                        .snapshots(),
                    builder: (context, catSnapshot) {
                      final dynamicCats = (catSnapshot.data?.docs ?? [])
                          .map((d) =>
                              ((d.data() as Map)['name'] ?? '').toString().trim())
                          .where((name) => name.isNotEmpty)
                          .toList();
                      final categoryNames = dynamicCats.isNotEmpty
                          ? dynamicCats
                          : _fallbackCategories;
                      final filters = ['All', ...categoryNames, 'High Pay'];

                      return ListView.separated(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 9,
                        ),
                        scrollDirection: Axis.horizontal,
                        itemCount: filters.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, index) {
                          final filter = filters[index];
                          final isSelected = _selectedFilter == filter;
                          return _FilterChip(
                            c: c,
                            label: filter,
                            isSelected: isSelected,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedFilter = filter);
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ),
            _JobFeedSliver(
              selectedFilter: _selectedFilter,
              matchesCategory: _matchesCategoryFilter,
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final AgentColors c;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.c,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? c.primary : c.surfaceElevated,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: isSelected ? c.primary : c.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (isSelected) ...[
              const Icon(Icons.check_rounded, color: Colors.white, size: 13),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : c.textSecondary,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                fontSize: 12.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _JobFeedSliver extends StatelessWidget {
  final String selectedFilter;
  final bool Function(String jobCategory, String filter) matchesCategory;

  const _JobFeedSliver({
    required this.selectedFilter,
    required this.matchesCategory,
  });

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return const SliverToBoxAdapter(child: SizedBox());

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('agents')
          .doc(userId)
          .snapshots(),
      builder: (context, agentSnap) {
        final agentData = agentSnap.hasData && agentSnap.data!.exists
            ? agentSnap.data!.data() as Map<String, dynamic>
            : <String, dynamic>{};

        final double? agentLat = (agentData['latitude'] as num?)?.toDouble();
        final double? agentLng = (agentData['longitude'] as num?)?.toDouble();

        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('serviceRequests')
              .where('status', whereIn: ['pending', 'pending_quote'])
              .orderBy('createdAt', descending: true)
              .limit(100)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting &&
                !snapshot.hasData) {
              return SliverPadding(
                padding: const EdgeInsets.all(16),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (_, __) => const JobSkeletonCard(),
                    childCount: 4,
                  ),
                ),
              );
            }

            if (snapshot.hasError) {
              return const SliverFillRemaining(
                child: _FeedEmptyState(
                  icon: Icons.error_outline_rounded,
                  message: 'Something went wrong',
                  subMessage: 'Pull to refresh and try again',
                ),
              );
            }

            var docs = snapshot.data?.docs ?? [];

            if (agentLat != null && agentLng != null) {
              docs = docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final double? jobLat = (data['latitude'] as num?)?.toDouble();
                final double? jobLng = (data['longitude'] as num?)?.toDouble();
                if (jobLat == null || jobLng == null) return false;
                final distance = Geolocator.distanceBetween(
                  agentLat,
                  agentLng,
                  jobLat,
                  jobLng,
                );
                return distance <= 5000;
              }).toList();
            }

            if (selectedFilter != 'All') {
              if (selectedFilter == 'High Pay') {
                docs = docs.where((doc) {
                  final price = ((doc.data() as Map)['price'] ?? 0) as num;
                  return price >= 500;
                }).toList();
              } else {
                docs = docs.where((doc) {
                  final cat = ((doc.data() as Map)['category'] ?? '') as String;
                  return matchesCategory(cat, selectedFilter);
                }).toList();
              }
            }

            if (docs.isEmpty) {
              return SliverFillRemaining(
                child: _FeedEmptyState(
                  icon: Icons.search_off_rounded,
                  message: selectedFilter == 'All'
                      ? 'No jobs available right now'
                      : 'No $selectedFilter jobs found',
                  subMessage: agentLat == null
                      ? 'Enable location permissions for nearby jobs'
                      : 'New jobs appear here in real time',
                ),
              );
            }

            return SliverPadding(
              padding: const EdgeInsets.all(16),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final doc = docs[index];
                  final data = doc.data() as Map<String, dynamic>;
                  return FeedJobCard(
                    jobData: data,
                    currentAgentId: userId,
                    agentLat: agentLat,
                    agentLng: agentLng,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            JobDetailsScreen(jobId: doc.id, jobData: data),
                      ),
                    ),
                  );
                }, childCount: docs.length),
              ),
            );
          },
        );
      },
    );
  }
}

class FeedJobCard extends StatelessWidget {
  final Map<String, dynamic> jobData;
  final VoidCallback onTap;
  final double? agentLat;
  final double? agentLng;
  final String? currentAgentId;

  const FeedJobCard({
    super.key,
    required this.jobData,
    required this.onTap,
    this.agentLat,
    this.agentLng,
    this.currentAgentId,
  });

  String _getDistanceLabel() {
    final lat = agentLat;
    final lng = agentLng;
    if (lat == null || lng == null) return '';
    final double? jobLat = (jobData['latitude'] as num?)?.toDouble();
    final double? jobLng = (jobData['longitude'] as num?)?.toDouble();
    if (jobLat == null || jobLng == null) return '';

    final meters = Geolocator.distanceBetween(lat, lng, jobLat, jobLng);

    if (meters < 1000) {
      return '${meters.toStringAsFixed(0)}m away';
    } else {
      return '${(meters / 1000).toStringAsFixed(1)}km away';
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);

    final String title = jobData['title'] ?? 'Untitled';
    final String category = jobData['category'] ?? 'General';
    final String address = jobData['address'] ?? 'No address';
    final String description = jobData['description'] ?? '';
    final double price = (jobData['price'] ?? 0).toDouble();
    final Timestamp? timestamp = jobData['createdAt'];
    final String? imageUrl = jobData['imageUrl'];
    final distanceLabel = _getDistanceLabel();
    final String preferredId =
        (jobData['preferredAgentId'] ?? '').toString().trim();
    final bool isDirect =
        currentAgentId != null && preferredId == currentAgentId;

    String timeAgo = 'Just now';
    if (timestamp != null) {
      final diff = DateTime.now().difference(timestamp.toDate());
      if (diff.inDays > 0) {
        timeAgo = '${diff.inDays}d ago';
      } else if (diff.inHours > 0) {
        timeAgo = '${diff.inHours}h ago';
      } else {
        timeAgo = '${diff.inMinutes}m ago';
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDirect ? c.primary.withValues(alpha: 0.48) : c.border,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (imageUrl != null && imageUrl.isNotEmpty)
                ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(18),
                  ),
                  child: Image.network(
                    imageUrl,
                    height: 156,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const SizedBox(),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: c.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  category.toUpperCase(),
                                  style: TextStyle(
                                    color: c.primary,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 10,
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ),
                              if (isDirect)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 9,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: c.teal.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    'DIRECT REQUEST',
                                    style: TextStyle(
                                      color: c.teal,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 10,
                                      letterSpacing: 0.5,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Row(
                          children: [
                            Icon(
                              Icons.access_time_rounded,
                              size: 11,
                              color: c.textMuted,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              timeAgo,
                              style: TextStyle(color: c.textMuted, fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 16.5,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        price > 0
                            ? Text(
                                '₹${price.toStringAsFixed(0)}',
                                style: TextStyle(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                  color: c.primary,
                                ),
                              )
                            : Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: c.amber.withValues(alpha: 0.14),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  'Needs Quote',
                                  style: TextStyle(
                                    color: c.amber,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 11.5,
                                  ),
                                ),
                              ),
                      ],
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Text(
                        description,
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 13,
                          height: 1.4,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: 14),
                    Divider(height: 1, color: c.border),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(
                          Icons.location_on_outlined,
                          size: 13,
                          color: c.textMuted,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            address,
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 12,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (distanceLabel.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.accentBlue.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              distanceLabel,
                              style: TextStyle(
                                color: c.accentBlue,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 13,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: c.primary,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            'View',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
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

class _FeedEmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String subMessage;

  const _FeedEmptyState({
    required this.icon,
    required this.message,
    required this.subMessage,
  });

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: c.surface,
                shape: BoxShape.circle,
                border: Border.all(color: c.border),
              ),
              child: Icon(icon, size: 42, color: c.textMuted),
            ),
            const SizedBox(height: 18),
            Text(
              message,
              style: TextStyle(
                color: c.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 16,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 6),
            Text(
              subMessage,
              style: TextStyle(color: c.textSecondary, fontSize: 13),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

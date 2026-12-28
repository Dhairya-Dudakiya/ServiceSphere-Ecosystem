import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:servicesphere/core/theme/app_theme.dart';
import 'package:servicesphere/core/widgets/shimmer_box.dart';
import 'package:servicesphere/features/booking/book_service_screen.dart';
import 'package:servicesphere/features/home/models/service_category_model.dart';

class AgentListScreen extends StatefulWidget {
  final String categoryName;
  final bool showBackButton;

  const AgentListScreen({
    super.key,
    this.categoryName = 'All',
    this.showBackButton = true,
  });

  @override
  State<AgentListScreen> createState() => _AgentListScreenState();
}

class _AgentListScreenState extends State<AgentListScreen> {
  late String _selectedCategory;

  @override
  void initState() {
    super.initState();
    _selectedCategory = widget.categoryName;
  }

  bool _matchesAgentCategory(Map<String, dynamic> data, String category) {
    if (category == 'All') return true;
    final target = category.toLowerCase().trim();
    final primaryCategory = (data['category'] ?? '').toString().toLowerCase();
    final skills = List<String>.from(data['skills'] ?? const [])
        .map((e) => e.toLowerCase())
        .toList();

    bool matchText(String value) {
      if (value.isEmpty) return false;
      if (value == target ||
          value.contains(target) ||
          target.contains(value)) {
        return true;
      }
      const stems = ['plumb', 'electr', 'clean', 'paint', 'carpent', 'garden'];
      for (final stem in stems) {
        if (value.contains(stem) && target.contains(stem)) return true;
      }
      return false;
    }

    if (matchText(primaryCategory)) return true;
    return skills.any(matchText);
  }

  void _showAgentProfileSheet(
    BuildContext context,
    String agentId,
    Map<String, dynamic> agentData,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final String name =
        (agentData['name'] ?? agentData['displayName'] ?? 'Service Professional')
            .toString();
    final String category = (agentData['category'] ?? 'General').toString();
    final double rating = (agentData['rating'] as num?)?.toDouble() ?? 5.0;
    final int totalJobs =
        (agentData['completedJobs'] ?? agentData['jobsCompleted'] ?? 0) as int;
    final String bio = (agentData['bio'] ?? '').toString().trim();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade400,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor:
                      Theme.of(context).colorScheme.primary.withValues(alpha: 0.12),
                  child: Text(
                    name.isNotEmpty ? name[0].toUpperCase() : 'A',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.verified,
                            size: 18,
                            color: Colors.blue,
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '$category • ★ ${rating.toStringAsFixed(1)} • $totalJobs jobs',
                        style: TextStyle(color: Colors.grey[500], fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (bio.isNotEmpty) ...[
              const SizedBox(height: 14),
              Text(
                bio,
                style: TextStyle(color: Colors.grey[600], fontSize: 13),
              ),
            ],
            const SizedBox(height: 18),
            const Text(
              'Recent Customer Reviews',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 8),
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('serviceRequests')
                  .where('agentId', isEqualTo: agentId)
                  .where('isRated', isEqualTo: true)
                  .limit(3)
                  .snapshots(),
              builder: (context, revSnap) {
                final reviews = revSnap.data?.docs ?? [];
                if (reviews.isEmpty) {
                  return Text(
                    'Verified partner — no written reviews yet.',
                    style: TextStyle(color: Colors.grey[500], fontSize: 12),
                  );
                }
                return Column(
                  children: reviews.map((doc) {
                    final r = doc.data() as Map<String, dynamic>;
                    final stars = (r['userRating'] as num?)?.toDouble() ?? 5.0;
                    final comment =
                        (r['userReview'] ?? 'Great service!').toString().trim();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: Colors.amber,
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            stars.toStringAsFixed(1),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              comment.isEmpty ? 'Rated service' : comment,
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[500],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(ctx);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => BookServiceScreen(
                        categoryName: _selectedCategory == 'All'
                            ? category
                            : _selectedCategory,
                        preferredAgentId: agentId,
                        preferredAgentName: name,
                      ),
                    ),
                  );
                },
                icon: const Icon(Icons.calendar_month_rounded),
                label: Text('Request $name'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        automaticallyImplyLeading: widget.showBackButton,
        title: Text(
          _selectedCategory == 'All'
              ? 'Verified Experts'
              : '$_selectedCategory Experts',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
        elevation: 0,
        backgroundColor: c.surface,
        foregroundColor: c.textPrimary,
        centerTitle: true,
      ),
      body: Column(
        children: [
          SizedBox(
            height: 54,
            child: StreamBuilder<List<ServiceCategory>>(
              stream: streamServiceCategories(),
              initialData: allServiceCategories,
              builder: (context, catSnap) {
                final catNames = [
                  'All',
                  ...(catSnap.data ?? allServiceCategories).map((c) => c.name),
                ];
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  scrollDirection: Axis.horizontal,
                  itemCount: catNames.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final cat = catNames[index];
                    final selected = _selectedCategory == cat;
                    return ChoiceChip(
                      label: Text(cat),
                      selected: selected,
                      onSelected: (_) =>
                          setState(() => _selectedCategory = cat),
                    );
                  },
                );
              },
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('agents')
                  .where('isVerified', isEqualTo: true)
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: 4,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, __) => const SkeletonBox(
                      height: 92,
                      borderRadius: BorderRadius.all(Radius.circular(18)),
                    ),
                  );
                }

                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                final allAgents = snapshot.data?.docs ?? [];
                final agentDocs = allAgents.where((doc) {
                  final data = doc.data() as Map<String, dynamic>;
                  return _matchesAgentCategory(data, _selectedCategory);
                }).toList();

                if (agentDocs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.search_off,
                          size: 64,
                          color: Colors.grey[300],
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _selectedCategory == 'All'
                              ? 'No verified experts found.'
                              : 'No $_selectedCategory experts found.',
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(16),
                  itemCount: agentDocs.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final doc = agentDocs[index];
                    final agentData = doc.data() as Map<String, dynamic>;
                    return AgentCard(
                      agentData: agentData,
                      onTap: () =>
                          _showAgentProfileSheet(context, doc.id, agentData),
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

class AgentCard extends StatelessWidget {
  final Map<String, dynamic> agentData;
  final VoidCallback onTap;

  const AgentCard({
    super.key,
    required this.agentData,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);
    final String name =
        (agentData['name'] ?? agentData['displayName'] ?? 'Service Professional')
            .toString();
    final String category = (agentData['category'] ?? 'General').toString();
    final double rating = (agentData['rating'] as num?)?.toDouble() ?? 5.0;
    final int totalJobs =
        (agentData['completedJobs'] ?? agentData['jobsCompleted'] ?? 0) as int;
    final String photoUrl = (agentData['photoUrl'] ?? '').toString();
    final bool isOnline = (agentData['isOnline'] as bool?) ?? false;

    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.border),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: c.border),
                    image: photoUrl.isNotEmpty
                        ? DecorationImage(
                            image: NetworkImage(photoUrl),
                            fit: BoxFit.cover,
                          )
                        : null,
                    color: c.primary.withValues(alpha: 0.14),
                  ),
                  child: photoUrl.isEmpty
                      ? Center(
                          child: Text(
                            name.isNotEmpty ? name[0].toUpperCase() : 'A',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: c.primary,
                            ),
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              name,
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color: c.textPrimary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.verified_rounded,
                            size: 16,
                            color: c.accentBlue,
                          ),
                          if (isOnline) ...[
                            const SizedBox(width: 6),
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                color: c.emerald,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 5),
                      Row(
                        children: [
                          Icon(Icons.star_rounded, size: 15, color: c.amber),
                          const SizedBox(width: 4),
                          Text(
                            rating.toStringAsFixed(1),
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              '• $category • $totalJobs jobs',
                              style: TextStyle(
                                color: c.textSecondary,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: c.textMuted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

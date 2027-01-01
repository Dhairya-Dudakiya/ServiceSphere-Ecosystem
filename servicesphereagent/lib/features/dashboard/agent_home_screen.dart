import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

import 'package:servicesphereagent/core/services/agent_notification_service.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';
import 'package:servicesphereagent/core/widgets/shimmer_box.dart';
import 'package:servicesphereagent/features/auth/screens/agent_profile_setup_screen.dart';
import 'package:servicesphereagent/features/auth/services/auth_services.dart';
import 'package:servicesphereagent/features/jobs/screens/job_details_screen.dart';
import 'package:servicesphereagent/features/jobs/screens/my_active_jobs_screen.dart';
import 'package:servicesphereagent/features/jobs/screens/my_completed_jobs_screen.dart';
import 'package:servicesphereagent/features/jobs/screens/job_feed_screen.dart';
import 'package:servicesphereagent/features/jobs/screens/partner_jobs_screen.dart';
import 'package:servicesphereagent/features/profile/screens/agent_profile_screen.dart';
import 'package:servicesphereagent/features/wallet/screens/wallet_screen.dart';
import 'package:servicesphereagent/features/notification/agent_notification_screen.dart';

class AgentHomeScreen extends StatefulWidget {
  const AgentHomeScreen({super.key});

  @override
  State<AgentHomeScreen> createState() => _AgentHomeScreenState();
}

class _AgentHomeScreenState extends State<AgentHomeScreen>
    with WidgetsBindingObserver {
  final User? _user = FirebaseAuth.instance.currentUser;
  int _selectedIndex = 0;

  double _agentRating = 0.0;

  StreamSubscription<Position>? _locationSubscription;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _openJobsAlertSub;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>?
      _assignedJobsAlertSub;
  bool _hasLoadedOpenJobs = false;
  bool _hasLoadedAssignedJobs = false;
  final Map<String, String> _assignedJobStatuses = {};
  final Map<String, String> _assignedPaymentStatuses = {};
  DateTime _lastResumedAt = DateTime.now();

  bool get _isForegroundReady {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return false;
    return DateTime.now().difference(_lastResumedAt) >=
        const Duration(seconds: 3);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadAgentRating();
    _startLocationUpdates();
    AgentNotificationService().initNotifications();
    _listenForJobAlerts();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _lastResumedAt = DateTime.now();
      AgentNotificationService().syncToken();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _locationSubscription?.cancel();
    _openJobsAlertSub?.cancel();
    _assignedJobsAlertSub?.cancel();
    super.dispose();
  }

  void _listenForJobAlerts() {
    final user = _user;
    if (user == null) return;

    _openJobsAlertSub = FirebaseFirestore.instance
        .collection('serviceRequests')
        .where('status', whereIn: ['pending', 'pending_quote'])
        .snapshots()
        .listen((snapshot) {
          if (!_hasLoadedOpenJobs) {
            _hasLoadedOpenJobs = true;
            return;
          }
          for (final change in snapshot.docChanges) {
            if (change.type != DocumentChangeType.added) continue;
            final data = change.doc.data() ?? <String, dynamic>{};
            final preferredId = data['preferredAgentId']?.toString() ?? '';
            if (preferredId.isNotEmpty && preferredId != user.uid) {
              continue;
            }
            final title = (data['title'] ?? 'New Service Request').toString();
            final bool isDirect = preferredId == user.uid;
            if (_isForegroundReady) {
              AgentNotificationService().showSystemAlert(
                title: isDirect ? 'Direct Request For You!' : 'New Job Available',
                body: '$title • Tap to view & quote',
                jobId: change.doc.id,
                dedupKey: '${change.doc.id}|new_job',
              );
            }
          }
        });

    _assignedJobsAlertSub = FirebaseFirestore.instance
        .collection('serviceRequests')
        .where('agentId', isEqualTo: user.uid)
        .snapshots()
        .listen((snapshot) {
          if (!_hasLoadedAssignedJobs) {
            for (final doc in snapshot.docs) {
              final data = doc.data();
              _assignedJobStatuses[doc.id] = (data['status'] ?? '').toString();
              _assignedPaymentStatuses[doc.id] =
                  (data['paymentStatus'] ?? '').toString();
            }
            _hasLoadedAssignedJobs = true;
            return;
          }

          for (final change in snapshot.docChanges) {
            final data = change.doc.data() ?? <String, dynamic>{};
            final jobId = change.doc.id;
            final newStatus = (data['status'] ?? '').toString();
            final newPaymentStatus = (data['paymentStatus'] ?? '').toString();
            final title = (data['title'] ?? 'Job').toString();

            final prevStatus = _assignedJobStatuses[jobId];
            final prevPaymentStatus = _assignedPaymentStatuses[jobId];

            if ((change.type == DocumentChangeType.added ||
                    (prevStatus != null && prevStatus != newStatus)) &&
                newStatus == 'accepted') {
              if (_isForegroundReady) {
                AgentNotificationService().showSystemAlert(
                  title: 'Quote Accepted!',
                  body:
                      "${data['customerName'] ?? 'Customer'} confirmed '$title'.",
                  jobId: jobId,
                  dedupKey: '$jobId|quote_accepted',
                );
              }
            } else if (prevPaymentStatus != null &&
                prevPaymentStatus != 'paid' &&
                newPaymentStatus == 'paid') {
              if (_isForegroundReady) {
                AgentNotificationService().showSystemAlert(
                  title: 'Customer Paid!',
                  body: "Payment verified for '$title'. Ask for Completion OTP.",
                  jobId: jobId,
                  dedupKey: '$jobId|payment_received',
                );
              }
            }

            _assignedJobStatuses[jobId] = newStatus;
            _assignedPaymentStatuses[jobId] = newPaymentStatus;
          }
        });
  }

  Future<void> _loadAgentRating() async {
    final user = _user;
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('agents')
          .doc(user.uid)
          .get();
      if (doc.exists && mounted) {
        setState(() {
          _agentRating = (doc.data()?['rating'] ?? 0.0).toDouble();
        });
      }
    } catch (e) {
      debugPrint('Error loading agent rating: $e');
    }
  }

  Future<void> _startLocationUpdates() async {
    final user = _user;
    if (user == null) return;

    try {
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) return;
      }
      if (permission == LocationPermission.deniedForever) return;

      _locationSubscription =
          Geolocator.getPositionStream(
            locationSettings: const LocationSettings(
              accuracy: LocationAccuracy.high,
              distanceFilter: 50,
            ),
          ).listen((Position position) {
            FirebaseFirestore.instance
                .collection('agents')
                .doc(user.uid)
                .update({
                  'latitude': position.latitude,
                  'longitude': position.longitude,
                  'locationUpdatedAt': DateTime.now().millisecondsSinceEpoch,
                });
          });
    } catch (e) {
      debugPrint('Location error: $e');
    }
  }

  Future<void> _toggleOnlineStatus(bool newValue) async {
    final user = _user;
    if (user == null) return;
    await HapticFeedback.selectionClick();
    try {
      await FirebaseFirestore.instance
          .collection('agents')
          .doc(user.uid)
          .update({'isOnline': newValue});
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error: $e')));
      }
    }
  }

  Future<void> _onRefresh() async {
    await HapticFeedback.lightImpact();
    await _loadAgentRating();
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    final rawName = _user?.displayName?.split(' ').first ?? '';
    final displayName = rawName.trim().isNotEmpty ? rawName.trim() : 'Partner';
    final photoUrl = _user?.photoURL ?? '';

    final pages = [
      _buildDashboard(c, displayName, photoUrl),
      const JobsFeedScreen(),
      const PartnerJobsScreen(),
      const AgentProfileScreen(),
    ];

    return PopScope(
      canPop: _selectedIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _selectedIndex != 0) {
          setState(() => _selectedIndex = 0);
        }
      },
      child: Scaffold(
        backgroundColor: c.bg,
        body: IndexedStack(index: _selectedIndex, children: pages),
        bottomNavigationBar: _buildNavBar(c),
      ),
    );
  }

  Widget _buildNavBar(AgentColors c) {
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.border)),
      ),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          backgroundColor: c.surface,
          indicatorColor: c.primary.withValues(alpha: 0.14),
          surfaceTintColor: Colors.transparent,
          labelTextStyle: WidgetStateProperty.resolveWith((states) {
            final isSelected = states.contains(WidgetState.selected);
            return TextStyle(
              color: isSelected ? c.primary : c.textSecondary,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              fontSize: 11.5,
            );
          }),
        ),
        child: NavigationBar(
          height: 68,
          selectedIndex: _selectedIndex,
          onDestinationSelected: (index) {
            if (index == _selectedIndex) return;
            HapticFeedback.selectionClick();
            setState(() => _selectedIndex = index);
          },
          destinations: [
            NavigationDestination(
              icon: Icon(Icons.dashboard_outlined, color: c.textSecondary),
              selectedIcon: Icon(Icons.dashboard_rounded, color: c.primary),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.work_outline_rounded, color: c.textSecondary),
              selectedIcon: Icon(Icons.work_rounded, color: c.primary),
              label: 'Market',
            ),
            NavigationDestination(
              icon: _PartnerActiveBadgeIcon(
                userId: _user?.uid,
                color: c.textSecondary,
                selected: false,
              ),
              selectedIcon: _PartnerActiveBadgeIcon(
                userId: _user?.uid,
                color: c.primary,
                selected: true,
              ),
              label: 'My Jobs',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline_rounded, color: c.textSecondary),
              selectedIcon: Icon(Icons.person_rounded, color: c.primary),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboard(
    AgentColors c,
    String displayName,
    String photoUrl,
  ) {
    final user = _user;
    if (user == null) {
      return const Center(child: Text('Please log in to continue.'));
    }

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('agents')
          .doc(user.uid)
          .snapshots(),
      builder: (context, snapshot) {
        final agentData = snapshot.hasData && snapshot.data!.exists
            ? snapshot.data!.data() as Map<String, dynamic>
            : <String, dynamic>{};

        final bool isOnline = agentData['isOnline'] ?? false;
        final double totalEarnings =
            (agentData['totalEarnings'] ?? 0.0).toDouble();
        final profileStatus = PartnerProfileStatus.fromMap(agentData);
        final firstAgentName =
            (agentData['name'] ?? '').toString().trim().split(' ').first;
        final liveDisplayName =
            firstAgentName.isNotEmpty ? firstAgentName : displayName;

        return RefreshIndicator(
          onRefresh: _onRefresh,
          color: c.primary,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(
              parent: BouncingScrollPhysics(),
            ),
            slivers: [
              _buildAppBar(
                c: c,
                userId: user.uid,
                displayName: liveDisplayName,
                photoUrl: photoUrl,
                isOnline: isOnline,
                hasProfileReminder: profileStatus.hasPendingDetails,
              ),
              if (profileStatus.hasPendingDetails)
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                  sliver: SliverToBoxAdapter(
                    child: _PartnerProfileReminderCard(
                      c: c,
                      remainingItems: profileStatus.remainingItems,
                      onCompleteTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AgentProfileSetupScreen(
                            isPostSkipEdit: true,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                sliver: SliverToBoxAdapter(
                  child: _EarningsCard(
                    c: c,
                    totalEarnings: totalEarnings,
                    agentRating: _agentRating,
                    userId: user.uid,
                    onActiveJobsTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MyActiveJobsScreen(),
                      ),
                    ),
                    onCompletedJobsTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const MyCompletedJobsScreen(),
                      ),
                    ),
                    onEarningsTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const WalletScreen()),
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: _PartnerActiveVisitBanner(userId: user.uid, colors: c),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 26, 16, 12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'New Opportunities',
                        style: TextStyle(
                          fontSize: 17.5,
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                        ),
                      ),
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          setState(() => _selectedIndex = 1);
                        },
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 4,
                          ),
                          child: Text(
                            'See All',
                            style: TextStyle(
                              fontSize: 13,
                              color: c.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: _NearbyJobsSliver(userId: user.uid),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 36)),
            ],
          ),
        );
      },
    );
  }

  SliverAppBar _buildAppBar({
    required AgentColors c,
    required String userId,
    required String displayName,
    required String photoUrl,
    required bool isOnline,
    required bool hasProfileReminder,
  }) {
    return SliverAppBar(
      floating: true,
      pinned: true,
      snap: false,
      elevation: 0,
      scrolledUnderElevation: 0.5,
      automaticallyImplyLeading: false,
      backgroundColor: c.surface,
      title: Row(
        children: [
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _selectedIndex = 3);
            },
            child: CircleAvatar(
              radius: 20,
              backgroundColor: c.primary.withValues(alpha: 0.14),
              backgroundImage:
                  photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
              child: photoUrl.isEmpty
                  ? Text(
                      displayName[0].toUpperCase(),
                      style: TextStyle(
                        color: c.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    )
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Hello, $displayName',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16.5,
                    color: c.textPrimary,
                    height: 1.15,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: BoxDecoration(
                        color: isOnline ? c.primary : c.textMuted,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isOnline ? 'Online & Ready' : 'Offline',
                      style: TextStyle(
                        color: isOnline ? c.primary : c.textSecondary,
                        fontWeight: FontWeight.w700,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        Transform.scale(
          scale: 0.8,
          child: Switch(
            value: isOnline,
            activeThumbColor: c.primary,
            activeTrackColor: c.primary.withValues(alpha: 0.28),
            inactiveThumbColor: c.textMuted,
            inactiveTrackColor: c.surfaceElevated,
            onChanged: _toggleOnlineStatus,
          ),
        ),
        StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('serviceRequests')
              .where('agentId', isEqualTo: userId)
              .snapshots(),
          builder: (context, snapshot) {
            bool hasNotifications = false;

            if (snapshot.hasData) {
              final docs = snapshot.data!.docs;
              hasNotifications = docs.any((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final status = data['status'] ?? '';
                final isHidden = data['isHiddenFromAgent'] == true;
                return !isHidden &&
                    (status == 'accepted' ||
                        status == 'in_progress' ||
                        status == 'completed');
              });
            }

            return Stack(
              alignment: Alignment.center,
              children: [
                IconButton(
                  icon: Icon(
                    Icons.notifications_none_rounded,
                    size: 24,
                    color: c.textPrimary,
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => const AgentNotificationScreen(),
                      ),
                    );
                  },
                ),
                if (hasNotifications || hasProfileReminder)
                  Positioned(
                    right: 11,
                    top: 11,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: c.red,
                        shape: BoxShape.circle,
                        border: Border.all(color: c.surface, width: 1.5),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(width: 6),
      ],
    );
  }
}

class _PartnerProfileReminderCard extends StatelessWidget {
  final AgentColors c;
  final List<String> remainingItems;
  final VoidCallback onCompleteTap;

  const _PartnerProfileReminderCard({
    required this.c,
    required this.remainingItems,
    required this.onCompleteTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.amber.withValues(alpha: c.isDark ? 0.12 : 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: c.amber.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: c.amber.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.notifications_active_rounded,
                  size: 18,
                  color: c.amber,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Finish Partner Setup',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    Text(
                      'Still needed: ${remainingItems.join(', ')}',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: c.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerRight,
            child: ElevatedButton.icon(
              onPressed: onCompleteTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: c.primary,
                foregroundColor: Colors.white,
                elevation: 0,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: const Icon(Icons.edit_note_rounded, size: 17),
              label: const Text(
                'Complete Details',
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w800),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PartnerActiveBadgeIcon extends StatelessWidget {
  final String? userId;
  final Color color;
  final bool selected;

  const _PartnerActiveBadgeIcon({
    required this.userId,
    required this.color,
    required this.selected,
  });

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      selected ? Icons.assignment_rounded : Icons.assignment_outlined,
      color: color,
    );
    if (userId == null) return icon;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .where('agentId', isEqualTo: userId)
          .where('status', whereIn: ['accepted', 'in_progress'])
          .snapshots(),
      builder: (context, snapshot) {
        final count = snapshot.data?.docs.length ?? 0;
        if (count <= 0) return icon;
        return Badge.count(count: count, child: icon);
      },
    );
  }
}

class _PartnerActiveVisitBanner extends StatelessWidget {
  final String userId;
  final AgentColors colors;

  const _PartnerActiveVisitBanner({
    required this.userId,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .where('agentId', isEqualTo: userId)
          .where('status', whereIn: ['accepted', 'in_progress'])
          .limit(1)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        if (docs.isEmpty) return const SizedBox.shrink();

        final doc = docs.first;
        final data = doc.data() as Map<String, dynamic>;
        final title = (data['title'] ?? 'Active Visit').toString();
        final status = (data['status'] ?? '').toString();
        final paymentStatus = (data['paymentStatus'] ?? '').toString();
        final Color accent = status == 'accepted'
            ? colors.accentBlue
            : (paymentStatus == 'paid' ? colors.primary : colors.amber);
        final String hint = status == 'accepted'
            ? 'Verify Start Code with customer on arrival'
            : (paymentStatus == 'paid'
                ? 'Customer paid · Verify Completion Code'
                : 'Visit in progress · Tap to manage');

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Material(
            color: accent.withValues(alpha: colors.isDark ? 0.16 : 0.08),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) =>
                      JobDetailsScreen(jobId: doc.id, jobData: data),
                ),
              ),
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: accent.withValues(alpha: 0.35)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: accent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.handyman_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ACTIVE JOB · $title',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                              color: accent,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            hint,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: colors.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 14,
                      color: accent,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _EarningsCard extends StatelessWidget {
  final AgentColors c;
  final double totalEarnings;
  final double agentRating;
  final String userId;
  final VoidCallback onActiveJobsTap;
  final VoidCallback onCompletedJobsTap;
  final VoidCallback onEarningsTap;

  const _EarningsCard({
    required this.c,
    required this.totalEarnings,
    required this.agentRating,
    required this.userId,
    required this.onActiveJobsTap,
    required this.onCompletedJobsTap,
    required this.onEarningsTap,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .where('agentId', isEqualTo: userId)
          .where('status', whereIn: ['accepted', 'in_progress', 'completed'])
          .snapshots(),
      builder: (context, snapshot) {
        int activeJobs = 0;
        int completedJobs = 0;

        if (snapshot.hasData) {
          for (final doc in snapshot.data!.docs) {
            final data = doc.data() as Map<String, dynamic>;
            final status = data['status'] ?? '';
            if (status == 'accepted' || status == 'in_progress') {
              activeJobs++;
            } else if (status == 'completed') {
              completedJobs++;
            }
          }
        }

        return Column(
          children: [
            Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(22),
              child: InkWell(
                onTap: onEarningsTap,
                borderRadius: BorderRadius.circular(22),
                child: Ink(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF059669), Color(0xFF0D9488)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(22),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Total Earnings',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '₹${NumberFormat('#,##0').format(totalEarnings)}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.6,
                              ),
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 11,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.account_balance_wallet_outlined,
                                    color: Colors.white,
                                    size: 13,
                                  ),
                                  SizedBox(width: 5),
                                  Text(
                                    'Open Wallet & Payouts',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(15),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.16),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.currency_rupee_rounded,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _StatCard(
                      c: c,
                      label: 'Active',
                      value: activeJobs.toString(),
                      icon: Icons.run_circle_outlined,
                      iconColor: c.accentBlue,
                      onTap: onActiveJobsTap,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      c: c,
                      label: 'Done',
                      value: completedJobs.toString(),
                      icon: Icons.check_circle_outline_rounded,
                      iconColor: c.primary,
                      onTap: onCompletedJobsTap,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _StatCard(
                      c: c,
                      label: 'Rating',
                      value: agentRating.toStringAsFixed(1),
                      icon: Icons.star_rounded,
                      iconColor: c.amber,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  final AgentColors c;
  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;
  final VoidCallback? onTap;

  const _StatCard({
    required this.c,
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 15, horizontal: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.border),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 19),
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: c.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: c.textSecondary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NearbyJobsSliver extends StatelessWidget {
  final String userId;

  const _NearbyJobsSliver({required this.userId});

  @override
  Widget build(BuildContext context) {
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
              .limit(50)
              .snapshots(),
          builder: (context, jobSnap) {
            if (jobSnap.connectionState == ConnectionState.waiting &&
                !jobSnap.hasData) {
              return const SliverToBoxAdapter(
                child: Column(
                  children: [
                    JobSkeletonCard(),
                    JobSkeletonCard(),
                  ],
                ),
              );
            }

            if (jobSnap.hasError) {
              return const SliverToBoxAdapter(
                child: _EmptyJobState(
                  icon: Icons.error_outline_rounded,
                  message: 'Could not load jobs',
                  subMessage: 'Check your connection and try again',
                ),
              );
            }

            var docs = jobSnap.data?.docs ?? [];

            if (agentLat != null && agentLng != null) {
              docs = docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final double? jobLat = (data['latitude'] as num?)?.toDouble();
                final double? jobLng = (data['longitude'] as num?)?.toDouble();
                if (jobLat == null || jobLng == null) return false;

                final distanceMeters = Geolocator.distanceBetween(
                  agentLat,
                  agentLng,
                  jobLat,
                  jobLng,
                );
                return distanceMeters <= 5000;
              }).toList();
            }

            if (docs.isEmpty) {
              return SliverToBoxAdapter(
                child: _EmptyJobState(
                  icon: Icons.location_searching_rounded,
                  message: 'No nearby jobs right now',
                  subMessage: agentLat == null
                      ? 'Enable location to see jobs near you'
                      : 'Check back soon — new requests appear here',
                ),
              );
            }

            return SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final doc = docs[index];
                final data = doc.data() as Map<String, dynamic>;
                return JobCardWidget(
                  jobData: data,
                  currentAgentId: userId,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          JobDetailsScreen(jobId: doc.id, jobData: data),
                    ),
                  ),
                );
              }, childCount: docs.length),
            );
          },
        );
      },
    );
  }
}

class _EmptyJobState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String subMessage;

  const _EmptyJobState({
    required this.icon,
    required this.message,
    required this.subMessage,
  });

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);
    return Container(
      padding: const EdgeInsets.all(36),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      alignment: Alignment.center,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: c.surfaceElevated,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 36, color: c.textMuted),
          ),
          const SizedBox(height: 14),
          Text(
            message,
            style: TextStyle(
              color: c.textPrimary,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subMessage,
            style: TextStyle(color: c.textSecondary, fontSize: 13),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

class JobCardWidget extends StatelessWidget {
  final Map<String, dynamic> jobData;
  final VoidCallback onTap;
  final String? currentAgentId;

  const JobCardWidget({
    super.key,
    required this.jobData,
    required this.onTap,
    this.currentAgentId,
  });

  @override
  Widget build(BuildContext context) {
    final c = AgentColors.of(context);

    final String category = (jobData['category'] ?? 'General').toString();
    final String title = jobData['title'] ?? 'Untitled Job';
    final String address = jobData['address'] ?? 'No location';
    final double price = (jobData['price'] ?? 0).toDouble();
    final Timestamp? timestamp = jobData['createdAt'];
    final Timestamp? scheduledTime = jobData['scheduledTime'];
    final String preferredId =
        (jobData['preferredAgentId'] ?? '').toString().trim();
    final bool isDirect =
        currentAgentId != null && preferredId == currentAgentId;

    String timeDisplay = 'Just now';
    if (scheduledTime != null) {
      timeDisplay = DateFormat('MMM d, h:mm a').format(scheduledTime.toDate());
    } else if (timestamp != null) {
      final diff = DateTime.now().difference(timestamp.toDate());
      if (diff.inDays > 0) {
        timeDisplay = '${diff.inDays}d ago';
      } else if (diff.inHours > 0) {
        timeDisplay = '${diff.inHours}h ago';
      } else {
        timeDisplay = '${diff.inMinutes}m ago';
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isDirect ? c.primary.withValues(alpha: 0.45) : c.border,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: c.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.work_outline_rounded,
                    color: c.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: c.surfaceElevated,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              category.toUpperCase(),
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: c.textSecondary,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                          if (isDirect)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: c.primary.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'DIRECT REQUEST',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                  color: c.primary,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: c.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: c.textMuted,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              address,
                              style: TextStyle(
                                fontSize: 12,
                                color: c.textSecondary,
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
                const SizedBox(width: 10),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.access_time_rounded,
                          size: 11,
                          color: c.textMuted,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          timeDisplay,
                          style: TextStyle(fontSize: 11, color: c.textMuted),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    price > 0
                        ? Text(
                            '₹${price.toStringAsFixed(0)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 17,
                              color: c.primary,
                            ),
                          )
                        : Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: c.amber.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              'Send Quote',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                                color: c.amber,
                              ),
                            ),
                          ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

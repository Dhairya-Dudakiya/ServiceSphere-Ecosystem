import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

// --- FEATURE IMPORTS ---
import 'package:servicesphere/core/services/notification_service.dart';
import 'package:servicesphere/core/theme/app_theme.dart';
import 'package:servicesphere/core/widgets/shimmer_box.dart';
import 'package:servicesphere/features/booking/book_service_screen.dart';
import 'package:servicesphere/features/home/models/service_category_model.dart';
import 'package:servicesphere/features/home/screens/agent_list_screen.dart';
import 'package:servicesphere/features/home/screens/all_categories_screen.dart';
import 'package:servicesphere/features/jobs/screens/my_bookings_screen.dart';
import 'package:servicesphere/features/jobs/widgets/booking_card.dart';
import 'package:servicesphere/features/notification/notification_screen.dart';
import 'package:servicesphere/features/profile/screens/profile_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final User? _user = FirebaseAuth.instance.currentUser;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  int _selectedIndex = 0;
  String _searchQuery = '';

  final Map<String, String> _previousStatuses = {};
  final Map<String, int> _previousQuoteCounts = {};
  final Map<String, String> _previousPaymentStatuses = {};
  StreamSubscription? _jobListener;

  late final Razorpay _razorpay;
  String? _processingPaymentJobId;
  bool _checkoutWentToBackground = false;
  Timer? _checkoutWatchdogTimer;

  static const String _razorpayKey = 'rzp_test_SgeGtd2j5DHeOf';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);

    _searchController.addListener(_onSearchChanged);
    _listenForJobUpdates();
    _checkAndShowWelcome();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _checkoutWatchdogTimer?.cancel();
    _razorpay.clear();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _scrollController.dispose();
    _jobListener?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_processingPaymentJobId == null) return;

    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _checkoutWentToBackground = true;
      _checkoutWatchdogTimer?.cancel();
    } else if (state == AppLifecycleState.resumed &&
        _checkoutWentToBackground) {
      _checkoutWatchdogTimer?.cancel();
      _checkoutWatchdogTimer = Timer(const Duration(seconds: 2), () {
        if (mounted && _processingPaymentJobId != null) {
          setState(() {
            _processingPaymentJobId = null;
            _checkoutWentToBackground = false;
          });
        }
      });
    }
  }

  void _clearPaymentState() {
    _checkoutWatchdogTimer?.cancel();
    _checkoutWentToBackground = false;
    if (mounted) {
      setState(() => _processingPaymentJobId = null);
    } else {
      _processingPaymentJobId = null;
    }
  }

  void _startOnlinePayment({
    required String jobId,
    required String title,
    required double price,
  }) {
    if (_processingPaymentJobId != null) return;

    final int amountInPaise = (price * 100).round();
    if (amountInPaise < 100) {
      _showStatusSnackBar(
        message: 'Invalid payment amount (minimum ₹1).',
        color: Colors.red,
        icon: Icons.error_outline_rounded,
      );
      return;
    }

    if (kIsWeb ||
        (defaultTargetPlatform != TargetPlatform.android &&
            defaultTargetPlatform != TargetPlatform.iOS)) {
      _showStatusSnackBar(
        message: 'Online Razorpay checkout is only supported on Android/iOS.',
        color: Colors.orange,
        icon: Icons.info_outline_rounded,
      );
      return;
    }

    final rawPhone = FirebaseAuth.instance.currentUser?.phoneNumber?.trim();
    final rawEmail = FirebaseAuth.instance.currentUser?.email?.trim();
    final String userPhone =
        (rawPhone != null && rawPhone.isNotEmpty) ? rawPhone : '9999999999';
    final String userEmail = (rawEmail != null && rawEmail.isNotEmpty)
        ? rawEmail
        : 'customer@servicesphere.com';
    final String descriptionTitle =
        title.trim().isNotEmpty ? title.trim() : 'Service Booking';

    setState(() {
      _processingPaymentJobId = jobId;
      _checkoutWentToBackground = false;
    });

    _checkoutWatchdogTimer?.cancel();
    _checkoutWatchdogTimer = Timer(const Duration(seconds: 6), () {
      if (mounted &&
          _processingPaymentJobId == jobId &&
          !_checkoutWentToBackground) {
        _clearPaymentState();
        _showStatusSnackBar(
          message: 'Could not open payment gateway. Please try again.',
          color: Colors.red,
          icon: Icons.error_outline_rounded,
        );
      }
    });

    final options = <String, dynamic>{
      'key': _razorpayKey,
      'amount': amountInPaise,
      'currency': 'INR',
      'name': 'ServiceSphere',
      'description': 'Payment for $descriptionTitle',
      'timeout': 120,
      'theme': {'color': '#0F172A'},
      'prefill': {'contact': userPhone, 'email': userEmail},
      'retry': {'enabled': true, 'max_count': 1},
      'modal': {'confirm_close': true, 'animation': true},
      'notes': {'jobId': jobId},
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      debugPrint('Error opening Razorpay: $e');
      _clearPaymentState();
      if (mounted) {
        _showStatusSnackBar(
          message: 'Could not launch payment gateway: $e',
          color: Colors.red,
          icon: Icons.error_outline_rounded,
        );
      }
    }
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse response) async {
    final jobId = _processingPaymentJobId;
    _clearPaymentState();
    if (jobId == null) return;

    try {
      await FirebaseFirestore.instance
          .collection('serviceRequests')
          .doc(jobId)
          .update({
        'paymentStatus': 'paid',
        'paymentMethod': 'online',
        'razorpayPaymentId': response.paymentId ?? '',
      });
      if (mounted) {
        _showStatusSnackBar(
          message: 'Payment Successful!',
          color: Colors.green,
          icon: Icons.check_circle_rounded,
        );
      }
    } catch (e) {
      debugPrint('Error updating payment status: $e');
      if (mounted) {
        _showStatusSnackBar(
          message:
              'Payment captured (${response.paymentId ?? ''}), updating status failed. Please refresh.',
          color: Colors.orange,
          icon: Icons.warning_amber_rounded,
        );
      }
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    _clearPaymentState();
    if (!mounted) return;
    final msg = (response.message != null && response.message!.trim().isNotEmpty)
        ? response.message!.trim()
        : 'Payment cancelled or failed.';
    _showStatusSnackBar(
      message: 'Payment Failed: $msg',
      color: Colors.red,
      icon: Icons.error_outline_rounded,
    );
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    _clearPaymentState();
    if (!mounted) return;
    _showStatusSnackBar(
      message: 'External Wallet Selected: ${response.walletName ?? 'Wallet'}',
      color: Colors.blue,
      icon: Icons.account_balance_wallet_rounded,
    );
  }

  void _onSearchChanged() {
    final query = _searchController.text.toLowerCase().trim();
    if (query != _searchQuery) {
      setState(() => _searchQuery = query);
    }
  }

  Future<void> _checkAndShowWelcome() async {
    final user = _user;
    if (user == null) return;
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (!userDoc.exists) return;
      final data = userDoc.data();
      final hasSeenWelcome = data?['hasSeenWelcome'] ?? false;

      if (!hasSeenWelcome) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(user.uid)
            .update({'hasSeenWelcome': true});
        await Future.delayed(const Duration(seconds: 2));
        if (!mounted) return;
        try {
          await NotificationService().showLocalNotification(
            const RemoteMessage(
              notification: RemoteNotification(
                title: 'Welcome to Service Sphere! 🚀',
                body:
                    'Book your first service today and get premium support. 🛠️✨',
              ),
            ),
          );
        } catch (e) {
          debugPrint('Welcome notification error: $e');
        }
      }
    } catch (e) {
      debugPrint('Error checking welcome flag: $e');
    }
  }

  void _listenForJobUpdates() {
    final user = _user;
    if (user == null) return;

    _jobListener = FirebaseFirestore.instance
        .collection('serviceRequests')
        .where('customerId', isEqualTo: user.uid)
        .snapshots()
        .listen((snapshot) {
      if (!mounted) return;

      for (final change in snapshot.docChanges) {
        final data = change.doc.data();
        if (data == null) continue;
        final jobId = change.doc.id;
        final newStatus = (data['status'] ?? '').toString();
        final int newQuoteCount = (data['quoteCount'] as num?)?.toInt() ?? 0;
        final String newPaymentStatus =
            (data['paymentStatus'] ?? 'pending').toString();

        if (change.type == DocumentChangeType.added) {
          _previousStatuses[jobId] = newStatus;
          _previousQuoteCounts[jobId] = newQuoteCount;
          _previousPaymentStatuses[jobId] = newPaymentStatus;
          continue;
        }
        if (change.type != DocumentChangeType.modified) continue;

        final String title = (data['title'] ?? 'Service').toString();
        final String? previousStatus = _previousStatuses[jobId];
        final int previousQuoteCount =
            _previousQuoteCounts[jobId] ?? newQuoteCount;
        final String? previousPaymentStatus =
            _previousPaymentStatuses[jobId];

        if (newQuoteCount > previousQuoteCount) {
          _showStatusSnackBar(
            message: "New quote received for '$title'",
            color: Colors.indigo,
            icon: Icons.attach_money,
          );
          NotificationService().showSystemAlert(
            title: 'New Quote Received!',
            body: "An agent submitted a quote for '$title'. Tap to review.",
            jobId: jobId,
          );
        } else if (previousStatus != null && previousStatus != newStatus) {
          if (newStatus == 'accepted') {
            _showStatusSnackBar(
              message: "Agent accepted: '$title'",
              color: Colors.green,
              icon: Icons.check_circle,
            );
            NotificationService().showSystemAlert(
              title: 'Agent Assigned!',
              body:
                  "${data['agentName'] ?? 'An agent'} is confirmed for '$title'.",
              jobId: jobId,
            );
          } else if (newStatus == 'pending_approval') {
            _showStatusSnackBar(
              message: "New quote received for '$title'",
              color: Colors.indigo,
              icon: Icons.attach_money,
            );
            NotificationService().showSystemAlert(
              title: 'New Quote Received!',
              body: "Check '$title' to accept or decline the quote.",
              jobId: jobId,
            );
          } else if (newStatus == 'in_progress') {
            NotificationService().showSystemAlert(
              title: 'Service Started',
              body: "Work on '$title' has begun.",
              jobId: jobId,
            );
          } else if (newStatus == 'completed') {
            _showStatusSnackBar(
              message: "Job completed: '$title'",
              color: Colors.teal,
              icon: Icons.task_alt_rounded,
            );
            NotificationService().showSystemAlert(
              title: 'Job Completed!',
              body: "Your service '$title' is complete. Please rate your agent!",
              jobId: jobId,
            );
          }
        } else if (previousPaymentStatus != null &&
            previousPaymentStatus != 'pending_payment' &&
            newPaymentStatus == 'pending_payment') {
          _showStatusSnackBar(
            message: "Payment requested for '$title'",
            color: Colors.teal,
            icon: Icons.payments_rounded,
          );
          NotificationService().showSystemAlert(
            title: 'Payment Requested',
            body: "The agent finished '$title'. Tap to pay now.",
            jobId: jobId,
          );
        }

        _previousStatuses[jobId] = newStatus;
        _previousQuoteCounts[jobId] = newQuoteCount;
        _previousPaymentStatuses[jobId] = newPaymentStatus;
      }
    });
  }

  void _showStatusSnackBar({
    required String message,
    required Color color,
    required IconData icon,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: color,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getGreeting() {
    final hour = TimeOfDay.now().hour;
    if (hour < 12) return 'Good Morning';
    if (hour < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  void _switchTab(int index) {
    if (index == _selectedIndex) return;
    HapticFeedback.selectionClick();
    setState(() => _selectedIndex = index);
  }

  Future<void> _onRefresh() async {
    await HapticFeedback.lightImpact();
    await Future.delayed(const Duration(milliseconds: 450));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);

    final pages = [
      _buildExploreTab(c),
      MyBookingsScreen(
        showBackButton: false,
        processingPaymentJobId: _processingPaymentJobId,
        onPayOnline: _startOnlinePayment,
      ),
      const AgentListScreen(showBackButton: false),
      const ProfileScreen(showBackButton: false),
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
        bottomNavigationBar: _buildBottomNav(c),
      ),
    );
  }

  Widget _buildBottomNav(ServiceSphereColors c) {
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
            final selected = states.contains(WidgetState.selected);
            return TextStyle(
              fontSize: 11.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
              color: selected ? c.primary : c.textSecondary,
            );
          }),
          iconTheme: WidgetStateProperty.resolveWith((states) {
            final selected = states.contains(WidgetState.selected);
            return IconThemeData(
              color: selected ? c.primary : c.textSecondary,
              size: 22,
            );
          }),
        ),
        child: NavigationBar(
          height: 68,
          selectedIndex: _selectedIndex,
          onDestinationSelected: _switchTab,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.explore_outlined),
              selectedIcon: Icon(Icons.explore_rounded),
              label: 'Explore',
            ),
            NavigationDestination(
              icon: _BookingsNavIcon(userId: _user?.uid, selected: false),
              selectedIcon: _BookingsNavIcon(userId: _user?.uid, selected: true),
              label: 'Bookings',
            ),
            const NavigationDestination(
              icon: Icon(Icons.verified_user_outlined),
              selectedIcon: Icon(Icons.verified_user_rounded),
              label: 'Experts',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildExploreTab(ServiceSphereColors c) {
    final rawName = _user?.displayName?.split(' ').first ?? '';
    final displayName = rawName.trim().isNotEmpty ? rawName.trim() : 'there';
    final photoUrl = _user?.photoURL ?? '';

    return RefreshIndicator(
      onRefresh: _onRefresh,
      color: c.primary,
      child: CustomScrollView(
        controller: _scrollController,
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
            backgroundColor: c.surface,
            title: Row(
              children: [
                GestureDetector(
                  onTap: () => _switchTab(3),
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
                        _getGreeting(),
                        style: TextStyle(
                          color: c.textSecondary,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: c.textPrimary,
                          fontSize: 17.5,
                          height: 1.15,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            actions: [
              _NotificationBell(userId: _user?.uid, colors: c),
              const SizedBox(width: 6),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
              child: _SearchBar(
                controller: _searchController,
                searchQuery: _searchQuery,
                colors: c,
              ),
            ),
          ),
          if (_searchQuery.isEmpty) ...[
            if (_user != null)
              SliverToBoxAdapter(
                child: _PriorityActionBanner(
                  userId: _user.uid,
                  colors: c,
                  onTap: () => _switchTab(1),
                ),
              ),
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: _PromoBanner(),
              ),
            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: InkWell(
                  onTap: () => _switchTab(2),
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 13,
                    ),
                    decoration: BoxDecoration(
                      color: c.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: c.border),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: c.accentBlue.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.verified_user_rounded,
                            color: c.accentBlue,
                            size: 19,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Browse Verified Experts',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: c.textPrimary,
                                ),
                              ),
                              Text(
                                'Check ratings & request your preferred pro directly',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: c.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 14,
                          color: c.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _searchQuery.isEmpty
                        ? 'What do you need help with?'
                        : 'Search Results',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: c.textPrimary,
                    ),
                  ),
                  if (_searchQuery.isEmpty)
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AllCategoriesScreen(),
                        ),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Text(
                          'See all',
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
          StreamBuilder<List<ServiceCategory>>(
            stream: streamServiceCategories(),
            initialData: allServiceCategories,
            builder: (context, catSnapshot) {
              final allCats = catSnapshot.data ?? allServiceCategories;
              final visibleCats = _searchQuery.isEmpty
                  ? buildHomeGridCategories(allCats)
                  : allCats
                      .where(
                        (cat) => cat.name.toLowerCase().contains(_searchQuery),
                      )
                      .toList();

              if (visibleCats.isEmpty) {
                return SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Center(
                      child: Column(
                        children: [
                          Icon(
                            Icons.search_off_rounded,
                            size: 48,
                            color: c.textMuted,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            "No services found for '$_searchQuery'",
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                sliver: SliverGrid(
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 4,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 14,
                    childAspectRatio: 0.74,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) => _ServiceCard(
                      category: visibleCats[index],
                      colors: c,
                    ),
                    childCount: visibleCats.length,
                  ),
                ),
              );
            },
          ),
          if (_searchQuery.isEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 28, 16, 12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Active Bookings',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: c.textPrimary,
                      ),
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: () => _switchTab(1),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 4,
                        ),
                        child: Text(
                          'View all',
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
            _ActiveBookingsSliver(
              userId: _user?.uid,
              processingPaymentJobId: _processingPaymentJobId,
              onPayOnline: _startOnlinePayment,
              onOpenHistory: () => _switchTab(1),
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 32)),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// LIVE BOOKINGS NAV BADGE
// ═══════════════════════════════════════════════════════════════════════════════

class _BookingsNavIcon extends StatelessWidget {
  final String? userId;
  final bool selected;

  const _BookingsNavIcon({required this.userId, required this.selected});

  @override
  Widget build(BuildContext context) {
    final icon = Icon(
      selected ? Icons.receipt_long_rounded : Icons.receipt_long_outlined,
    );
    if (userId == null) return icon;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .where('customerId', isEqualTo: userId)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        final activeCount = docs.where((d) {
          final status = (d.data() as Map)['status'] ?? 'pending';
          return status != 'completed' && status != 'cancelled';
        }).length;
        if (activeCount <= 0) return icon;
        return Badge.count(
          count: activeCount,
          child: icon,
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// PRIORITY ACTIVE-JOB SPOTLIGHT BANNER
// ═══════════════════════════════════════════════════════════════════════════════

class _PriorityActionBanner extends StatelessWidget {
  final String userId;
  final ServiceSphereColors colors;
  final VoidCallback onTap;

  const _PriorityActionBanner({
    required this.userId,
    required this.colors,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .where('customerId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .limit(5)
          .snapshots(),
      builder: (context, snapshot) {
        final docs = snapshot.data?.docs ?? [];
        QueryDocumentSnapshot? urgent;
        for (final doc in docs) {
          final data = doc.data() as Map<String, dynamic>;
          final status = (data['status'] ?? 'pending').toString();
          final paymentStatus =
              (data['paymentStatus'] ?? 'pending').toString();
          final quotes = (data['quoteCount'] as num?)?.toInt() ?? 0;
          if (status == 'completed' || status == 'cancelled') continue;
          if (paymentStatus == 'pending_payment' ||
              status == 'pending_approval' ||
              status == 'accepted' ||
              status == 'in_progress' ||
              quotes > 0) {
            urgent = doc;
            break;
          }
        }
        if (urgent == null) return const SizedBox.shrink();

        final data = urgent.data() as Map<String, dynamic>;
        final title = (data['title'] ?? 'Service').toString();
        final status = (data['status'] ?? '').toString();
        final paymentStatus = (data['paymentStatus'] ?? '').toString();
        final price = (data['price'] ?? 0).toDouble();
        final quoteCount = (data['quoteCount'] as num?)?.toInt() ?? 0;

        late final String eyebrow;
        late final String cta;
        late final Color accent;
        late final IconData icon;

        if (status == 'in_progress' && paymentStatus == 'pending_payment') {
          eyebrow = 'PAYMENT DUE';
          cta = 'Pay ₹${price.toStringAsFixed(0)} now';
          accent = colors.teal;
          icon = Icons.payments_rounded;
        } else if (status == 'in_progress' && paymentStatus == 'paid') {
          eyebrow = 'PAYMENT VERIFIED';
          cta = 'View Completion Code';
          accent = colors.emerald;
          icon = Icons.verified_user_rounded;
        } else if (status == 'accepted') {
          eyebrow = 'PARTNER CONFIRMED';
          cta = 'View Start Code';
          accent = colors.accentBlue;
          icon = Icons.key_rounded;
        } else if (status == 'pending_approval' || quoteCount > 0) {
          eyebrow = quoteCount > 0
              ? '$quoteCount LIVE ${quoteCount == 1 ? 'QUOTE' : 'QUOTES'} READY'
              : 'QUOTE RECEIVED';
          cta = 'Compare & accept';
          accent = colors.indigo;
          icon = Icons.local_offer_rounded;
        } else {
          eyebrow = 'IN PROGRESS';
          cta = 'Track job status';
          accent = colors.amber;
          icon = Icons.handyman_rounded;
        }

        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Material(
            color: accent.withValues(alpha: colors.isDark ? 0.16 : 0.08),
            borderRadius: BorderRadius.circular(16),
            child: InkWell(
              onTap: onTap,
              borderRadius: BorderRadius.circular(16),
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
                      child: Icon(icon, color: Colors.white, size: 19),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            eyebrow,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.8,
                              color: accent,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '$title · $cta',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13.5,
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

// ═══════════════════════════════════════════════════════════════════════════════
// NOTIFICATION BELL (DARK MODE SAFE)
// ═══════════════════════════════════════════════════════════════════════════════

class _NotificationBell extends StatelessWidget {
  final String? userId;
  final ServiceSphereColors colors;

  const _NotificationBell({required this.userId, required this.colors});

  @override
  Widget build(BuildContext context) {
    final iconButton = IconButton(
      icon: Icon(Icons.notifications_none_rounded, color: colors.textPrimary),
      onPressed: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const NotificationsScreen()),
      ),
    );
    if (userId == null) return iconButton;

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .where('customerId', isEqualTo: userId)
          .where('isReadByUser', isEqualTo: false)
          .snapshots(),
      builder: (context, snapshot) {
        final hasUnread = snapshot.hasData && snapshot.data!.docs.isNotEmpty;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            iconButton,
            if (hasUnread)
              Positioned(
                right: 10,
                top: 10,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: colors.red,
                    shape: BoxShape.circle,
                    border: Border.all(color: colors.surface, width: 1.5),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// SEARCH BAR
// ═══════════════════════════════════════════════════════════════════════════════

class _SearchBar extends StatelessWidget {
  final TextEditingController controller;
  final String searchQuery;
  final ServiceSphereColors colors;

  const _SearchBar({
    required this.controller,
    required this.searchQuery,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: colors.border),
      ),
      child: TextField(
        controller: controller,
        style: TextStyle(
          color: colors.textPrimary,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
        decoration: InputDecoration(
          filled: false,
          hintText: 'Search plumbing, AC repair, cleaning...',
          hintStyle: TextStyle(color: colors.textMuted, fontSize: 14),
          prefixIcon: Icon(Icons.search_rounded, color: colors.textMuted),
          suffixIcon: searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.close_rounded, color: colors.textMuted),
                  onPressed: () {
                    controller.clear();
                    FocusScope.of(context).unfocus();
                  },
                )
              : null,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// DYNAMIC PROMO BANNER
// ═══════════════════════════════════════════════════════════════════════════════

class _PromoBanner extends StatelessWidget {
  const _PromoBanner();

  String _inferPromoCategory(String title) {
    final lower = title.toLowerCase();
    for (final cat in allServiceCategories) {
      if (cat.name != 'More' && lower.contains(cat.name.toLowerCase())) {
        return cat.name;
      }
    }
    if (lower.contains('clean')) return 'Cleaning';
    if (lower.contains('plumb')) return 'Plumbing';
    if (lower.contains('electr')) return 'Electrical';
    if (lower.contains('paint')) return 'Painting';
    if (lower.contains('ac')) return 'AC Repair';
    if (lower.contains('carpent')) return 'Carpentry';
    if (lower.contains('appliance')) return 'Appliance';
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('promotions')
          .doc('active')
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SkeletonBox(
            height: 112,
            borderRadius: BorderRadius.all(Radius.circular(20)),
          );
        }

        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox.shrink();
        }

        final data = snapshot.data!.data() as Map<String, dynamic>?;
        if (data == null) return const SizedBox.shrink();

        final bool isActive = (data['isActive'] as bool?) ?? true;
        if (!isActive) return const SizedBox.shrink();

        final String title =
            (data['title'] ?? 'Featured Home Service').toString();
        final String discount =
            (data['discount'] ?? 'SPECIAL OFFER').toString();
        final String validity =
            (data['validity'] ?? 'Limited time deal').toString();
        final matchedCategory = _inferPromoCategory(title);

        return Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () {
              HapticFeedback.selectionClick();
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => matchedCategory.isNotEmpty
                      ? BookServiceScreen(categoryName: matchedCategory)
                      : const AllCategoriesScreen(),
                ),
              );
            },
            child: Ink(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    c.primary,
                    const Color(0xFF0D9488),
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            discount,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w800,
                            fontSize: 20,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$validity · Tap to book →',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.local_offer_rounded,
                      color: Colors.white,
                      size: 26,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// SERVICE CARD
// ═══════════════════════════════════════════════════════════════════════════════

class _ServiceCard extends StatelessWidget {
  final ServiceCategory category;
  final ServiceSphereColors colors;

  const _ServiceCard({required this.category, required this.colors});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          HapticFeedback.selectionClick();
          if (category.name == 'More') {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const AllCategoriesScreen()),
            );
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => BookServiceScreen(categoryName: category.name),
              ),
            );
          }
        },
        child: Column(
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: colors.surface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: colors.border),
                ),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: category.color.withValues(alpha: 0.13),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      category.icon,
                      size: 25,
                      color: category.color,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              category.name,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: colors.textPrimary,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// ACTIVE BOOKINGS SLIVER
// ═══════════════════════════════════════════════════════════════════════════════

class _ActiveBookingsSliver extends StatelessWidget {
  final String? userId;
  final String? processingPaymentJobId;
  final void Function({
    required String jobId,
    required String title,
    required double price,
  }) onPayOnline;
  final VoidCallback onOpenHistory;

  const _ActiveBookingsSliver({
    required this.userId,
    required this.processingPaymentJobId,
    required this.onPayOnline,
    required this.onOpenHistory,
  });

  @override
  Widget build(BuildContext context) {
    if (userId == null) return const SliverToBoxAdapter(child: SizedBox());

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('serviceRequests')
          .where('customerId', isEqualTo: userId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  BookingSkeletonCard(),
                  BookingSkeletonCard(),
                ],
              ),
            ),
          );
        }
        if (snapshot.hasError) {
          return const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: _EmptyStateCard(
                icon: Icons.error_outline_rounded,
                message: 'Could not load bookings right now.',
              ),
            ),
          );
        }

        final allDocs = snapshot.data?.docs ?? [];
        final docs = allDocs.where((doc) {
          final status = (doc.data() as Map)['status'] ?? 'pending';
          return status != 'completed' && status != 'cancelled';
        }).toList();

        if (docs.isEmpty) {
          return SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: _EmptyStateCard(
                icon: Icons.calendar_today_outlined,
                message: allDocs.isEmpty
                    ? 'No bookings yet. Tap any category above to book!'
                    : 'No active bookings right now.',
                actionLabel: allDocs.isNotEmpty ? 'View past bookings' : null,
                onAction: allDocs.isNotEmpty ? onOpenHistory : null,
              ),
            ),
          );
        }

        return SliverList(
          delegate: SliverChildBuilderDelegate(
            (context, index) {
              final doc = docs[index];
              final data = doc.data() as Map<String, dynamic>;
              final title = (data['title'] ?? 'Service').toString();
              return Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: BookingCard(
                  key: ValueKey(doc.id),
                  data: data,
                  jobId: doc.id,
                  isProcessingPayment: processingPaymentJobId == doc.id,
                  onPayOnline: (price) => onPayOnline(
                    jobId: doc.id,
                    title: title,
                    price: price,
                  ),
                ),
              );
            },
            childCount: docs.length,
          ),
        );
      },
    );
  }
}

class _EmptyStateCard extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const _EmptyStateCard({
    required this.icon,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: c.border),
      ),
      child: Column(
        children: [
          Icon(icon, size: 40, color: c.textMuted),
          const SizedBox(height: 12),
          Text(
            message,
            style: TextStyle(
              color: c.textSecondary,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 10),
            TextButton(
              onPressed: onAction,
              child: Text(
                actionLabel!,
                style: TextStyle(
                  color: c.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

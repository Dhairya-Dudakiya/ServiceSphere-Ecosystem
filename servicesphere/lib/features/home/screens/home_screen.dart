import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

// --- FEATURE IMPORTS ---
import 'package:servicesphere/features/profile/screens/profile_screen.dart';
import 'package:servicesphere/features/home/models/service_category_model.dart';
import 'package:servicesphere/features/home/screens/all_categories_screen.dart';
import 'package:servicesphere/features/home/screens/agent_list_screen.dart';
import 'package:servicesphere/features/booking/book_service_screen.dart';
import 'package:servicesphere/features/jobs/screens/my_bookings_screen.dart';
import 'package:servicesphere/features/jobs/widgets/booking_card.dart';
import 'package:servicesphere/features/notification/notification_screen.dart';
import 'package:servicesphere/core/services/notification_service.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final User? _user = FirebaseAuth.instance.currentUser;

  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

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
      // Give Razorpay's activity result a moment to deliver callbacks first;
      // if none arrive, clear the spinner so the button never stays stuck.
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

    // Safety guard: Razorpay.open is async void, so if CheckoutActivity fails
    // to launch without throwing synchronously, reset the loading state.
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
      'theme': {
        'color': '#0F172A',
      },
      'prefill': {
        'contact': userPhone,
        'email': userEmail,
      },
      'retry': {
        'enabled': true,
        'max_count': 1,
      },
      'modal': {
        'confirm_close': true,
        'animation': true,
      },
      'notes': {
        'jobId': jobId,
      },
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
    if (_user == null) return;
    try {
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_user!.uid)
          .get();
      if (!userDoc.exists) return;
      final data = userDoc.data();
      final hasSeenWelcome = data?['hasSeenWelcome'] ?? false;

      if (!hasSeenWelcome) {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(_user!.uid)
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
    if (_user == null) return;

    _jobListener = FirebaseFirestore.instance
        .collection('serviceRequests')
        .where('customerId', isEqualTo: _user!.uid)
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
            color: Colors.purple,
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
              color: Colors.purple,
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
            color: Colors.indigo,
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

  void _showStatusSnackBar(
      {required String message, required Color color, required IconData icon}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        behavior: SnackBarBehavior.floating,
        backgroundColor: color,
        margin: const EdgeInsets.all(16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        content: Row(
          children: [
            Icon(icon, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Expanded(
                child: Text(message,
                    style: const TextStyle(
                        color: Colors.white, fontWeight: FontWeight.w500))),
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final rawName = _user?.displayName?.split(' ').first ?? '';
    final displayName = rawName.trim().isNotEmpty ? rawName.trim() : 'there';
    final photoUrl = _user?.photoURL ?? '';

    return Scaffold(
      backgroundColor:
          isDark ? const Color(0xFF121212) : const Color(0xFFF5F6FA),
      body: CustomScrollView(
        controller: _scrollController,
        slivers: [
          SliverAppBar(
            floating: true,
            pinned: true,
            snap: false,
            elevation: 0,
            scrolledUnderElevation: 1,
            backgroundColor: isDark ? const Color(0xFF1E1E1E) : Colors.white,
            title: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const ProfileScreen())),
                  child: Hero(
                    tag: 'user_avatar',
                    child: CircleAvatar(
                      radius: 20,
                      backgroundColor: theme.colorScheme.primaryContainer,
                      backgroundImage:
                          photoUrl.isNotEmpty ? NetworkImage(photoUrl) : null,
                      child: photoUrl.isEmpty
                          ? Text(
                              displayName[0].toUpperCase(),
                              style: TextStyle(
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_getGreeting(),
                        style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            letterSpacing: 0.3)),
                    Text(displayName,
                        style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.black87,
                            fontSize: 17,
                            height: 1.1)),
                  ],
                ),
              ],
            ),
            actions: [
              _NotificationBell(userId: _user?.uid),
              const SizedBox(width: 8),
            ],
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: _SearchBar(
                  controller: _searchController, searchQuery: _searchQuery),
            ),
          ),
          if (_searchQuery.isEmpty)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: _PromoBanner(),
              ),
            ),
          if (_searchQuery.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: InkWell(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AgentListScreen()),
                  ),
                  borderRadius: BorderRadius.circular(14),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: theme.colorScheme.primary.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.verified_user_rounded,
                          color: theme.colorScheme.primary,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Browse Verified Experts & Request Directly',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.arrow_forward_ios_rounded,
                          size: 14,
                          color: Colors.grey[500],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    _searchQuery.isEmpty
                        ? 'What do you need help with?'
                        : 'Search Results',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  if (_searchQuery.isEmpty)
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AllCategoriesScreen(),
                        ),
                      ),
                      child: Text(
                        'See all',
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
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
                          (c) => c.name.toLowerCase().contains(_searchQuery),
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
                            color: Colors.grey[300],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            "No services found for '$_searchQuery'",
                            style: TextStyle(
                              color: Colors.grey[500],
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
                    mainAxisSpacing: 16,
                    childAspectRatio: 0.75,
                  ),
                  delegate: SliverChildBuilderDelegate(
                    (context, index) =>
                        _ServiceCard(category: visibleCats[index]),
                    childCount: visibleCats.length,
                  ),
                ),
              );
            },
          ),
          if (_searchQuery.isEmpty) ...[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 32, 16, 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Active Bookings',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MyBookingsScreen(),
                        ),
                      ),
                      child: Text(
                        'History',
                        style: TextStyle(
                          fontSize: 13,
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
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
            ),
          ],
          const SliverToBoxAdapter(child: SizedBox(height: 100)),
        ],
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// NOTIFICATION BELL
// ═══════════════════════════════════════════════════════════════════════════════

class _NotificationBell extends StatelessWidget {
  final String? userId;
  const _NotificationBell({required this.userId});

  @override
  Widget build(BuildContext context) {
    if (userId == null) {
      return IconButton(
          icon: const Icon(Icons.notifications_none_rounded,
              color: Colors.black87),
          onPressed: () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen())));
    }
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
            IconButton(
                icon: const Icon(Icons.notifications_none_rounded,
                    color: Colors.black87),
                onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const NotificationsScreen()))),
            if (hasUnread)
              Positioned(
                  right: 10,
                  top: 10,
                  child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                          color: Colors.red,
                          shape: BoxShape.circle,
                          border:
                              Border.all(color: Colors.white, width: 1.5)))),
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
  const _SearchBar({required this.controller, required this.searchQuery});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(isDark ? 0.3 : 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4))
        ],
      ),
      child: TextField(
        controller: controller,
        decoration: InputDecoration(
          hintText: 'Search for cleaning, repair...',
          hintStyle: TextStyle(color: Colors.grey[400], fontSize: 14),
          prefixIcon: Icon(Icons.search_rounded, color: Colors.grey[400]),
          suffixIcon: searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.close_rounded, color: Colors.grey[400]),
                  onPressed: () {
                    controller.clear();
                    FocusScope.of(context).unfocus();
                  })
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(vertical: 15),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════════════
// PROMO BANNER
// ═══════════════════════════════════════════════════════════════════════════════

class _PromoBanner extends StatelessWidget {
  const _PromoBanner();
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('promotions')
          .doc('active')
          .snapshots(),
      builder: (context, snapshot) {
        String title = 'Home Cleaning';
        String discount = '20% OFF';
        String validity = 'Valid until Oct 30';
        bool isActive = true;
        if (snapshot.hasData && snapshot.data!.exists) {
          final data = snapshot.data!.data() as Map<String, dynamic>?;
          if (data != null) {
            isActive = (data['isActive'] as bool?) ?? true;
            title = data['title'] ?? title;
            discount = data['discount'] ?? discount;
            validity = data['validity'] ?? validity;
          }
        }
        if (!isActive) return const SizedBox.shrink();
        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              theme.colorScheme.primary,
              theme.colorScheme.primary.withOpacity(0.75)
            ], begin: Alignment.topLeft, end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                  color: theme.colorScheme.primary.withOpacity(0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 6))
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20)),
                        child: Text(discount,
                            style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                                letterSpacing: 0.5))),
                    const SizedBox(height: 8),
                    Text(title,
                        style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 20,
                            height: 1.2)),
                    const SizedBox(height: 6),
                    Text(validity,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12)),
                  ],
                ),
              ),
              Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.15),
                      shape: BoxShape.circle),
                  child: const Icon(Icons.local_offer_rounded,
                      color: Colors.white, size: 28)),
            ],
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
  const _ServiceCard({required this.category});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: () {
        if (category.name == 'More') {
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AllCategoriesScreen()));
        } else {
          Navigator.push(
              context,
              MaterialPageRoute(
                  builder: (_) =>
                      BookServiceScreen(categoryName: category.name)));
        }
      },
      child: Column(
        children: [
          Expanded(
            child: Container(
              width: double.infinity,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.3 : 0.04),
                      blurRadius: 10,
                      offset: const Offset(0, 4))
                ],
              ),
              child: Center(
                  child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: category.color.withOpacity(0.12),
                          shape: BoxShape.circle),
                      child: Icon(category.icon,
                          size: 26, color: category.color))),
            ),
          ),
          const SizedBox(height: 8),
          Text(category.name,
              style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white70 : Colors.black87),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ],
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

  const _ActiveBookingsSliver({
    required this.userId,
    required this.processingPaymentJobId,
    required this.onPayOnline,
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
        if (snapshot.connectionState == ConnectionState.waiting)
          return const SliverToBoxAdapter(
              child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator())));
        if (snapshot.hasError)
          return const SliverToBoxAdapter(
              child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16),
                  child: _EmptyStateCard(
                      icon: Icons.error_outline_rounded,
                      message: 'Could not load bookings')));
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
                    ? 'No bookings yet. Book your first service!'
                    : 'No active bookings right now. Tap History to view past jobs.',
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
  const _EmptyStateCard({required this.icon, required this.message});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
          color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
              color: isDark
                  ? Colors.white.withOpacity(0.05)
                  : Colors.grey.shade100)),
      child: Column(children: [
        Icon(icon, size: 44, color: Colors.grey[300]),
        const SizedBox(height: 12),
        Text(message,
            style: TextStyle(color: Colors.grey[500], fontSize: 14),
            textAlign: TextAlign.center)
      ]),
    );
  }
}

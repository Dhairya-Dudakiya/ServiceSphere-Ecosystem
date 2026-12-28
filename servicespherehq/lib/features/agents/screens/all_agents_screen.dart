import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';
import 'package:servicespherehq/features/job/widgets/job_inspector_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

enum _PartnerFilter { all, verified, unverified, negativeWallet }

class AllAgentsScreen extends StatefulWidget {
  final bool embedded;
  final VoidCallback? onBack;

  const AllAgentsScreen({
    super.key,
    this.embedded = false,
    this.onBack,
  });

  @override
  State<AllAgentsScreen> createState() => _AllAgentsScreenState();
}

class _AllAgentsScreenState extends State<AllAgentsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  _PartnerFilter _filter = _PartnerFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    final content = Column(
      children: [
        if (!widget.embedded)
          HqPageHeader(
            title: 'Partner Directory',
            subtitle: 'Manage verification, wallet floats, and performance',
            onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: HqSearchField(
            controller: _searchController,
            hintText: 'Search partner name, phone, email, or skill...',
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
              _FilterChipItem(
                label: 'All',
                selected: _filter == _PartnerFilter.all,
                onTap: () => setState(() => _filter = _PartnerFilter.all),
              ),
              const SizedBox(width: 8),
              _FilterChipItem(
                label: 'Verified',
                selected: _filter == _PartnerFilter.verified,
                onTap: () => setState(() => _filter = _PartnerFilter.verified),
              ),
              const SizedBox(width: 8),
              _FilterChipItem(
                label: 'Unverified',
                selected: _filter == _PartnerFilter.unverified,
                onTap: () =>
                    setState(() => _filter = _PartnerFilter.unverified),
              ),
              const SizedBox(width: 8),
              _FilterChipItem(
                label: 'Negative Wallet',
                selected: _filter == _PartnerFilter.negativeWallet,
                onTap: () =>
                    setState(() => _filter = _PartnerFilter.negativeWallet),
              ),
            ],
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('agents').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting &&
                  !snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }

              final allDocs = List<QueryDocumentSnapshot>.from(
                snapshot.data?.docs ?? [],
              );
              final filtered = allDocs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final bool isVerified = data['isVerified'] == true;
                final double balance =
                    (data['walletBalance'] as num?)?.toDouble() ?? 0.0;

                switch (_filter) {
                  case _PartnerFilter.verified:
                    if (!isVerified) return false;
                    break;
                  case _PartnerFilter.unverified:
                    if (isVerified) return false;
                    break;
                  case _PartnerFilter.negativeWallet:
                    if (balance >= 0) return false;
                    break;
                  case _PartnerFilter.all:
                    break;
                }

                if (_searchQuery.isEmpty) return true;
                final haystack = [
                  data['name'],
                  data['phone'],
                  data['email'],
                  data['category'],
                ].whereType<Object>().join(' ').toLowerCase();
                return haystack.contains(_searchQuery);
              }).toList();

              if (filtered.isEmpty) {
                return const HqEmptyState(
                  icon: Icons.engineering_outlined,
                  title: 'No matching partners',
                  subtitle:
                      'Registered technicians will appear here. Try adjusting filters.',
                );
              }

              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 28),
                itemCount: filtered.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (context, index) {
                  final doc = filtered[index];
                  final data = doc.data() as Map<String, dynamic>;
                  return _PartnerListCard(uid: doc.id, data: data);
                },
              );
            },
          ),
        ),
      ],
    );

    if (widget.embedded) {
      return Container(color: c.bg, child: content);
    }
    return Scaffold(backgroundColor: c.bg, body: content);
  }
}

class _FilterChipItem extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChipItem({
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

class _PartnerListCard extends StatelessWidget {
  final String uid;
  final Map<String, dynamic> data;

  const _PartnerListCard({required this.uid, required this.data});

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    final String name = (data['name'] ?? 'Unknown Partner').toString();
    final String category = (data['category'] ?? 'General').toString();
    final String phone = (data['phone'] ?? '').toString();
    final bool isVerified = data['isVerified'] == true;
    final double balance = (data['walletBalance'] as num?)?.toDouble() ?? 0.0;
    final double rating =
        ((data['rating'] ?? data['averageRating']) as num?)?.toDouble() ?? 0.0;

    final Color walletColor = balance < 0 ? c.red : c.emerald;

    return Material(
      color: c.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: () => _showPartnerInspectorSheet(context, uid, data),
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: c.border),
          ),
          child: Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 24,
                    backgroundColor: (isVerified ? c.accentBlue : c.amber)
                        .withValues(alpha: 0.15),
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'P',
                      style: TextStyle(
                        color: isVerified ? c.accentBlue : c.amber,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                  ),
                  if (isVerified)
                    Positioned(
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.all(2),
                        decoration: BoxDecoration(
                          color: c.surface,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.verified_rounded,
                          size: 14,
                          color: c.accentBlue,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15.5,
                              color: c.textPrimary,
                            ),
                          ),
                        ),
                        if (rating > 0) ...[
                          Icon(
                            Icons.star_rounded,
                            size: 15,
                            color: c.amber,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            rating.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: c.textPrimary,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        HqStatusBadge(
                          label: category,
                          color: c.indigo,
                          compact: true,
                        ),
                        HqStatusBadge(
                          label: formatHqCurrency(balance),
                          color: walletColor,
                          compact: true,
                        ),
                        if (!isVerified)
                          HqStatusBadge(
                            label: 'UNVERIFIED',
                            color: c.amber,
                            compact: true,
                          ),
                      ],
                    ),
                    if (phone.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        phone,
                        style: TextStyle(
                          fontSize: 12,
                          color: c.textSecondary,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Icon(Icons.chevron_right_rounded, color: c.textMuted),
            ],
          ),
        ),
      ),
    );
  }
}

void _showPartnerInspectorSheet(
  BuildContext context,
  String uid,
  Map<String, dynamic> initialData,
) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PartnerInspectorSheet(uid: uid, initialData: initialData),
  );
}

class _PartnerInspectorSheet extends StatefulWidget {
  final String uid;
  final Map<String, dynamic> initialData;

  const _PartnerInspectorSheet({
    required this.uid,
    required this.initialData,
  });

  @override
  State<_PartnerInspectorSheet> createState() => _PartnerInspectorSheetState();
}

class _PartnerInspectorSheetState extends State<_PartnerInspectorSheet> {
  bool _busy = false;

  Future<void> _showWalletDialog({required bool isCredit}) async {
    final c = AdminColors.of(context);
    final amountController = TextEditingController();
    final noteController = TextEditingController();

    final result = await showDialog<({double amount, String note})>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: c.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: Text(
          isCredit ? 'Add Wallet Credit' : 'Deduct Wallet Balance',
          style: TextStyle(fontWeight: FontWeight.w800, color: c.textPrimary),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              isCredit
                  ? 'Amount received via Cash / UPI:'
                  : 'Adjustment / penalty debit amount:',
              style: TextStyle(color: c.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 20,
                color: c.textPrimary,
              ),
              decoration: InputDecoration(
                prefixText: '₹ ',
                filled: true,
                fillColor: c.surfaceElevated,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: [100, 500, 1000, 2000].map((amt) {
                return ActionChip(
                  label: Text('₹$amt'),
                  onPressed: () => amountController.text = amt.toString(),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: noteController,
              style: TextStyle(color: c.textPrimary, fontSize: 13.5),
              decoration: InputDecoration(
                labelText: 'Note (optional)',
                hintText: isCredit ? 'Admin Recharge (Cash)' : 'Admin Adjustment',
                filled: true,
                fillColor: c.surfaceElevated,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: isCredit ? c.emerald : c.red,
            ),
            onPressed: () {
              final amt = double.tryParse(amountController.text.trim());
              if (amt != null && amt > 0) {
                Navigator.pop(
                  ctx,
                  (amount: amt, note: noteController.text.trim()),
                );
              }
            },
            child: Text(isCredit ? 'Add Credit' : 'Deduct'),
          ),
        ],
      ),
    );

    if (result == null) return;

    setState(() => _busy = true);
    try {
      final delta = isCredit ? result.amount : -result.amount;
      final desc = result.note.isNotEmpty
          ? result.note
          : (isCredit ? 'Admin Recharge (Cash)' : 'Admin Wallet Adjustment');

      await FirebaseFirestore.instance
          .collection('agents')
          .doc(widget.uid)
          .update({'walletBalance': FieldValue.increment(delta)});
      await FirebaseFirestore.instance.collection('walletTransactions').add({
        'agentId': widget.uid,
        'amount': result.amount,
        'type': isCredit ? 'credit' : 'debit',
        'description': desc,
        'timestamp': FieldValue.serverTimestamp(),
        'status': 'success',
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isCredit
                  ? '₹${result.amount.toInt()} credited successfully.'
                  : '₹${result.amount.toInt()} deducted from wallet.',
            ),
            backgroundColor: isCredit ? c.emerald : c.amber,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: c.red),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleVerification(bool currentlyVerified) async {
    final c = AdminColors.of(context);
    final nextState = !currentlyVerified;
    setState(() => _busy = true);
    try {
      await FirebaseFirestore.instance
          .collection('agents')
          .doc(widget.uid)
          .update({
            'isVerified': nextState,
            'verificationStatus': nextState ? 'verified' : 'suspended',
            if (nextState) 'verifiedAt': FieldValue.serverTimestamp(),
          });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              nextState
                  ? 'Partner verified and enabled.'
                  : 'Partner verification revoked.',
            ),
            backgroundColor: nextState ? c.emerald : c.amber,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: c.red),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: BoxDecoration(
        color: c.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: c.borderStrong)),
      ),
      child: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('agents')
            .doc(widget.uid)
            .snapshots(),
        builder: (context, snap) {
          final data =
              (snap.hasData && snap.data!.exists)
              ? Map<String, dynamic>.from(snap.data!.data() as Map)
              : widget.initialData;

          final String name = (data['name'] ?? 'Partner').toString();
          final String email = (data['email'] ?? 'No email').toString();
          final String phone = (data['phone'] ?? '').toString();
          final String category = (data['category'] ?? 'General').toString();
          final bool isVerified = data['isVerified'] == true;
          final double wallet =
              (data['walletBalance'] as num?)?.toDouble() ?? 0.0;
          final bankDetails = data['bankDetails'] is Map
              ? Map<String, dynamic>.from(data['bankDetails'] as Map)
              : <String, dynamic>{};
          final String upi =
              (data['upiId'] ?? bankDetails['upiId'] ?? '').toString().trim();
          final String bankName =
              (bankDetails['bankName'] ?? 'Not added').toString();
          final String accNum =
              (bankDetails['accountNumber'] ?? '').toString();

          return Column(
            children: [
              const SizedBox(height: 10),
              Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: c.borderStrong,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 12, 12),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: (isVerified ? c.accentBlue : c.amber)
                          .withValues(alpha: 0.16),
                      child: Text(
                        name.isNotEmpty ? name[0].toUpperCase() : 'P',
                        style: TextStyle(
                          color: isVerified ? c.accentBlue : c.amber,
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name,
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: c.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            children: [
                              HqStatusBadge(
                                label: category,
                                color: c.indigo,
                                compact: true,
                              ),
                              HqStatusBadge(
                                label: isVerified ? 'VERIFIED' : 'UNVERIFIED',
                                color: isVerified ? c.emerald : c.amber,
                                compact: true,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.close_rounded, color: c.textSecondary),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: c.border),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Wallet Control Card
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: c.surfaceElevated,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: c.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'PARTNER WALLET FLOAT',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: c.textMuted,
                                letterSpacing: 0.7,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              formatHqCurrency(wallet),
                              style: TextStyle(
                                fontSize: 28,
                                fontWeight: FontWeight.w900,
                                color: wallet < 0 ? c.red : c.emerald,
                              ),
                            ),
                            const SizedBox(height: 14),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: _busy
                                        ? null
                                        : () => _showWalletDialog(
                                            isCredit: true,
                                          ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: c.emerald,
                                    ),
                                    icon: const Icon(
                                      Icons.add_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Add Credit'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: _busy
                                        ? null
                                        : () => _showWalletDialog(
                                            isCredit: false,
                                          ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: c.red,
                                      side: BorderSide(color: c.red),
                                    ),
                                    icon: const Icon(
                                      Icons.remove_rounded,
                                      size: 18,
                                    ),
                                    label: const Text('Deduct'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Contact & Payout Details
                      _DetailLine(
                        icon: Icons.phone_outlined,
                        label: 'Phone',
                        value: phone.isNotEmpty ? phone : 'Not set',
                        trailing: phone.isNotEmpty
                            ? IconButton(
                                icon: Icon(
                                  Icons.phone_in_talk_rounded,
                                  color: c.emerald,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    launchUrl(Uri.parse('tel:$phone')),
                              )
                            : null,
                      ),
                      _DetailLine(
                        icon: Icons.email_outlined,
                        label: 'Email',
                        value: email,
                        trailing: email.contains('@')
                            ? IconButton(
                                icon: Icon(
                                  Icons.mail_outline_rounded,
                                  color: c.accentBlue,
                                  size: 20,
                                ),
                                onPressed: () =>
                                    launchUrl(Uri.parse('mailto:$email')),
                              )
                            : null,
                      ),
                      _DetailLine(
                        icon: Icons.qr_code_rounded,
                        label: 'UPI ID',
                        value: upi.isNotEmpty ? upi : 'Not added',
                        trailing: upi.isNotEmpty
                            ? IconButton(
                                icon: Icon(
                                  Icons.copy_rounded,
                                  color: c.indigo,
                                  size: 18,
                                ),
                                onPressed: () {
                                  Clipboard.setData(ClipboardData(text: upi));
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('UPI copied!'),
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                },
                              )
                            : null,
                      ),
                      _DetailLine(
                        icon: Icons.account_balance_outlined,
                        label: 'Bank Account',
                        value: accNum.isNotEmpty
                            ? '$bankName • $accNum'
                            : bankName,
                      ),

                      const SizedBox(height: 14),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _busy
                              ? null
                              : () => _toggleVerification(isVerified),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: isVerified ? c.amber : c.emerald,
                            side: BorderSide(
                              color: isVerified ? c.amber : c.emerald,
                            ),
                          ),
                          icon: Icon(
                            isVerified
                                ? Icons.gpp_maybe_rounded
                                : Icons.verified_user_rounded,
                            size: 18,
                          ),
                          label: Text(
                            isVerified
                                ? 'Revoke Partner Verification'
                                : 'Verify Partner Immediately',
                          ),
                        ),
                      ),

                      const SizedBox(height: 22),
                      HqSectionTitle(
                        title: 'Partner Job History',
                        accent: c.accentBlue,
                      ),
                      const SizedBox(height: 10),
                      StreamBuilder<QuerySnapshot>(
                        stream: FirebaseFirestore.instance
                            .collection('serviceRequests')
                            .where('agentId', isEqualTo: widget.uid)
                            .snapshots(),
                        builder: (context, jobSnap) {
                          final docs = List<QueryDocumentSnapshot>.from(
                            jobSnap.data?.docs ?? [],
                          );
                          docs.sort((a, b) {
                            final aMs =
                                parseHqTimestamp(
                                  (a.data()
                                      as Map<String, dynamic>)['createdAt'],
                                )?.millisecondsSinceEpoch ??
                                0;
                            final bMs =
                                parseHqTimestamp(
                                  (b.data()
                                      as Map<String, dynamic>)['createdAt'],
                                )?.millisecondsSinceEpoch ??
                                0;
                            return bMs.compareTo(aMs);
                          });

                          if (docs.isEmpty) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                'No jobs handled by this partner yet.',
                                style: TextStyle(color: c.textSecondary),
                              ),
                            );
                          }

                          return Column(
                            children: docs.take(10).map((doc) {
                              final jd = doc.data() as Map<String, dynamic>;
                              final jTitle = (jd['title'] ?? 'Job').toString();
                              final jStatus =
                                  (jd['status'] ?? 'pending').toString();
                              final jPrice =
                                  (jd['price'] as num?)?.toDouble() ?? 0.0;
                              final dt = parseHqTimestamp(jd['createdAt']);
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: ListTile(
                                  onTap: () => showJobInspectorSheet(
                                    context,
                                    jobId: doc.id,
                                    initialData: jd,
                                  ),
                                  tileColor: c.surfaceElevated,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                    side: BorderSide(color: c.border),
                                  ),
                                  title: Text(
                                    jTitle,
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                  subtitle: Text(
                                    dt != null
                                        ? DateFormat(
                                            'MMM d • h:mm a',
                                          ).format(dt)
                                        : 'Recent',
                                    style: TextStyle(
                                      color: c.textSecondary,
                                      fontSize: 11.5,
                                    ),
                                  ),
                                  trailing: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        formatHqCurrency(jPrice),
                                        style: TextStyle(
                                          color: c.textPrimary,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                      const SizedBox(height: 3),
                                      HqStatusBadge.forStatus(
                                        c,
                                        jStatus,
                                        compact: true,
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _DetailLine extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Widget? trailing;

  const _DetailLine({
    required this.icon,
    required this.label,
    required this.value,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final c = AdminColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: c.surfaceElevated,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: c.textSecondary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: c.textMuted,
                  ),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: c.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

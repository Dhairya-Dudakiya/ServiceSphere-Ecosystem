import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';
import 'package:servicespherehq/features/job/widgets/job_inspector_sheet.dart';
import 'package:url_launcher/url_launcher.dart';

class CustomersTab extends StatefulWidget {
  const CustomersTab({super.key});

  @override
  State<CustomersTab> createState() => _CustomersTabState();
}

class _CustomersTabState extends State<CustomersTab> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: HqSearchField(
              controller: _searchController,
              hintText: 'Search customer name, email, or phone...',
              onChanged: (val) =>
                  setState(() => _searchQuery = val.trim().toLowerCase()),
              onClear: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
              },
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('users').snapshots(),
              builder: (context, userSnap) {
                if (userSnap.connectionState == ConnectionState.waiting &&
                    !userSnap.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                return StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('serviceRequests')
                      .snapshots(),
                  builder: (context, jobSnap) {
                    final Map<String, List<QueryDocumentSnapshot>> jobsByUser =
                        {};
                    for (final jDoc in (jobSnap.data?.docs ?? const [])) {
                      final jd = jDoc.data() as Map<String, dynamic>;
                      final cid = (jd['customerId'] ?? '').toString();
                      if (cid.isNotEmpty) {
                        jobsByUser.putIfAbsent(cid, () => []).add(jDoc);
                      }
                    }

                    final customerDocs = (userSnap.data?.docs ?? const [])
                        .where((doc) {
                          final d = doc.data() as Map<String, dynamic>;
                          return d['role'] != 'admin';
                        })
                        .where((doc) {
                          if (_searchQuery.isEmpty) return true;
                          final d = doc.data() as Map<String, dynamic>;
                          final jobs = jobsByUser[doc.id] ?? const [];
                          final latestPhone = jobs.isNotEmpty
                              ? ((jobs.first.data()
                                        as Map<String, dynamic>)['customerPhone'] ??
                                    '')
                              : '';
                          final haystack = [
                            d['displayName'],
                            d['name'],
                            d['email'],
                            d['phone'],
                            latestPhone,
                          ].whereType<Object>().join(' ').toLowerCase();
                          return haystack.contains(_searchQuery);
                        })
                        .toList();

                    customerDocs.sort((a, b) {
                      final aCount = jobsByUser[a.id]?.length ?? 0;
                      final bCount = jobsByUser[b.id]?.length ?? 0;
                      return bCount.compareTo(aCount);
                    });

                    if (customerDocs.isEmpty) {
                      return const HqEmptyState(
                        icon: Icons.people_outline_rounded,
                        title: 'No matching customers',
                        subtitle:
                            'Registered customer accounts and their booking stats appear here.',
                      );
                    }

                    return ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 6, 16, 28),
                      itemCount: customerDocs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 10),
                      itemBuilder: (context, idx) {
                        final doc = customerDocs[idx];
                        final uData = doc.data() as Map<String, dynamic>;
                        final jobs = List<QueryDocumentSnapshot>.from(
                          jobsByUser[doc.id] ?? const [],
                        );
                        jobs.sort((a, b) {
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

                        double totalSpend = 0;
                        String phone = (uData['phone'] ?? '').toString();
                        String lastAddress = '';
                        for (final j in jobs) {
                          final jd = j.data() as Map<String, dynamic>;
                          if (jd['status'] == 'completed') {
                            totalSpend +=
                                (jd['price'] as num?)?.toDouble() ?? 0.0;
                          }
                          if (phone.isEmpty) {
                            phone =
                                (jd['customerPhone'] ?? '').toString().trim();
                          }
                          if (lastAddress.isEmpty) {
                            lastAddress =
                                (jd['address'] ?? '').toString().trim();
                          }
                        }

                        final name =
                            (uData['displayName'] ??
                                    uData['name'] ??
                                    'Customer')
                                .toString();
                        final email = (uData['email'] ?? '').toString();

                        return Material(
                          color: c.surface,
                          borderRadius: BorderRadius.circular(18),
                          child: InkWell(
                            onTap: () => _showCustomerDetailSheet(
                              context,
                              name: name,
                              email: email,
                              phone: phone,
                              lastAddress: lastAddress,
                              totalSpend: totalSpend,
                              joined: parseHqTimestamp(uData['createdAt']),
                              jobs: jobs,
                            ),
                            borderRadius: BorderRadius.circular(18),
                            child: Container(
                              padding: const EdgeInsets.all(15),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(18),
                                border: Border.all(color: c.border),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 23,
                                    backgroundColor: c.teal.withValues(
                                      alpha: 0.14,
                                    ),
                                    child: Text(
                                      name.isNotEmpty
                                          ? name[0].toUpperCase()
                                          : 'C',
                                      style: TextStyle(
                                        color: c.teal,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 17,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 15.5,
                                            color: c.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          email.isNotEmpty ? email : phone,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: c.textSecondary,
                                            fontSize: 12.5,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 6,
                                          children: [
                                            HqStatusBadge(
                                              label: '${jobs.length} bookings',
                                              color: c.accentBlue,
                                              compact: true,
                                            ),
                                            if (totalSpend > 0)
                                              HqStatusBadge(
                                                label:
                                                    'Spent ${formatHqCurrency(totalSpend)}',
                                                color: c.emerald,
                                                compact: true,
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: c.textMuted,
                                  ),
                                ],
                              ),
                            ),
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

  void _showCustomerDetailSheet(
    BuildContext context, {
    required String name,
    required String email,
    required String phone,
    required String lastAddress,
    required double totalSpend,
    required DateTime? joined,
    required List<QueryDocumentSnapshot> jobs,
  }) {
    final c = AdminColors.of(context);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(top: BorderSide(color: c.borderStrong)),
        ),
        child: Column(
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
                    radius: 22,
                    backgroundColor: c.teal.withValues(alpha: 0.16),
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : 'C',
                      style: TextStyle(
                        color: c.teal,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (joined != null)
                          Text(
                            'Joined ${DateFormat('MMM d, yyyy').format(joined)}',
                            style: TextStyle(
                              color: c.textSecondary,
                              fontSize: 12,
                            ),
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
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: c.surfaceElevated,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: c.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'BOOKINGS',
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  jobs.length.toString(),
                                  style: TextStyle(
                                    color: c.textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(width: 1, height: 28, color: c.border),
                          Expanded(
                            child: Column(
                              children: [
                                Text(
                                  'TOTAL SPEND',
                                  style: TextStyle(
                                    color: c.textMuted,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  formatHqCurrency(totalSpend),
                                  style: TextStyle(
                                    color: c.emerald,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (email.isNotEmpty)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.email_outlined, color: c.textSecondary),
                        title: Text(
                          email,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: IconButton(
                          icon: Icon(
                            Icons.mail_outline_rounded,
                            color: c.accentBlue,
                          ),
                          onPressed: () =>
                              launchUrl(Uri.parse('mailto:$email')),
                        ),
                      ),
                    if (phone.isNotEmpty)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.phone_outlined, color: c.textSecondary),
                        title: Text(
                          phone,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        trailing: IconButton(
                          icon: Icon(
                            Icons.phone_in_talk_rounded,
                            color: c.emerald,
                          ),
                          onPressed: () => launchUrl(Uri.parse('tel:$phone')),
                        ),
                      ),
                    if (lastAddress.isNotEmpty)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.location_on_outlined,
                          color: c.textSecondary,
                        ),
                        title: Text(
                          lastAddress,
                          style: TextStyle(
                            color: c.textPrimary,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    const SizedBox(height: 14),
                    HqSectionTitle(
                      title: 'Booking History',
                      accent: c.indigo,
                    ),
                    const SizedBox(height: 10),
                    if (jobs.isEmpty)
                      Text(
                        'No service bookings created by this customer yet.',
                        style: TextStyle(color: c.textSecondary),
                      )
                    else
                      ...jobs.map((doc) {
                        final jd = doc.data() as Map<String, dynamic>;
                        final title = (jd['title'] ?? 'Service').toString();
                        final status = (jd['status'] ?? 'pending').toString();
                        final price =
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
                              title,
                              style: TextStyle(
                                color: c.textPrimary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                            subtitle: Text(
                              dt != null
                                  ? DateFormat('MMM d, h:mm a').format(dt)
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
                                if (price > 0)
                                  Text(
                                    formatHqCurrency(price),
                                    style: TextStyle(
                                      color: c.textPrimary,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 13,
                                    ),
                                  ),
                                const SizedBox(height: 3),
                                HqStatusBadge.forStatus(
                                  c,
                                  status,
                                  compact: true,
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

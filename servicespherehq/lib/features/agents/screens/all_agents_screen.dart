import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';

class AllAgentsScreen extends StatefulWidget {
  const AllAgentsScreen({super.key});

  @override
  State<AllAgentsScreen> createState() => _AllAgentsScreenState();
}

class _AllAgentsScreenState extends State<AllAgentsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = "";

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    final bgColor = isDark ? const Color(0xFF0F172A) : const Color(0xFFF4F7FC);
    final cardColor = isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);

    return Scaffold(
      backgroundColor: bgColor,
      body: CustomScrollView(
        slivers: [
          // --- 1. MODERN APP BAR ---
          SliverAppBar(
            expandedHeight: 120.0,
            floating: true,
            pinned: true,
            elevation: 0,
            backgroundColor: bgColor,
            iconTheme: IconThemeData(color: textColor),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
              title: Text(
                "Agent Management",
                style: TextStyle(
                  color: textColor,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
                ),
              ),
              background: Container(color: bgColor),
            ),
          ),

          // --- 2. PREMIUM SEARCH BAR ---
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Container(
                decoration: BoxDecoration(
                  color: cardColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.3 : 0.04),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _searchController,
                  onChanged: (val) =>
                      setState(() => _searchQuery = val.toLowerCase()),
                  style: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: "Search Name, Phone or Category...",
                    hintStyle: TextStyle(
                      color: isDark ? Colors.grey[500] : Colors.grey[400],
                    ),
                    prefixIcon: Icon(
                      Icons.search_rounded,
                      color: isDark ? Colors.grey[400] : Colors.grey,
                    ),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: Icon(
                              Icons.clear_rounded,
                              color: isDark ? Colors.grey[400] : Colors.grey,
                            ),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = "");
                            },
                          )
                        : null,
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 18),
                  ),
                ),
              ),
            ),
          ),

          // --- 3. AGENT LIST ---
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('agents').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return SliverFillRemaining(
                  child: Center(
                    child: Text(
                      "No agents registered yet.",
                      style: TextStyle(color: textColor),
                    ),
                  ),
                );
              }

              final allDocs = snapshot.data!.docs;

              final filteredDocs = allDocs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final name = (data['name'] ?? '').toString().toLowerCase();
                final phone = (data['phone'] ?? '').toString().toLowerCase();
                final category = (data['category'] ?? '')
                    .toString()
                    .toLowerCase();
                return name.contains(_searchQuery) ||
                    phone.contains(_searchQuery) ||
                    category.contains(_searchQuery);
              }).toList();

              if (filteredDocs.isEmpty) {
                return SliverFillRemaining(
                  child: Center(
                    child: Text(
                      "No matching agents found.",
                      style: TextStyle(color: textColor),
                    ),
                  ),
                );
              }

              return SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final data =
                      filteredDocs[index].data() as Map<String, dynamic>;
                  return _AgentDetailCard(
                    data: data,
                    uid: filteredDocs[index].id,
                    isDark: isDark,
                  );
                }, childCount: filteredDocs.length),
              );
            },
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 40)),
        ],
      ),
    );
  }
}

class _AgentDetailCard extends StatefulWidget {
  final Map<String, dynamic> data;
  final String uid;
  final bool isDark;

  const _AgentDetailCard({
    required this.data,
    required this.uid,
    required this.isDark,
  });

  @override
  State<_AgentDetailCard> createState() => _AgentDetailCardState();
}

class _AgentDetailCardState extends State<_AgentDetailCard> {
  // --- SMART RECHARGE DIALOG ---
  Future<void> _showRechargeDialog() async {
    final amountController = TextEditingController();
    final cardColor = widget.isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = widget.isDark ? Colors.white : const Color(0xFF1E293B);

    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          "Add Wallet Credit",
          style: TextStyle(fontWeight: FontWeight.w800, color: textColor),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Amount received (Cash/UPI):",
              style: TextStyle(
                color: widget.isDark ? Colors.grey[400] : Colors.grey,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: amountController,
              keyboardType: TextInputType.number,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 20,
                color: textColor,
              ),
              decoration: InputDecoration(
                prefixText: "₹ ",
                prefixStyle: TextStyle(
                  color: textColor,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
                filled: true,
                fillColor: widget.isDark
                    ? const Color(0xFF0F172A)
                    : Colors.grey.shade100,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              "Quick Select:",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: textColor,
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [100, 500, 1000, 2000].map((amt) {
                return ActionChip(
                  label: Text("₹$amt"),
                  backgroundColor: widget.isDark
                      ? Colors.green.withOpacity(0.15)
                      : Colors.green.shade50,
                  side: BorderSide.none,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  labelStyle: TextStyle(
                    color: widget.isDark
                        ? Colors.greenAccent
                        : Colors.green.shade800,
                    fontWeight: FontWeight.bold,
                  ),
                  onPressed: () => amountController.text = amt.toString(),
                );
              }).toList(),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              "Cancel",
              style: TextStyle(
                color: widget.isDark ? Colors.grey[400] : Colors.grey,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () async {
              final amount = double.tryParse(amountController.text);
              if (amount != null && amount > 0) {
                Navigator.pop(ctx);
                await _processRecharge(amount);
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Text(
              "Add Credit",
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _processRecharge(double amount) async {
    try {
      await FirebaseFirestore.instance
          .collection('agents')
          .doc(widget.uid)
          .update({'walletBalance': FieldValue.increment(amount)});
      await FirebaseFirestore.instance.collection('walletTransactions').add({
        'agentId': widget.uid,
        'amount': amount,
        'type': 'credit',
        'description': 'Admin Recharge (Cash)',
        'timestamp': FieldValue.serverTimestamp(),
      });
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("₹${amount.toInt()} added successfully!"),
            backgroundColor: Colors.green,
          ),
        );
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
    }
  }

  Future<void> _makeCall(String? phone) async {
    if (phone != null) await launchUrl(Uri.parse('tel:$phone'));
  }

  Future<void> _sendEmail(String? email) async {
    if (email != null) await launchUrl(Uri.parse('mailto:$email'));
  }

  @override
  Widget build(BuildContext context) {
    final String name = widget.data['name'] ?? 'Unknown';
    final String email = widget.data['email'] ?? 'No Email';
    final String phone = widget.data['phone'] ?? 'No Phone';
    final String category = widget.data['category'] ?? 'Unassigned';
    final bool isVerified = widget.data['isVerified'] ?? false;
    final double walletBalance = (widget.data['walletBalance'] ?? 0).toDouble();
    final Map<String, dynamic> bankDetails = widget.data['bankDetails'] ?? {};
    final String bankName = bankDetails['bankName'] ?? 'Not Added';

    final cardColor = widget.isDark ? const Color(0xFF1E293B) : Colors.white;
    final textColor = widget.isDark ? Colors.white : Colors.black87;
    final subTextColor = widget.isDark ? Colors.grey[400] : Colors.grey[600];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(widget.isDark ? 0.3 : 0.04),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
        ), // Removes the ugly ExpansionTile border line
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          childrenPadding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          leading: Stack(
            children: [
              CircleAvatar(
                radius: 26,
                backgroundColor: isVerified
                    ? Colors.blue.withOpacity(0.15)
                    : Colors.orange.withOpacity(0.15),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: TextStyle(
                    color: isVerified ? Colors.blue : Colors.orange,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
              if (isVerified)
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    padding: const EdgeInsets.all(2),
                    decoration: BoxDecoration(
                      color: cardColor,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: Colors.blue,
                    ),
                  ),
                ),
            ],
          ),
          title: Text(
            name,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
              color: textColor,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              Row(
                children: [
                  _buildTag(
                    category,
                    widget.isDark ? Colors.white10 : Colors.grey.shade200,
                    widget.isDark ? Colors.white70 : Colors.black54,
                  ),
                  const SizedBox(width: 8),
                  _buildTag(
                    "₹${walletBalance.toStringAsFixed(0)}",
                    walletBalance < 0
                        ? Colors.red.withOpacity(0.15)
                        : Colors.green.withOpacity(0.15),
                    walletBalance < 0
                        ? Colors.redAccent
                        : (widget.isDark
                              ? Colors.greenAccent
                              : Colors.green[800]!),
                  ),
                ],
              ),
            ],
          ),
          children: [
            Divider(
              height: 24,
              color: widget.isDark ? Colors.white10 : Colors.grey.shade100,
            ),

            // Quick Actions Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildActionButton(
                  Icons.phone_rounded,
                  "Call",
                  Colors.green,
                  () => _makeCall(phone),
                  cardColor,
                ),
                _buildActionButton(
                  Icons.email_rounded,
                  "Email",
                  Colors.blueGrey,
                  () => _sendEmail(email),
                  cardColor,
                ),
                _buildActionButton(
                  Icons.add_card_rounded,
                  "Recharge",
                  Colors.blue,
                  _showRechargeDialog,
                  cardColor,
                ),
              ],
            ),

            const SizedBox(height: 24),

            Text(
              "Details",
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: widget.isDark ? Colors.grey[500] : Colors.grey,
                fontSize: 12,
                letterSpacing: 1.0,
              ),
            ),
            const SizedBox(height: 12),
            _buildInfoRow(Icons.email_outlined, email, textColor, subTextColor),
            const SizedBox(height: 10),
            _buildInfoRow(Icons.phone_outlined, phone, textColor, subTextColor),
            const SizedBox(height: 10),
            _buildInfoRow(
              Icons.account_balance_outlined,
              "Bank: $bankName",
              textColor,
              subTextColor,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTag(String text, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        text,
        style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildActionButton(
    IconData icon,
    String label,
    Color color,
    VoidCallback onTap,
    Color cardColor,
  ) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 24),
        decoration: BoxDecoration(
          color: color.withOpacity(0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 22),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(
    IconData icon,
    String text,
    Color textColor,
    Color? subTextColor,
  ) {
    return Row(
      children: [
        Icon(icon, size: 18, color: subTextColor),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              color: textColor,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

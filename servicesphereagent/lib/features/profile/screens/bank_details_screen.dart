import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BankDetailsScreen extends StatefulWidget {
  const BankDetailsScreen({super.key});

  @override
  State<BankDetailsScreen> createState() => _BankDetailsScreenState();
}

class _BankDetailsScreenState extends State<BankDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _holderNameController = TextEditingController();
  final _accountNumberController = TextEditingController();
  final _ifscController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _upiController = TextEditingController();

  bool _isLoading = false;

  static const List<String> _bankOptions = [
    'HDFC Bank',
    'ICICI Bank',
    'State Bank of India (SBI)',
    'Axis Bank',
    'Kotak Mahindra Bank',
    'IndusInd Bank',
    'Yes Bank',
    'Punjab National Bank (PNB)',
  ];

  @override
  void initState() {
    super.initState();
    _loadBankDetails();
  }

  @override
  void dispose() {
    _holderNameController.dispose();
    _accountNumberController.dispose();
    _ifscController.dispose();
    _bankNameController.dispose();
    _upiController.dispose();
    super.dispose();
  }

  Future<void> _loadBankDetails() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final doc = await FirebaseFirestore.instance
        .collection('agents')
        .doc(user.uid)
        .get();

    if (doc.exists) {
      final rootData = doc.data() ?? {};
      final bankData = rootData['bankDetails'] as Map<String, dynamic>?;
      if (bankData != null) {
        _holderNameController.text = bankData['holderName'] ?? '';
        _accountNumberController.text = bankData['accountNumber'] ?? '';
        _ifscController.text = bankData['ifscCode'] ?? '';
        _bankNameController.text = bankData['bankName'] ?? '';
      }
      _upiController.text =
          (bankData?['upiId'] ?? rootData['upiId'] ?? '').toString();
      if (mounted) setState(() {});
    }
  }

  Future<void> _saveDetails() async {
    if (!_formKey.currentState!.validate()) return;
    if (_bankNameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select a Bank Name")),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      final upiId = _upiController.text.trim();
      await FirebaseFirestore.instance
          .collection('agents')
          .doc(user!.uid)
          .update({
            'upiId': upiId,
            'bankDetails': {
              'holderName': _holderNameController.text.trim(),
              'accountNumber': _accountNumberController.text.trim(),
              'ifscCode': _ifscController.text.trim().toUpperCase(),
              'bankName': _bankNameController.text.trim(),
              'upiId': upiId,
              'updatedAt': FieldValue.serverTimestamp(),
            },
          });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Bank details saved!"),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF121212) : const Color(0xFFF4F7FC);
    final textColor = isDark ? Colors.white : const Color(0xFF1E293B);
    final subTextColor = isDark ? Colors.grey[400] : const Color(0xFF64748B);

    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        title: Text(
          "Bank Details",
          style: TextStyle(
            color: textColor,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(
            Icons.arrow_back_ios_new_rounded,
            color: textColor,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                "Payout Information",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: textColor,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                "Enter your account details to receive your automated wallet withdrawals.",
                style: TextStyle(
                  color: subTextColor,
                  fontSize: 13,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 30),

              _buildInputLabel("Bank Name", textColor),
              Autocomplete<String>(
                optionsBuilder: (TextEditingValue textEditingValue) {
                  if (textEditingValue.text == '')
                    return const Iterable<String>.empty();
                  return _bankOptions.where(
                    (String option) => option.toLowerCase().contains(
                      textEditingValue.text.toLowerCase(),
                    ),
                  );
                },
                onSelected: (String selection) =>
                    _bankNameController.text = selection,
                fieldViewBuilder:
                    (context, controller, focusNode, onFieldSubmitted) {
                      if (_bankNameController.text.isNotEmpty &&
                          controller.text.isEmpty) {
                        controller.text = _bankNameController.text;
                      }
                      return TextFormField(
                        controller: controller,
                        focusNode: focusNode,
                        onChanged: (val) => _bankNameController.text = val,
                        style: TextStyle(
                          color: textColor,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: _inputDecoration(
                          isDark,
                          "Search bank (e.g. HDFC)",
                          Icons.account_balance_rounded,
                        ),
                        validator: (val) => val!.isEmpty ? "Required" : null,
                      );
                    },
              ),
              const SizedBox(height: 20),

              _buildInputLabel("Account Holder Name", textColor),
              TextFormField(
                controller: _holderNameController,
                style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
                textCapitalization: TextCapitalization.words,
                decoration: _inputDecoration(
                  isDark,
                  "Name as per passbook",
                  Icons.person_rounded,
                ),
                validator: (val) => val!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 20),

              _buildInputLabel("Account Number", textColor),
              TextFormField(
                controller: _accountNumberController,
                keyboardType: TextInputType.number,
                style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
                decoration: _inputDecoration(
                  isDark,
                  "Enter account number",
                  Icons.numbers_rounded,
                ),
                validator: (val) => val!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 20),

              _buildInputLabel("IFSC Code", textColor),
              TextFormField(
                controller: _ifscController,
                textCapitalization: TextCapitalization.characters,
                style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
                decoration: _inputDecoration(
                  isDark,
                  "e.g. SBIN0001234",
                  Icons.qr_code_rounded,
                ),
                validator: (val) => val!.isEmpty ? "Required" : null,
              ),
              const SizedBox(height: 20),

              _buildInputLabel("UPI ID (For Instant Payouts)", textColor),
              TextFormField(
                controller: _upiController,
                keyboardType: TextInputType.emailAddress,
                style: TextStyle(color: textColor, fontWeight: FontWeight.w600),
                decoration: _inputDecoration(
                  isDark,
                  "e.g. name@okaxis (optional)",
                  Icons.alternate_email_rounded,
                ),
                validator: (val) {
                  final trimmed = val?.trim() ?? '';
                  if (trimmed.isNotEmpty && !trimmed.contains('@')) {
                    return "Enter a valid UPI ID (e.g. name@upi)";
                  }
                  return null;
                },
              ),

              const SizedBox(height: 40),

              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _saveDetails,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: theme.primaryColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    elevation: 0,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          height: 24,
                          width: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2.5,
                          ),
                        )
                      : const Text(
                          "Save Bank Details",
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildInputLabel(String text, Color textColor) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, left: 4),
      child: Text(
        text,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 13,
          color: textColor,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(bool isDark, String hint, IconData icon) {
    final fillColor = isDark ? const Color(0xFF2A2A2A) : Colors.white;
    final borderColor = isDark ? Colors.white10 : Colors.grey.shade300;

    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(
        color: isDark ? Colors.grey[500] : Colors.grey.shade400,
        fontSize: 14,
      ),
      prefixIcon: Icon(
        icon,
        color: isDark ? Colors.grey[400] : Colors.grey,
        size: 22,
      ),
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(vertical: 16, horizontal: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: Colors.blueAccent, width: 2),
      ),
    );
  }
}

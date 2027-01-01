import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:servicesphere/features/jobs/models/job_bill_helper.dart';

/// Pure bill data model assembled from a Firestore `serviceRequests` record
/// for non-GST ServiceSphere official receipts.
class ServiceBillData {
  final String invoiceNumber;
  final String jobId;
  final String title;
  final String category;
  final String customerName;
  final String customerPhone;
  final String serviceAddress;
  final String partnerName;
  final DateTime billedAt;
  final String paymentMethodLabel;
  final String paymentReference;
  final String paymentStatusLabel;
  final JobBillBreakdown breakdown;
  final double grandTotal;

  const ServiceBillData({
    required this.invoiceNumber,
    required this.jobId,
    required this.title,
    required this.category,
    required this.customerName,
    required this.customerPhone,
    required this.serviceAddress,
    required this.partnerName,
    required this.billedAt,
    required this.paymentMethodLabel,
    required this.paymentReference,
    required this.paymentStatusLabel,
    required this.breakdown,
    required this.grandTotal,
  });

  String get suggestedFileName => 'ServiceSphere_Bill_$invoiceNumber.pdf';
}

/// Builds itemized non-GST PDF Service Bills & Payment Receipts.
class ServiceBillPdfService {
  ServiceBillPdfService._();

  static final NumberFormat _currencyFmt = NumberFormat('#,##0.00');
  static final DateFormat _dateFmt = DateFormat('dd MMM yyyy, hh:mm a');

  static String formatRs(double amount) =>
      'Rs. ${_currencyFmt.format(amount < 0 ? 0 : amount)}';

  /// Built-in Helvetica covers Latin-1/WinAnsi; normalize common Unicode
  /// punctuation (bullet, rupee sign, em-dash, curly quotes) cleanly.
  static String _pdfSafe(String raw) => raw
      .replaceAll('\u2022', '|')
      .replaceAll('\u20B9', 'Rs. ')
      .replaceAll('\u2014', '-')
      .replaceAll('\u2013', '-')
      .replaceAll('\u2018', "'")
      .replaceAll('\u2019', "'")
      .replaceAll('\u201C', '"')
      .replaceAll('\u201D', '"');

  static DateTime _parseTimestamp(dynamic raw) {
    if (raw is Timestamp) return raw.toDate();
    if (raw is DateTime) return raw;
    if (raw is String) {
      final parsed = DateTime.tryParse(raw);
      if (parsed != null) return parsed;
    }
    return DateTime.now();
  }

  static ServiceBillData buildBillData({
    required String jobId,
    required Map<String, dynamic> jobData,
    String? fallbackCustomerName,
    DateTime? nowOverride,
  }) {
    final breakdown = JobBillBreakdown.fromJobMap(jobData);
    final rawTotal = ((jobData['price'] ?? 0) as num).toDouble();
    final double grandTotal =
        breakdown.grandTotal > 0 ? breakdown.grandTotal : rawTotal;

    final cleanId = jobId
        .replaceAll(RegExp(r'[^A-Za-z0-9]'), '')
        .toUpperCase()
        .padRight(6, '0');
    final shortCode = cleanId.substring(0, 6);
    final billedAt =
        jobData['paidAt'] != null
            ? _parseTimestamp(jobData['paidAt'])
            : (jobData['completedAt'] != null
                ? _parseTimestamp(jobData['completedAt'])
                : (jobData['createdAt'] != null
                    ? _parseTimestamp(jobData['createdAt'])
                    : (nowOverride ?? DateTime.now())));

    final invoiceNumber =
        'SS-${DateFormat('yyyyMMdd').format(billedAt)}-$shortCode';

    String resolvedCustomerName =
        (jobData['customerName'] ?? fallbackCustomerName ?? '').toString().trim();
    if (resolvedCustomerName.isEmpty && Firebase.apps.isNotEmpty) {
      final user = FirebaseAuth.instance.currentUser;
      resolvedCustomerName = (user?.displayName ?? '').trim();
    }
    if (resolvedCustomerName.isEmpty) {
      resolvedCustomerName = 'ServiceSphere Customer';
    }

    final rawMethod = (jobData['paymentMethod'] ?? '').toString().trim().toLowerCase();
    final rawPaymentStatus =
        (jobData['paymentStatus'] ?? '').toString().trim().toLowerCase();
    final razorpayPayId = (jobData['razorpayPaymentId'] ?? '').toString().trim();
    final razorpayOrderId = (jobData['razorpayOrderId'] ?? '').toString().trim();

    final bool isOnline = rawMethod == 'online' || razorpayPayId.isNotEmpty;
    final String paymentMethodLabel =
        isOnline ? 'Online (Razorpay UPI / Card)' : 'Cash on Service';

    final String paymentReference = razorpayPayId.isNotEmpty
        ? razorpayPayId
        : (razorpayOrderId.isNotEmpty
            ? razorpayOrderId
            : (rawPaymentStatus == 'paid' ? 'CASH-SETTLED' : 'PENDING'));

    final String paymentStatusLabel =
        rawPaymentStatus == 'paid' ? 'PAID' : 'DUE / PENDING';

    return ServiceBillData(
      invoiceNumber: invoiceNumber,
      jobId: jobId,
      title: (jobData['title'] ?? 'Home Service Booking').toString().trim(),
      category: (jobData['category'] ?? 'Home Service').toString().trim(),
      customerName: resolvedCustomerName,
      customerPhone: (jobData['customerPhone'] ?? '').toString().trim(),
      serviceAddress:
          (jobData['address'] ?? 'Service address on file').toString().trim(),
      partnerName:
          (jobData['agentName'] ?? 'Verified ServiceSphere Partner')
              .toString()
              .trim(),
      billedAt: billedAt,
      paymentMethodLabel: paymentMethodLabel,
      paymentReference: paymentReference,
      paymentStatusLabel: paymentStatusLabel,
      breakdown: breakdown,
      grandTotal: grandTotal,
    );
  }

  static Future<pw.MemoryImage?> _tryLoadBrandLogo() async {
    try {
      final data = await rootBundle.load('lib/assets/images/logo.png');
      return pw.MemoryImage(data.buffer.asUint8List());
    } catch (_) {
      return null;
    }
  }

  /// Generates crisp printable & shareable PDF bytes with NO GST line items.
  static Future<Uint8List> generatePdfBytes({
    required String jobId,
    required Map<String, dynamic> jobData,
    String? fallbackCustomerName,
  }) async {
    final bill = buildBillData(
      jobId: jobId,
      jobData: jobData,
      fallbackCustomerName: fallbackCustomerName,
    );
    final logoImage = await _tryLoadBrandLogo();

    final navy = PdfColor.fromInt(0xFF0F172A);
    final brandBlue = PdfColor.fromInt(0xFF2563EB);
    final slate = PdfColor.fromInt(0xFF475569);
    final muted = PdfColor.fromInt(0xFF64748B);
    final surface = PdfColor.fromInt(0xFFF8FAFC);
    final border = PdfColor.fromInt(0xFFE2E8F0);
    final emerald = PdfColor.fromInt(0xFF059669);
    final amber = PdfColor.fromInt(0xFFD97706);
    final isPaid = bill.paymentStatusLabel == 'PAID';

    final doc = pw.Document(
      title: 'ServiceSphere Service Bill ${bill.invoiceNumber}',
      author: 'ServiceSphere',
      creator: 'ServiceSphere Customer App',
    );

    final baseAmount = bill.breakdown.basePrice > 0
        ? bill.breakdown.basePrice
        : bill.grandTotal;

    final lineRows = <({String name, String detail, double amount})>[
      (
        name: _pdfSafe(bill.title),
        detail: _pdfSafe('${bill.category} | Base Accepted Quote'),
        amount: baseAmount,
      ),
      ...bill.breakdown.approvedItems.map(
        (item) => (
          name: _pdfSafe(item.title),
          detail: _pdfSafe(
            item.notes.isNotEmpty
                ? '${item.category} | ${item.notes}'
                : '${item.category} | Approved On-Site Add-on',
          ),
          amount: item.amount,
        ),
      ),
    ];

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          // Header Banner
          pw.Container(
            padding: const pw.EdgeInsets.all(18),
            decoration: pw.BoxDecoration(
              color: navy,
              borderRadius: pw.BorderRadius.circular(10),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                pw.Row(
                  children: [
                    if (logoImage != null) ...[
                      pw.Container(
                        width: 42,
                        height: 42,
                        decoration: pw.BoxDecoration(
                          borderRadius: pw.BorderRadius.circular(8),
                        ),
                        child: pw.ClipRRect(
                          horizontalRadius: 8,
                          verticalRadius: 8,
                          child: pw.Image(logoImage, fit: pw.BoxFit.cover),
                        ),
                      ),
                      pw.SizedBox(width: 12),
                    ],
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(
                          'ServiceSphere',
                          style: pw.TextStyle(
                            color: PdfColors.white,
                            fontSize: 19,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                        pw.SizedBox(height: 2),
                        pw.Text(
                          'OFFICIAL SERVICE BILL & RECEIPT',
                          style: pw.TextStyle(
                            color: PdfColor.fromInt(0xFF93C5FD),
                            fontSize: 9.5,
                            fontWeight: pw.FontWeight.bold,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: pw.BoxDecoration(
                    color: isPaid ? emerald : amber,
                    borderRadius: pw.BorderRadius.circular(20),
                  ),
                  child: pw.Text(
                    bill.paymentStatusLabel,
                    style: pw.TextStyle(
                      color: PdfColors.white,
                      fontSize: 9.5,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          pw.SizedBox(height: 16),

          // Receipt Metadata + Customer / Partner Cards
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: surface,
                    border: pw.Border.all(color: border),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'BILLED TO',
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: muted,
                          letterSpacing: 0.8,
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Text(
                        _pdfSafe(bill.customerName),
                        style: pw.TextStyle(
                          fontSize: 12,
                          fontWeight: pw.FontWeight.bold,
                          color: navy,
                        ),
                      ),
                      if (bill.customerPhone.isNotEmpty) ...[
                        pw.SizedBox(height: 2),
                        pw.Text(
                          _pdfSafe(bill.customerPhone),
                          style: pw.TextStyle(fontSize: 9.5, color: slate),
                        ),
                      ],
                      pw.SizedBox(height: 4),
                      pw.Text(
                        _pdfSafe(bill.serviceAddress),
                        style: pw.TextStyle(fontSize: 9.5, color: slate),
                      ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 12),
              pw.Expanded(
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: surface,
                    border: pw.Border.all(color: border),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      _metaLine('Receipt No.', bill.invoiceNumber, muted, navy),
                      pw.SizedBox(height: 4),
                      _metaLine(
                        'Bill Date',
                        _dateFmt.format(bill.billedAt),
                        muted,
                        navy,
                      ),
                      pw.SizedBox(height: 4),
                      _metaLine('Booking ID', bill.jobId, muted, navy),
                      pw.SizedBox(height: 4),
                      _metaLine(
                        'Service Partner',
                        _pdfSafe(bill.partnerName),
                        muted,
                        navy,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 18),

          // Itemized Table
          pw.Table(
            border: pw.TableBorder.all(color: border, width: 0.7),
            columnWidths: {
              0: const pw.FlexColumnWidth(0.7),
              1: const pw.FlexColumnWidth(4.5),
              2: const pw.FlexColumnWidth(1.8),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: navy),
                children: [
                  _tableCell('#', isHeader: true),
                  _tableCell('Service Description', isHeader: true),
                  _tableCell(
                    'Amount',
                    isHeader: true,
                    align: pw.TextAlign.right,
                  ),
                ],
              ),
              ...lineRows.asMap().entries.map((entry) {
                final idx = entry.key;
                final row = entry.value;
                return pw.TableRow(
                  decoration: pw.BoxDecoration(
                    color: idx.isOdd ? surface : PdfColors.white,
                  ),
                  children: [
                    _tableCell('${idx + 1}', color: slate),
                    pw.Padding(
                      padding: const pw.EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text(
                            row.name,
                            style: pw.TextStyle(
                              fontSize: 10.5,
                              fontWeight: pw.FontWeight.bold,
                              color: navy,
                            ),
                          ),
                          pw.SizedBox(height: 2),
                          pw.Text(
                            row.detail,
                            style: pw.TextStyle(fontSize: 9, color: muted),
                          ),
                        ],
                      ),
                    ),
                    _tableCell(
                      formatRs(row.amount),
                      color: navy,
                      bold: true,
                      align: pw.TextAlign.right,
                    ),
                  ],
                );
              }),
            ],
          ),

          pw.SizedBox(height: 16),

          // Totals & Payment Info
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                flex: 6,
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: surface,
                    border: pw.Border.all(color: border),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.start,
                    children: [
                      pw.Text(
                        'PAYMENT DETAILS',
                        style: pw.TextStyle(
                          fontSize: 8.5,
                          fontWeight: pw.FontWeight.bold,
                          color: muted,
                          letterSpacing: 0.8,
                        ),
                      ),
                      pw.SizedBox(height: 5),
                      pw.Text(
                        bill.paymentMethodLabel,
                        style: pw.TextStyle(
                          fontSize: 10.5,
                          fontWeight: pw.FontWeight.bold,
                          color: navy,
                        ),
                      ),
                      pw.SizedBox(height: 3),
                      pw.Text(
                        'Reference ID: ${bill.paymentReference}',
                        style: pw.TextStyle(fontSize: 9.5, color: slate),
                      ),
                    ],
                  ),
                ),
              ),
              pw.SizedBox(width: 14),
              pw.Expanded(
                flex: 5,
                child: pw.Container(
                  padding: const pw.EdgeInsets.all(12),
                  decoration: pw.BoxDecoration(
                    color: surface,
                    border: pw.Border.all(color: border),
                    borderRadius: pw.BorderRadius.circular(8),
                  ),
                  child: pw.Column(
                    children: [
                      _summaryRow('Base Service Charge', formatRs(baseAmount), slate, navy),
                      if (bill.breakdown.approvedExtraTotal > 0) ...[
                        pw.SizedBox(height: 5),
                        _summaryRow(
                          'Approved Extra Work (${bill.breakdown.approvedItems.length})',
                          formatRs(bill.breakdown.approvedExtraTotal),
                          slate,
                          navy,
                        ),
                      ],
                      pw.SizedBox(height: 8),
                      pw.Divider(color: border, height: 1),
                      pw.SizedBox(height: 8),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            isPaid ? 'Total Paid' : 'Total Payable',
                            style: pw.TextStyle(
                              fontSize: 12,
                              fontWeight: pw.FontWeight.bold,
                              color: navy,
                            ),
                          ),
                          pw.Text(
                            formatRs(bill.grandTotal),
                            style: pw.TextStyle(
                              fontSize: 13.5,
                              fontWeight: pw.FontWeight.bold,
                              color: brandBlue,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          pw.SizedBox(height: 24),

          // Footer
          pw.Divider(color: border),
          pw.SizedBox(height: 8),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                'Thank you for choosing ServiceSphere.',
                style: pw.TextStyle(
                  fontSize: 9.5,
                  fontWeight: pw.FontWeight.bold,
                  color: slate,
                ),
              ),
              pw.Text(
                'Support: servicesphere.support@gmail.com',
                style: pw.TextStyle(fontSize: 9, color: muted),
              ),
            ],
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'This is a computer-generated service receipt for your booking record.',
            style: pw.TextStyle(fontSize: 8.5, color: muted),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _metaLine(
    String label,
    String value,
    PdfColor labelColor,
    PdfColor valueColor,
  ) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(
          label,
          style: pw.TextStyle(fontSize: 9, color: labelColor),
        ),
        pw.SizedBox(width: 8),
        pw.Expanded(
          child: pw.Text(
            value,
            textAlign: pw.TextAlign.right,
            style: pw.TextStyle(
              fontSize: 9.5,
              fontWeight: pw.FontWeight.bold,
              color: valueColor,
            ),
          ),
        ),
      ],
    );
  }

  static pw.Widget _summaryRow(
    String label,
    String value,
    PdfColor labelColor,
    PdfColor valueColor,
  ) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Expanded(
          child: pw.Text(
            label,
            style: pw.TextStyle(fontSize: 9.5, color: labelColor),
          ),
        ),
        pw.Text(
          value,
          style: pw.TextStyle(
            fontSize: 10,
            fontWeight: pw.FontWeight.bold,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  static pw.Widget _tableCell(
    String text, {
    bool isHeader = false,
    bool bold = false,
    PdfColor? color,
    pw.TextAlign align = pw.TextAlign.left,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      child: pw.Text(
        text,
        textAlign: align,
        style: pw.TextStyle(
          fontSize: isHeader ? 9.5 : 10,
          fontWeight:
              (isHeader || bold) ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: isHeader
              ? PdfColors.white
              : (color ?? PdfColor.fromInt(0xFF0F172A)),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:printing/printing.dart';
import 'package:servicesphere/core/services/service_bill_pdf_service.dart';
import 'package:servicesphere/core/theme/app_theme.dart';

/// In-app official PDF Service Bill preview with one-tap Share & Print actions.
class ServiceBillScreen extends StatelessWidget {
  final String jobId;
  final Map<String, dynamic> jobData;

  const ServiceBillScreen({
    super.key,
    required this.jobId,
    required this.jobData,
  });

  @override
  Widget build(BuildContext context) {
    final c = ServiceSphereColors.of(context);
    final bill = ServiceBillPdfService.buildBillData(
      jobId: jobId,
      jobData: jobData,
    );

    return Scaffold(
      backgroundColor: c.bg,
      appBar: AppBar(
        backgroundColor: c.surface,
        elevation: 0,
        centerTitle: true,
        title: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Service Bill PDF',
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 16.5,
                color: c.textPrimary,
              ),
            ),
            Text(
              bill.invoiceNumber,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: c.textSecondary,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Share / Save PDF',
            icon: Icon(Icons.share_rounded, color: c.primary),
            onPressed: () async {
              await HapticFeedback.lightImpact();
              final bytes = await ServiceBillPdfService.generatePdfBytes(
                jobId: jobId,
                jobData: jobData,
              );
              await Printing.sharePdf(
                bytes: bytes,
                filename: bill.suggestedFileName,
              );
            },
          ),
        ],
      ),
      body: PdfPreview(
        pdfFileName: bill.suggestedFileName,
        allowPrinting: true,
        allowSharing: true,
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        loadingWidget: Center(
          child: CircularProgressIndicator(color: c.primary),
        ),
        build: (_) => ServiceBillPdfService.generatePdfBytes(
          jobId: jobId,
          jobData: jobData,
        ),
      ),
    );
  }
}

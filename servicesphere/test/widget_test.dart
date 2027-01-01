import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:servicesphere/core/services/payment_gateway_service.dart';
import 'package:servicesphere/core/services/service_bill_pdf_service.dart';
import 'package:servicesphere/core/theme/app_theme.dart';
import 'package:servicesphere/features/auth/screens/login_screen.dart';
import 'package:servicesphere/features/auth/screens/signup_screen.dart';
import 'package:servicesphere/features/booking/location_picker_screen.dart';
import 'package:servicesphere/features/jobs/models/job_bill_helper.dart';
import 'package:servicesphere/features/jobs/screens/booking_checkout_screen.dart';
import 'package:servicesphere/features/jobs/widgets/booking_card.dart';
import 'package:servicesphere/features/jobs/widgets/job_status_timeline.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('JobStatusTimeline renders active lifecycle stages & hints', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLight(ThemeData.light().textTheme),
        home: const Scaffold(
          body: Column(
            children: [
              JobStatusTimeline(
                status: 'accepted',
                paymentStatus: 'pending',
              ),
              JobStatusTimeline(
                status: 'cancelled',
                paymentStatus: 'pending',
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Posted'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(
      find.text('Partner confirmed · Share Start Code upon arrival'),
      findsOneWidget,
    );
    expect(find.text('This service request was cancelled'), findsOneWidget);
  });

  testWidgets('BookingCard renders Start Code & checkout CTA in dark mode', (
    WidgetTester tester,
  ) async {
    bool openedCheckout = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildDark(ThemeData.dark().textTheme),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                BookingCard(
                  jobId: 'job-accepted-1',
                  data: const {
                    'title': 'Kitchen Tap Repair',
                    'category': 'Plumbing',
                    'status': 'accepted',
                    'paymentStatus': 'pending',
                    'price': 450,
                    'startOtp': '482910',
                    'agentName': 'Rohan Verma',
                    'agentRating': 4.8,
                  },
                ),
                BookingCard(
                  jobId: 'job-payment-2',
                  onOpenCheckout: () => openedCheckout = true,
                  data: const {
                    'title': 'AC Gas Refill',
                    'category': 'AC Repair',
                    'status': 'in_progress',
                    'paymentStatus': 'pending_payment',
                    'price': 1200,
                    'agentName': 'Aman Shah',
                    'agentRating': 4.9,
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(find.text('Kitchen Tap Repair'), findsOneWidget);
    expect(find.text('START CODE'), findsOneWidget);
    expect(find.text('482910'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);

    await tester.ensureVisible(find.text('Review Bill & Checkout · ₹1200'));
    await tester.pump();
    await tester.tap(find.text('Review Bill & Checkout · ₹1200'));
    await tester.pump();

    expect(openedCheckout, isTrue);
  });

  test('JobBillBreakdown computes base, approved extras, and live key', () {
    expect(PaymentGatewayService.liveKeyId, 'rzp_live_UIktlQvqdyTrL7');

    final bill = JobBillBreakdown.fromJobMap({
      'basePrice': 500,
      'price': 850,
      'extraWorkItems': [
        {'id': '1', 'title': 'Sofa Repair', 'amount': 350, 'status': 'approved'},
        {'id': '2', 'title': 'Bed Hinge', 'amount': 250, 'status': 'pending_approval'},
        {'id': '3', 'title': 'Extra Polish', 'amount': 400, 'status': 'declined'},
      ],
    });
    expect(bill.basePrice, 500);
    expect(bill.approvedExtraTotal, 350);
    expect(bill.pendingExtraTotal, 250);
    expect(bill.grandTotal, 850);
    expect(bill.hasPendingApprovals, isTrue);
  });

  testWidgets('BookingCheckoutScreen approves extra work and updates total', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    final controller = StreamController<Map<String, dynamic>>();
    bool responded = false;
    double? onlinePaidTotal;

    final baseJob = <String, dynamic>{
      'title': 'Safety Door Repair',
      'category': 'Carpentry',
      'agentName': 'Ramesh Verma',
      'agentRating': 4.9,
      'basePrice': 500,
      'price': 500,
      'paymentStatus': 'pending_payment',
      'extraWorkItems': [
        {
          'id': 'ext-1',
          'title': 'Sofa Frame Repair',
          'category': 'Additional Work',
          'notes': 'Replaced broken spring',
          'amount': 350,
          'status': 'pending_approval',
          'addedAtMs': 1700000,
        },
      ],
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLight(ThemeData.light().textTheme),
        home: BookingCheckoutScreen(
          jobId: 'job-checkout-1',
          initialData: baseJob,
          jobDataStreamOverride: controller.stream,
          onRespondExtraWorkOverride: (item, approve) async {
            responded = true;
            controller.add({
              ...baseJob,
              'price': approve ? 850 : 500,
              'extraWorkItems': [
                item.copyWith(status: approve ? 'approved' : 'declined').toMap(),
              ],
            });
          },
          onPayOnlineOverride: (total) async {
            onlinePaidTotal = total;
          },
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Expense Breakdown'), findsOneWidget);
    expect(find.text('₹500'), findsWidgets);
    expect(find.text('Approve (+₹350)'), findsOneWidget);

    await tester.ensureVisible(find.text('Approve (+₹350)'));
    await tester.pump();
    await tester.tap(find.text('Approve (+₹350)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    expect(responded, isTrue);
    expect(find.text('₹850'), findsOneWidget);
    expect(find.text('Pay ₹850 Online (Razorpay)'), findsOneWidget);

    await tester.ensureVisible(find.text('Pay ₹850 Online (Razorpay)'));
    await tester.pump();
    await tester.tap(find.text('Pay ₹850 Online (Razorpay)'));
    await tester.pump();
    await tester.pumpAndSettle();

    expect(onlinePaidTotal, 850.0);
    await controller.close();
  });

  testWidgets('LoginScreen & SignupScreen Studio auth UI', (tester) async {
    GoogleFonts.config.allowRuntimeFetching = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLight(ThemeData.light().textTheme),
        home: const LoginScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 650));

    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Welcome Back'), findsOneWidget);
    expect(find.text('Log In'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Forgot Password?'), findsOneWidget);

    await tester.ensureVisible(find.text('Create Account'));
    await tester.pump();
    await tester.tap(find.text('Create Account'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 650));

    expect(find.byType(SignupScreen), findsOneWidget);
    expect(find.text('Full Name'), findsOneWidget);
    expect(find.text('Confirm Password'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'Service123!',
    );
    await tester.pump();
    expect(find.text('Strong password'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Customer Forgot Password sheet dismisses cleanly without exceptions', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLight(ThemeData.light().textTheme),
        home: const LoginScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 650));

    await tester.ensureVisible(find.text('Forgot Password?'));
    await tester.pump();
    await tester.tap(find.text('Forgot Password?'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Reset Password'), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'invalid-email');
    await tester.pump();
    await tester.ensureVisible(find.text('Send Reset Link'));
    await tester.pump();
    await tester.tap(find.text('Send Reset Link'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 450));

    expect(find.text('Please enter a valid email address.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('ServiceBillPdfService builds GST-free PDF receipt with approved add-ons', () async {
    final jobData = <String, dynamic>{
      'title': 'Safety Door Fitting',
      'category': 'Carpentry',
      'customerName': 'Dhairya Dudakiya',
      'customerPhone': '9876543210',
      'address': 'Raiya Road, Rajkot',
      'agentName': 'Ramesh Vishwakarma',
      'basePrice': 500,
      'price': 850,
      'paymentMethod': 'online',
      'paymentStatus': 'paid',
      'razorpayPaymentId': 'pay_TEST98765',
      'paidAt': '2027-01-01T03:00:00',
      'extraWorkItems': [
        {
          'id': '1',
          'title': 'Extra Heavy Latch',
          'category': 'Parts & Materials',
          'notes': 'Stainless lock set',
          'amount': 350,
          'status': 'approved',
        },
        {
          'id': '2',
          'title': 'Declined Paint Job',
          'category': 'Additional Work',
          'amount': 200,
          'status': 'declined',
        },
      ],
    };

    final summary = ServiceBillPdfService.buildBillData(
      jobId: 'job991122',
      jobData: jobData,
    );

    expect(summary.grandTotal, 850.0);
    expect(summary.breakdown.approvedExtraTotal, 350.0);
    expect(summary.paymentStatusLabel, 'PAID');
    expect(summary.paymentMethodLabel, 'Online (Razorpay UPI / Card)');
    expect(summary.paymentReference, 'pay_TEST98765');
    expect(summary.invoiceNumber, 'SS-20270101-JOB991');

    final pdfBytes = await ServiceBillPdfService.generatePdfBytes(
      jobId: 'job991122',
      jobData: jobData,
    );
    expect(pdfBytes.length, greaterThan(1000));
    expect(String.fromCharCodes(pdfBytes.take(5)), '%PDF-');
  });

  testWidgets('Paid Checkout & completed BookingCard display PDF Bill buttons', (
    WidgetTester tester,
  ) async {
    const paidJobData = <String, dynamic>{
      'title': 'Tap Valve Replacement',
      'category': 'Plumbing',
      'agentName': 'Rohan Verma',
      'basePrice': 500,
      'price': 850,
      'status': 'completed',
      'paymentStatus': 'paid',
      'paymentMethod': 'online',
      'razorpayPaymentId': 'pay_XYZ123',
      'extraWorkItems': [
        {'id': '1', 'title': 'Brass Elbow', 'amount': 350, 'status': 'approved'},
      ],
    };

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLight(ThemeData.light().textTheme),
        home: const BookingCheckoutScreen(
          jobId: 'job-paid-bill-1',
          initialData: paidJobData,
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Payment Confirmed · ₹850'), findsOneWidget);
    expect(find.text('Download / View Bill (PDF)'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildLight(ThemeData.light().textTheme),
        home: const Scaffold(
          body: SingleChildScrollView(
            child: BookingCard(
              jobId: 'job-paid-bill-1',
              data: paidJobData,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Download Bill (PDF) · ₹850'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('LocationPickerScreen renders map pin, layer toggle, and Confirm CTA', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildDark(ThemeData.dark().textTheme),
        home: const LocationPickerScreen(autoLocateOnStart: false),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Choose Exact Location'), findsOneWidget);
    expect(find.text('Confirm Location'), findsOneWidget);
    expect(find.byIcon(Icons.layers_rounded), findsOneWidget);

    await tester.tap(find.byIcon(Icons.layers_rounded));
    await tester.pump();
    expect(find.byIcon(Icons.map_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

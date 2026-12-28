import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:servicesphere/core/theme/app_theme.dart';
import 'package:servicesphere/features/auth/screens/login_screen.dart';
import 'package:servicesphere/features/auth/screens/signup_screen.dart';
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

  testWidgets('BookingCard renders Start Code & payment CTA in dark mode', (
    WidgetTester tester,
  ) async {
    double? paidAmount;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.buildDark(ThemeData.dark().textTheme),
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                BookingCard(
                  jobId: 'job-accepted-1',
                  isProcessingPayment: false,
                  onPayOnline: (_) {},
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
                  isProcessingPayment: false,
                  onPayOnline: (price) => paidAmount = price,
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

    await tester.ensureVisible(find.text('Pay ₹1200 Online'));
    await tester.pump();
    await tester.tap(find.text('Pay ₹1200 Online'));
    await tester.pump();

    expect(paidAmount, 1200.0);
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
}

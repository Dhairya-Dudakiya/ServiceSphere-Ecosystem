import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:servicesphereagent/core/services/payment_gateway_service.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';
import 'package:servicesphereagent/features/auth/screens/agent_login_screen.dart';
import 'package:servicesphereagent/features/auth/screens/agent_profile_setup_screen.dart';
import 'package:servicesphereagent/features/auth/screens/agent_signup_screen.dart';
import 'package:servicesphereagent/features/auth/services/auth_services.dart';
import 'package:servicesphereagent/features/jobs/models/job_bill_helper.dart';
import 'package:servicesphereagent/features/jobs/screens/job_details_screen.dart'
    show AddExtraWorkSheet;
import 'package:servicesphereagent/features/dashboard/agent_home_screen.dart'
    as dashboard;
import 'package:servicesphereagent/features/jobs/widgets/job_card_widget.dart';
import 'package:servicesphereagent/features/jobs/widgets/partner_job_timeline.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('Partner JobCardWidget renders Direct Request & quote states', (
    WidgetTester tester,
  ) async {
    bool tapped = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: ListView(
            children: [
              dashboard.JobCardWidget(
                currentAgentId: 'agent-42',
                onTap: () => tapped = true,
                jobData: const {
                  'category': 'Plumbing',
                  'title': 'Pipe Leakage Fix',
                  'address': 'Raiya Road, Rajkot',
                  'price': 0,
                  'preferredAgentId': 'agent-42',
                },
              ),
              JobCardWidget(
                onTap: () {},
                jobData: const {
                  'category': 'Electrical',
                  'title': 'MCB Panel Check',
                  'address': 'Kalawad Road, Rajkot',
                  'status': 'accepted',
                  'price': 750,
                },
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('PLUMBING'), findsOneWidget);
    expect(find.text('DIRECT REQUEST'), findsOneWidget);
    expect(find.text('Pipe Leakage Fix'), findsOneWidget);
    expect(find.text('Send Quote'), findsOneWidget);

    expect(find.text('MCB Panel Check'), findsOneWidget);
    expect(find.text('ACCEPTED'), findsOneWidget);
    expect(find.text('₹750'), findsOneWidget);

    await tester.tap(find.text('Pipe Leakage Fix'));
    await tester.pump();
    expect(tapped, isTrue);
  });

  test('AgentColors share Studio dark & light palette tokens', () {
    const dark = AgentColors(isDark: true);
    const light = AgentColors(isDark: false);

    expect(dark.bg, const Color(0xFF0B0E14));
    expect(dark.surface, const Color(0xFF141923));
    expect(light.bg, const Color(0xFFF6F8FC));
    expect(light.surface, Colors.white);
  });

  testWidgets('PartnerJobTimeline renders stages & payment hints', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: const Scaffold(
          body: Column(
            children: [
              PartnerJobTimeline(
                status: 'in_progress',
                paymentStatus: 'paid',
              ),
              PartnerJobTimeline(
                status: 'cancelled',
                paymentStatus: 'pending',
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.text('Open'), findsOneWidget);
    expect(find.text('Done'), findsOneWidget);
    expect(
      find.text('Customer paid · Slide below & enter Completion Code'),
      findsOneWidget,
    );
    expect(find.text('This service request was cancelled'), findsOneWidget);
  });

  testWidgets('AgentLoginScreen & AgentSignupScreen Studio auth UI', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        home: const AgentLoginScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 650));

    expect(find.byType(AgentLoginScreen), findsOneWidget);
    expect(find.text('Service Partner'), findsOneWidget);
    expect(find.text('Log In to Partner Hub'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);
    expect(find.text('Why ServiceSphere Partners Grow Faster'), findsOneWidget);

    await tester.ensureVisible(find.text('Join as Partner'));
    await tester.pump();
    await tester.tap(find.text('Join as Partner'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 650));

    expect(find.byType(AgentSignupScreen), findsOneWidget);
    expect(find.text('Become a Partner'), findsOneWidget);
    expect(find.text('Register as Partner'), findsOneWidget);
    expect(find.text('Continue with Google'), findsOneWidget);

    await tester.ensureVisible(find.text('Plumber'));
    await tester.pump();
    await tester.tap(find.text('Plumber'));
    await tester.pump();

    final plumberField = tester.widget<TextFormField>(
      find.widgetWithText(TextFormField, 'Service Category'),
    );
    expect(plumberField.controller?.text, 'Plumber');

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'Partner123!',
    );
    await tester.pump();
    expect(find.text('Strong password'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('PartnerProfileStatus evaluates missing setup & skipped reminders', () {
    final freshGooglePartner = PartnerProfileStatus.fromMap({
      'name': 'Dhairya',
      'phone': '',
      'category': '',
      'address': '',
      'profileSkipped': false,
    });
    expect(freshGooglePartner.shouldPromptSetupAfterLogin, isTrue);
    expect(
      freshGooglePartner.remainingItems,
      ['Phone Number', 'Primary Service Skill', 'Service Address'],
    );

    final skippedPartner = PartnerProfileStatus.fromMap({
      'name': 'Dhairya',
      'phone': '',
      'category': '',
      'address': '',
      'profileSkipped': true,
    });
    expect(skippedPartner.shouldPromptSetupAfterLogin, isFalse);
    expect(skippedPartner.hasPendingDetails, isTrue);
    expect(
      skippedPartner.remainingItems,
      ['Phone Number', 'Primary Service Skill', 'Service Address'],
    );

    final completedPartner = PartnerProfileStatus.fromMap({
      'name': 'Dhairya',
      'phone': '9876543210',
      'category': 'Plumber',
      'address': '',
      'profileSkipped': false,
    });
    expect(completedPartner.shouldPromptSetupAfterLogin, isFalse);
    expect(completedPartner.hasPendingDetails, isFalse);
    expect(completedPartner.remainingItems, isEmpty);
  });

  testWidgets('AgentProfileSetupScreen allows Save or Skip with remaining items', (
    tester,
  ) async {
    GoogleFonts.config.allowRuntimeFetching = false;
    List<String>? skippedRemaining;
    String? savedPhone;
    String? savedCategory;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: AgentProfileSetupScreen(
          initialData: const {
            'name': 'Dhairya',
            'email': 'dhairya@example.com',
          },
          onSkipOverride: (remaining) async {
            skippedRemaining = remaining;
          },
          onSaveOverride: ({
            required name,
            required phone,
            required category,
            required address,
          }) async {
            savedPhone = phone;
            savedCategory = category;
          },
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Complete Partner Profile'), findsOneWidget);
    expect(
      find.text(
        'Remaining to fill: Phone Number, Primary Service Skill, Service Address',
      ),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Phone Number'),
      '9876543210',
    );
    await tester.pump();
    expect(
      find.text('Remaining to fill: Primary Service Skill, Service Address'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Skip for Now · Fill Later'));
    await tester.pump();
    await tester.tap(find.text('Skip for Now · Fill Later'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(skippedRemaining, ['Primary Service Skill', 'Service Address']);

    await tester.ensureVisible(find.text('Plumber'));
    await tester.pump();
    await tester.tap(find.text('Plumber'));
    await tester.pump();

    await tester.ensureVisible(find.text('Save & Continue to Hub'));
    await tester.pump();
    await tester.tap(find.text('Save & Continue to Hub'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(savedPhone, '9876543210');
    expect(savedCategory, 'Plumber');
    expect(tester.takeException(), isNull);
  });

  test('Partner JobBillBreakdown & PaymentGatewayService live config', () {
    expect(PaymentGatewayService.liveKeyId, 'rzp_live_UIktlQvqdyTrL7');

    final bill = JobBillBreakdown.fromJobMap({
      'basePrice': 500,
      'price': 850,
      'extraWorkItems': [
        {'id': '1', 'title': 'Sofa Repair', 'amount': 350, 'status': 'approved'},
        {'id': '2', 'title': 'Bed Hinge', 'amount': 250, 'status': 'pending_approval'},
      ],
    });
    expect(bill.basePrice, 500);
    expect(bill.approvedExtraTotal, 350);
    expect(bill.pendingExtraTotal, 250);
    expect(bill.grandTotal, 850);
    expect(bill.hasPendingApprovals, isTrue);
  });

  testWidgets(
    'AddExtraWorkSheet submits & completes exit transition without controller disposal exceptions',
    (WidgetTester tester) async {
      ExtraWorkItem? submittedItem;

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.darkTheme,
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    submittedItem = await showModalBottomSheet<ExtraWorkItem>(
                      context: ctx,
                      isScrollControlled: true,
                      backgroundColor: Colors.transparent,
                      builder: (_) => const AddExtraWorkSheet(),
                    );
                  },
                  child: const Text('Open Extra Work Sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Extra Work Sheet'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Parts & Materials'));
      await tester.pump();

      await tester.enterText(
        find.byType(TextFormField).at(0),
        'Sofa leg hinge repair',
      );
      await tester.enterText(
        find.byType(TextFormField).at(1),
        '450',
      );
      await tester.enterText(
        find.byType(TextFormField).at(2),
        '2 heavy hinges replaced',
      );
      await tester.pump();

      await tester.ensureVisible(find.text('Send to Customer for Approval'));
      await tester.tap(find.text('Send to Customer for Approval'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(submittedItem, isNotNull);
      expect(submittedItem!.title, 'Sofa leg hinge repair');
      expect(submittedItem!.category, 'Parts & Materials');
      expect(submittedItem!.amount, 450.0);
      expect(submittedItem!.notes, '2 heavy hinges replaced');
      expect(submittedItem!.status, 'pending_approval');
    },
  );
}

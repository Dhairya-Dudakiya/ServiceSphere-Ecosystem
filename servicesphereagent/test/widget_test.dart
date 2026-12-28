import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:servicesphereagent/core/theme/app_theme.dart';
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
}

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:servicespherehq/core/theme/app_theme.dart';
import 'package:servicespherehq/core/widgets/hq_ui.dart';
import 'package:servicespherehq/core/widgets/shimmer_box.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  testWidgets('HQ Admin light/dark Studio themes & dashboard skeleton render', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        home: const Scaffold(
          body: AdminDashboardSkeleton(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(AdminDashboardSkeleton), findsOneWidget);
    expect(find.byType(SkeletonBox), findsWidgets);

    const dark = AdminColors(isDark: true);
    const light = AdminColors(isDark: false);
    expect(dark.bg, const Color(0xFF0B0E14));
    expect(dark.surface, const Color(0xFF141923));
    expect(light.bg, const Color(0xFFF6F8FC));
    expect(light.surface, Colors.white);
  });

  testWidgets('HqMetricTile, HqStatusBadge, HqPageHeader & HqEmptyState work', (
    WidgetTester tester,
  ) async {
    bool tappedMetric = false;
    bool tappedBack = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: Scaffold(
          body: Column(
            children: [
              HqPageHeader(
                title: 'Treasury & Payouts',
                subtitle: 'Pending ₹1,200 • Paid ₹8,500',
                onBack: () => tappedBack = true,
              ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    HqMetricTile(
                      title: 'Pending Payouts',
                      value: 2500,
                      subtitle: '3 requests',
                      icon: Icons.payments_rounded,
                      accent: const Color(0xFFF87171),
                      isCurrency: true,
                      onTap: () => tappedMetric = true,
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      children: [
                        HqStatusBadge.forStatus(
                          const AdminColors(isDark: true),
                          'in_progress',
                        ),
                        HqStatusBadge.forStatus(
                          const AdminColors(isDark: true),
                          'completed',
                        ),
                        HqStatusBadge.forStatus(
                          const AdminColors(isDark: true),
                          'rejected',
                        ),
                      ],
                    ),
                    const HqEmptyState(
                      icon: Icons.verified_user_rounded,
                      title: 'Inbox Zero',
                      subtitle: 'All KYC queues clear.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Treasury & Payouts'), findsOneWidget);
    expect(find.text('Pending ₹1,200 • Paid ₹8,500'), findsOneWidget);
    expect(find.text('₹2,500'), findsOneWidget);
    expect(find.text('IN PROGRESS'), findsOneWidget);
    expect(find.text('COMPLETED'), findsOneWidget);
    expect(find.text('REJECTED'), findsOneWidget);
    expect(find.text('Inbox Zero'), findsOneWidget);

    await tester.tap(find.text('Pending Payouts'));
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    expect(tappedMetric, isTrue);
    expect(tappedBack, isTrue);
  });

  test('HQ helpers format currency and parse timestamps safely', () {
    expect(formatHqCurrency(12500), '₹12,500');
    expect(formatHqCurrency(500, withSpace: true), '₹ 500');

    final dt = DateTime(2026, 12, 28, 3, 15);
    expect(parseHqTimestamp(Timestamp.fromDate(dt)), dt);
    expect(parseHqTimestamp('2026-12-28T03:15:00'), isNotNull);
    expect(parseHqTimestamp(null), isNull);
  });

  testWidgets('6-tile KPI grid fits without overflow on 360px phone width', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.darkTheme,
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 800),
            textScaler: TextScaler.linear(1.2),
          ),
          child: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: 6,
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  mainAxisExtent: 152.0 * 1.2,
                ),
                itemBuilder: (_, index) => HqMetricTile(
                  title: 'Pending Payouts',
                  value: 15000,
                  subtitle: '$index requests waiting',
                  icon: Icons.payments_rounded,
                  accent: const Color(0xFFF87171),
                  isCurrency: true,
                  onTap: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.byType(HqMetricTile), findsNWidgets(6));
  });
}

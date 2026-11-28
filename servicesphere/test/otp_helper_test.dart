import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:servicesphere/core/utils/otp_helper.dart';
import 'package:servicesphere/features/home/models/service_category_model.dart';

void main() {
  group('OTP Helper', () {
    test('generateSixDigitOtp returns a 6-digit numeric string', () {
      for (int i = 0; i < 50; i++) {
        final otp = generateSixDigitOtp();
        expect(otp.length, 6);
        final parsed = int.tryParse(otp);
        expect(parsed, isNotNull);
        expect(parsed! >= 100000 && parsed <= 999999, isTrue);
      }
    });
  });

  group('ServiceCategory.fromMap', () {
    test('maps known iconCode and color from Firestore document', () {
      final category = ServiceCategory.fromMap({
        'name': 'Solar Repair',
        'iconCode': Icons.electrical_services.codePoint,
        'color': 0xFFFF9800,
      });

      expect(category.name, 'Solar Repair');
      expect(category.icon, Icons.electrical_services);
      expect(category.color.toARGB32(), 0xFFFF9800);
    });

    test('infers icon and color from category name when missing', () {
      final category = ServiceCategory.fromMap({'name': 'Plumbing'});
      expect(category.name, 'Plumbing');
      expect(category.icon, Icons.water_drop);
      expect(category.color, Colors.blue);
    });
  });
}

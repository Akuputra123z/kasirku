import 'package:flutter_test/flutter_test.dart';
import 'package:kasirku_pos/utils/ppob_target_validator.dart';

void main() {
  group('normalizePpobTargetInput', () {
    test('normalizes +628 and 628 phone numbers pasted from WhatsApp to 08', () {
      expect(
        normalizePpobTargetInput(
          '+62 812-3456-7890',
          digitsOnly: true,
          normalizeIndoPhone: true,
        ),
        '081234567890',
      );
      expect(
        normalizePpobTargetInput(
          '6285712345678',
          digitsOnly: true,
          normalizeIndoPhone: true,
        ),
        '085712345678',
      );
    });
  });

  group('validatePpobTarget', () {
    test('validates Indonesian phone prefix and 10-13 digit length for Pulsa', () {
      final invalidPrefix = validatePpobTarget(
        category: 'Pulsa',
        rawValue: '080012345678',
      );
      expect(invalidPrefix.valid, isFalse);
      expect(invalidPrefix.status, PpobTargetStatus.invalid);

      final tooShort = validatePpobTarget(
        category: 'Pulsa',
        rawValue: '081234',
      );
      expect(tooShort.valid, isFalse);
      expect(tooShort.status, PpobTargetStatus.incomplete);
      expect(tooShort.detectedOperator, 'Telkomsel');

      final validPhone = validatePpobTarget(
        category: 'Pulsa',
        rawValue: '081234567890',
      );
      expect(validPhone.valid, isTrue);
      expect(validPhone.detectedOperator, 'Telkomsel');
    });

    test('validates 11-12 digit Listrik PLN numbers', () {
      expect(
        validatePpobTarget(category: 'Listrik PLN', rawValue: '32121533').valid,
        isFalse,
      );
      expect(
        validatePpobTarget(category: 'Listrik PLN', rawValue: '32121533296').valid,
        isTrue,
      );
      expect(
        validatePpobTarget(category: 'Listrik PLN', rawValue: '3212153329612').valid,
        isFalse,
      );
    });

    test('validates E-Money phone or 16-digit card number', () {
      expect(
        validatePpobTarget(category: 'Uang Elektronik', rawValue: '081234567890').valid,
        isTrue,
      );
      expect(
        validatePpobTarget(category: 'Uang Elektronik', rawValue: '6032981234567890').valid,
        isTrue,
      );
      expect(
        validatePpobTarget(category: 'Uang Elektronik', rawValue: '1234567890').valid,
        isFalse,
      );
    });

    test('validates Credit Card with Luhn checksum', () {
      expect(
        validatePpobTarget(category: 'Kartu Kredit', rawValue: '4111111111111111').valid,
        isTrue,
      );
      expect(
        validatePpobTarget(category: 'Kartu Kredit', rawValue: '4111111111111112').valid,
        isFalse,
      );
    });
  });

  group('formatPpobTargetPreview & deduplicatePpobByName', () {
    test('groups numeric target every 4 digits', () {
      expect(
        formatPpobTargetPreview('081234567890', numericOnly: true),
        '0812-3456-7890',
      );
      expect(
        formatPpobTargetPreview('user_ml_123', numericOnly: false),
        'user_ml_123',
      );
    });

    test('deduplicates postpaid products by name keeping lowest cost', () {
      final items = [
        (name: 'Bpjs Kesehatan', cost: 2800.0, sku: 'post826198'),
        (name: 'Bpjs Kesehatan', cost: 2500.0, sku: 'post826199'),
      ];
      final deduped = deduplicatePpobByName(
        items,
        nameOf: (e) => e.name,
        costOf: (e) => e.cost,
      );
      expect(deduped.length, 1);
      expect(deduped.first.sku, 'post826199');
    });
  });
}

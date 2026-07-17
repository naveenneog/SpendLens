import 'package:flutter_test/flutter_test.dart';
import 'package:spend_lens/data/banks/bank_detector.dart';
import 'package:spend_lens/data/banks/indian_bank_registry.dart';
import 'package:spend_lens/domain/models/bank.dart';

void main() {
  group('IndianBankRegistry', () {
    test('contains every RBI scheduled retail-bank category', () {
      expect(IndianBankRegistry.banks, hasLength(78));
      expect(
        IndianBankRegistry.banks.where(
          (bank) => bank.category == BankCategory.publicSector,
        ),
        hasLength(12),
      );
      expect(
        IndianBankRegistry.banks.where(
          (bank) => bank.category == BankCategory.privateSector,
        ),
        hasLength(21),
      );
      expect(
        IndianBankRegistry.banks.where(
          (bank) => bank.category == BankCategory.smallFinance,
        ),
        hasLength(11),
      );
      expect(
        IndianBankRegistry.banks.where(
          (bank) => bank.category == BankCategory.payments,
        ),
        hasLength(6),
      );
      expect(
        IndianBankRegistry.banks.where(
          (bank) => bank.category == BankCategory.regionalRural,
        ),
        hasLength(28),
      );
    });

    test('uses unique stable identifiers', () {
      final ids = IndianBankRegistry.banks.map((bank) => bank.id).toSet();
      expect(ids, hasLength(IndianBankRegistry.banks.length));
    });

    test('detects every bank by its official RBI name', () {
      const detector = BankDetector();
      for (final bank in IndianBankRegistry.banks) {
        final result = detector.detect('${bank.name}\nAccount Statement');
        expect(
          result.bank?.id,
          bank.id,
          reason: 'Could not detect ${bank.name}',
        );
      }
    });

    test(
      'flags Paytm Payments Bank as historical after licence revocation',
      () {
        final bank = IndianBankRegistry.byId('paytm-payments-bank');
        expect(bank?.status, BankStatus.revoked);
        expect(bank?.statusNote, contains('24 April 2026'));
      },
    );

    test('detects the current and former Slice Small Finance Bank names', () {
      const detector = BankDetector();
      expect(
        detector.detect('Slice Small Finance Bank Limited statement').bank?.id,
        'north-east-small-finance-bank',
      );
      expect(
        detector.detect('North East Small Finance Bank statement').bank?.id,
        'north-east-small-finance-bank',
      );
    });
  });

  group('BankDetector', () {
    const detector = BankDetector();

    test('detects Axis from IFSC even when the name is absent', () {
      final result = detector.detect('Branch IFSC code UTIB0001234');
      expect(result.bank?.id, 'axis-bank');
      expect(result.confidence, greaterThan(0.9));
    });

    test('detects SBI by its common abbreviation', () {
      final result = detector.detect('SBI account statement');
      expect(result.bank?.id, 'state-bank-of-india');
    });
  });
}

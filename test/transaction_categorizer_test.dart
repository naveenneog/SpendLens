import 'package:flutter_test/flutter_test.dart';
import 'package:spend_lens/domain/models/transaction.dart';
import 'package:spend_lens/domain/services/transaction_categorizer.dart';

void main() {
  const categorizer = TransactionCategorizer();

  test('merchant rules override built-in rules', () {
    final match = categorizer.categorize(
      description: 'UPI/P2M/123/LOCAL SHOP/Payment',
      payee: 'Local Shop',
      direction: TransactionDirection.debit,
      merchantRules: const {'LOCAL SHOP': SpendCategory.groceries},
    );

    expect(match.category, SpendCategory.groceries);
    expect(match.confidence, 1);
  });

  test('recognizes fuel and transfer transactions', () {
    expect(
      categorizer
          .categorize(
            description: 'UPI ORBIT FUEL STATION',
            payee: 'Orbit Fuel Station',
            direction: TransactionDirection.debit,
          )
          .category,
      SpendCategory.fuel,
    );
    expect(
      categorizer
          .categorize(
            description: 'IMPS/P2A/123/SAMPLE RECIPIENT',
            payee: 'Sample Recipient',
            direction: TransactionDirection.debit,
          )
          .category,
      SpendCategory.transfers,
    );
  });

  test('does not match transport brands inside a person name', () {
    final match = categorizer.categorize(
      description: 'UPI/P2A/444444444444/QUBER EXAMPLE/Payment/CANARA BANK',
      payee: 'Quber Example',
      direction: TransactionDirection.debit,
    );

    expect(match.category, SpendCategory.transfers);
  });

  test('recognizes rent and property payments as housing', () {
    final match = categorizer.categorize(
      description: 'CLG/SUNRISE PROPERTIES/ICICI BANKING',
      payee: 'Sunrise Properties',
      direction: TransactionDirection.debit,
    );

    expect(match.category, SpendCategory.rentAndHousing);
  });

  test('recognizes NEFT and RTGS delimiter-based transfers', () {
    for (final description in const [
      'NEFT/BANKREF123/RECIPIENT/BANK',
      'RTGS/BANKREF456/RECIPIENT/BANK',
    ]) {
      final match = categorizer.categorize(
        description: description,
        payee: 'Recipient',
        direction: TransactionDirection.debit,
      );
      expect(match.category, SpendCategory.transfers);
    }
  });

  test('recognizes a standalone mart merchant as groceries', () {
    final match = categorizer.categorize(
      description: 'UPI/P2M/100/GREEN MART/Payment',
      payee: 'Green Mart',
      direction: TransactionDirection.debit,
    );

    expect(match.category, SpendCategory.groceries);
  });
}

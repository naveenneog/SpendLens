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
}

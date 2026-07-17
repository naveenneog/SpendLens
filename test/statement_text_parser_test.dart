import 'package:flutter_test/flutter_test.dart';
import 'package:spend_lens/data/parsing/statement_text_parser.dart';
import 'package:spend_lens/domain/models/statement.dart';
import 'package:spend_lens/domain/models/transaction.dart';

import 'fixtures/axis_statement_text.dart';
import 'fixtures/hdfc_statement_text.dart';

void main() {
  const parser = StatementTextParser();

  test('parses and reconciles an Axis multiline statement', () {
    final analysis = parser.parse(
      text: axisStatementText,
      fileName: 'axis.pdf',
      importedAt: DateTime.utc(2026, 7, 15),
    );

    expect(analysis.bank?.id, 'axis-bank');
    expect(analysis.transactions, hasLength(3));
    expect(analysis.totalDebitsPaise, 75000);
    expect(analysis.totalCreditsPaise, 2500000);
    expect(analysis.openingBalancePaise, 10000000);
    expect(analysis.closingBalancePaise, 12425000);
    expect(analysis.accountHint, '•••• 4321');
    expect(analysis.quality, ParseQuality.verified);
    expect(analysis.warnings, isEmpty);

    final medical = analysis.transactions.singleWhere(
      (item) => item.payee.contains('MEDICARE'),
    );
    expect(medical.category, SpendCategory.medical);
    expect(medical.direction, TransactionDirection.debit);
  });

  test('infers debit and credit columns from the balance sequence', () {
    final analysis = parser.parse(
      text: hdfcStatementText,
      fileName: 'hdfc.pdf',
    );

    expect(analysis.bank?.id, 'hdfc-bank');
    expect(analysis.totalDebitsPaise, 100000);
    expect(analysis.totalCreditsPaise, 500000);
    expect(analysis.quality, ParseQuality.verified);

    final salary = analysis.transactions.singleWhere(
      (item) => item.description.contains('SALARY'),
    );
    expect(salary.direction, TransactionDirection.credit);
    expect(salary.category, SpendCategory.income);
  });

  test('rejects image-only or empty extracted text', () {
    expect(
      () => parser.parse(text: ' ', fileName: 'scan.pdf'),
      throwsA(isA<StatementParseException>()),
    );
  });

  test('marks a declared transaction-total mismatch for review', () {
    final analysis = parser.parse(
      text: axisStatementText.replaceFirst(
        'TRANSACTION TOTAL 750.00 25000.00',
        'TRANSACTION TOTAL 700.00 25000.00',
      ),
      fileName: 'axis-mismatch.pdf',
    );

    expect(analysis.quality, ParseQuality.needsReview);
    expect(
      analysis.warnings.map((warning) => warning.code),
      contains(ParseWarningCode.declaredTotalsMismatch),
    );
  });

  test('does not verify a statement without declared boundary balances', () {
    final analysis = parser.parse(
      text: axisStatementText
          .replaceFirst('OPENING BALANCE 100000.00', '')
          .replaceFirst('CLOSING BALANCE 124250.00', ''),
      fileName: 'axis-no-boundaries.pdf',
    );

    expect(analysis.quality, ParseQuality.needsReview);
    expect(
      analysis.warnings.map((warning) => warning.code),
      containsAll([
        ParseWarningCode.openingBalanceMissing,
        ParseWarningCode.closingBalanceMissing,
      ]),
    );
  });

  test('preserves DR and leading-minus overdraft balances', () {
    const cases = [
      (
        statement: '''
AXIS BANK LTD
Tran Date Particulars Debit Credit Balance
OPENING BALANCE 1000.00 DR
CASH DEPOSIT
01-07-2026 DEPOSIT 500.00 500.00 DR
ATM CASH WITHDRAWAL
02-07-2026 WITHDRAWAL 200.00 700.00 DR
TRANSACTION TOTAL 200.00 500.00
CLOSING BALANCE 700.00 DR
''',
        opening: -100000,
        closing: -70000,
        directions: [TransactionDirection.credit, TransactionDirection.debit],
      ),
      (
        statement: '''
AXIS BANK LTD
Tran Date Particulars Debit Credit Balance
OPENING BALANCE -100.00
ATM CASH WITHDRAWAL
01-07-2026 WITHDRAWAL 25.00 -125.00
CASH DEPOSIT
02-07-2026 DEPOSIT 20.00 -105.00
TRANSACTION TOTAL 25.00 20.00
CLOSING BALANCE -105.00
''',
        opening: -10000,
        closing: -10500,
        directions: [TransactionDirection.debit, TransactionDirection.credit],
      ),
    ];

    for (final testCase in cases) {
      final analysis = parser.parse(
        text: testCase.statement,
        fileName: 'synthetic-overdraft.pdf',
      );

      expect(analysis.quality, ParseQuality.verified);
      expect(
        analysis.transactions.reversed.map((item) => item.direction).toList(),
        testCase.directions,
      );
      expect(analysis.openingBalancePaise, testCase.opening);
      expect(analysis.closingBalancePaise, testCase.closing);
    }
  });

  test('validates credit-first declared total columns', () {
    const statement = '''
HDFC BANK
Date Narration Deposit Withdrawal Balance
OPENING BALANCE 1000.00
01-07-2026 SALARY CREDIT 500.00 0.00 1500.00
02-07-2026 ATM WITHDRAWAL 0.00 200.00 1300.00
TRANSACTION TOTAL 500.00 200.00
CLOSING BALANCE 1300.00
''';

    final analysis = parser.parse(
      text: statement,
      fileName: 'synthetic-credit-first.pdf',
    );

    expect(analysis.quality, ParseQuality.verified);
    expect(analysis.totalDebitsPaise, 20000);
    expect(analysis.totalCreditsPaise, 50000);
  });
}

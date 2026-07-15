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
}

import 'dart:math';

import 'package:collection/collection.dart';
import 'package:intl/intl.dart';

import '../../domain/models/statement.dart';
import '../../domain/models/transaction.dart';
import '../../domain/services/transaction_categorizer.dart';
import '../banks/bank_detector.dart';

class StatementParseException implements Exception {
  const StatementParseException(this.message);

  final String message;

  @override
  String toString() => message;
}

class StatementTextParser {
  const StatementTextParser({
    this.bankDetector = const BankDetector(),
    this.categorizer = const TransactionCategorizer(),
  });

  final BankDetector bankDetector;
  final TransactionCategorizer categorizer;

  static final _dateAtStart = RegExp(
    r'^\s*(\d{2}[-/]\d{2}[-/]\d{2,4}|\d{2}[-\s](?:JAN|FEB|MAR|APR|MAY|JUN|JUL|AUG|SEP|OCT|NOV|DEC)[-\s]\d{2,4}|\d{4}-\d{2}-\d{2})\b(.*)$',
    caseSensitive: false,
  );
  static final _money = RegExp(
    r'(?<!\d)(?:[-−]\s*)?(?:₹\s*)?\(?(?:\d{1,3}(?:,\d{2,3})+|\d+)\.\d{2}\)?(?:\s*(?:CR|DR))?(?!\d)',
    caseSensitive: false,
  );
  static final _openingBalance = RegExp(
    r'^\s*OPENING\s+BALANCE[^\d₹(−\-\r\n]*((?:[-−]\s*)?(?:₹\s*)?\(?[\d,]+\.\d{2}\)?(?:\s*(?:CR|DR))?)',
    caseSensitive: false,
    multiLine: true,
  );
  static final _closingBalance = RegExp(
    r'^\s*CLOSING\s+BALANCE[^\d₹(−\-\r\n]*((?:[-−]\s*)?(?:₹\s*)?\(?[\d,]+\.\d{2}\)?(?:\s*(?:CR|DR))?)',
    caseSensitive: false,
    multiLine: true,
  );
  static final _accountHint = RegExp(
    r'(?:ACCOUNT|A/C)(?:\s+NO\.?)?[^A-Z0-9X*]*([X*]*\d{4}|\d{6,18})\b',
    caseSensitive: false,
  );
  static final _transactionTotalLine = RegExp(
    r'^\s*TRANSACTION\s+TOTAL[^\r\n]*$',
    caseSensitive: false,
    multiLine: true,
  );
  static final _period = RegExp(
    r'FROM\s*:?\s*(\d{2}[-/]\d{2}[-/]\d{4}).{0,40}?TO\s*:?\s*(\d{2}[-/]\d{2}[-/]\d{4})',
    caseSensitive: false,
  );

  StatementAnalysis parse({
    required String text,
    required String fileName,
    Map<String, SpendCategory> merchantRules = const {},
    DateTime? importedAt,
  }) {
    final normalizedText = text
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .replaceAll('\u00a0', ' ');
    if (normalizedText.trim().length < 40) {
      throw const StatementParseException(
        'No readable statement text was found. The PDF may contain only images.',
      );
    }

    final bankDetection = bankDetector.detect(normalizedText);
    final opening = _firstMoney(
      _openingBalance,
      normalizedText,
      signedBalance: true,
    );
    final declaredClosing = _firstMoney(
      _closingBalance,
      normalizedText,
      signedBalance: true,
    );
    final periodMatch = _period.firstMatch(normalizedText);
    final warnings = <ParseWarning>[];
    final candidates = _extractCandidates(normalizedText);

    if (candidates.isEmpty) {
      throw const StatementParseException(
        'No transaction rows with a date, amount, and balance were found.',
      );
    }
    if (!bankDetection.isDetected) {
      warnings.add(
        const ParseWarning(
          code: ParseWarningCode.bankNotDetected,
          message:
              'The bank name was not detected. A generic statement layout was used.',
        ),
      );
    }
    if (opening == null) {
      warnings.add(
        const ParseWarning(
          code: ParseWarningCode.openingBalanceMissing,
          message:
              'Opening balance was not found, so the first transaction needs review.',
        ),
      );
    }
    if (declaredClosing == null) {
      warnings.add(
        const ParseWarning(
          code: ParseWarningCode.closingBalanceMissing,
          message: 'Closing balance was not found in the statement summary.',
        ),
      );
    }

    final chronological = _chronological(candidates);
    var previousBalance = opening;
    var matchedBalanceSteps = 0;
    final transactions = <BankTransaction>[];

    for (var index = 0; index < chronological.length; index++) {
      final row = chronological[index];
      final inferred = _inferTransaction(row, previousBalance);
      final id = '${row.date.millisecondsSinceEpoch}-$index';
      final payee = categorizer.extractPayee(row.description);
      final category = categorizer.categorize(
        description: row.description,
        payee: payee,
        direction: inferred.direction,
        merchantRules: merchantRules,
      );

      if (inferred.balanceMatched) {
        matchedBalanceSteps++;
      } else {
        warnings.add(
          ParseWarning(
            code: ParseWarningCode.balanceMismatch,
            message:
                'Could not match ${_formatPaise(inferred.amountPaise)} to the balance sequence.',
            transactionId: id,
          ),
        );
      }

      transactions.add(
        BankTransaction(
          id: id,
          date: row.date,
          description: row.description,
          payee: payee,
          amountPaise: inferred.amountPaise,
          direction: inferred.direction,
          balancePaise: row.balancePaise,
          category: category.category,
          categoryConfidence: category.confidence,
        ),
      );
      previousBalance = row.balancePaise;
    }

    final debits = transactions
        .where((item) => item.direction == TransactionDirection.debit)
        .fold(0, (sum, item) => sum + item.amountPaise);
    final credits = transactions
        .where((item) => item.direction == TransactionDirection.credit)
        .fold(0, (sum, item) => sum + item.amountPaise);
    final lastBalance = transactions.isEmpty
        ? null
        : transactions.last.balancePaise;
    final closing = declaredClosing ?? lastBalance;
    final hasCompleteEquation = opening != null && declaredClosing != null;
    final equationMatches =
        hasCompleteEquation && opening + credits - debits == declaredClosing;
    final declaredTotalsStatus = _declaredTotalsStatus(
      normalizedText,
      debits: debits,
      credits: credits,
    );

    final reconciliationIssues = <String>[
      if (hasCompleteEquation && !equationMatches)
        'The opening balance, credits, debits, and closing balance do not reconcile.',
      if (declaredTotalsStatus == _DeclaredTotalsStatus.mismatched)
        'The extracted debit and credit totals do not match the statement summary.',
      if (declaredTotalsStatus == _DeclaredTotalsStatus.malformed)
        'The statement total line could not be read completely.',
      if (declaredTotalsStatus == _DeclaredTotalsStatus.unordered)
        'The debit and credit order of the statement total columns could not be determined.',
    ];
    if (reconciliationIssues.isNotEmpty) {
      warnings.add(
        ParseWarning(
          code: ParseWarningCode.declaredTotalsMismatch,
          message: reconciliationIssues.join(' '),
        ),
      );
    }
    if (transactions.length < 2) {
      warnings.add(
        const ParseWarning(
          code: ParseWarningCode.lowTransactionCount,
          message:
              'Only one transaction was found. Confirm that all statement pages were imported.',
        ),
      );
    }

    final matchRatio = matchedBalanceSteps / max(1, transactions.length);
    final confidence = min(
      1.0,
      (bankDetection.confidence * 0.2) +
          (matchRatio * 0.6) +
          (equationMatches &&
                  declaredTotalsStatus != _DeclaredTotalsStatus.mismatched &&
                  declaredTotalsStatus != _DeclaredTotalsStatus.malformed &&
                  declaredTotalsStatus != _DeclaredTotalsStatus.unordered
              ? 0.2
              : 0),
    );
    final reconciliationVerified =
        hasCompleteEquation &&
        equationMatches &&
        declaredTotalsStatus != _DeclaredTotalsStatus.mismatched &&
        declaredTotalsStatus != _DeclaredTotalsStatus.malformed &&
        declaredTotalsStatus != _DeclaredTotalsStatus.unordered;
    final requiresReview =
        !reconciliationVerified ||
        warnings.any(
          (item) =>
              item.code == ParseWarningCode.balanceMismatch ||
              item.code == ParseWarningCode.bankNotDetected,
        );
    final quality = transactions.length < 2 || confidence < 0.45
        ? ParseQuality.incomplete
        : requiresReview
        ? ParseQuality.needsReview
        : ParseQuality.verified;
    final accountMatch = _accountHint.firstMatch(normalizedText);
    final accountDigits = accountMatch
        ?.group(1)
        ?.replaceAll(RegExp(r'[^0-9]'), '');
    final periodStart = periodMatch == null
        ? transactions.map((item) => item.date).minOrNull
        : _parseDate(periodMatch.group(1)!);
    final periodEnd = periodMatch == null
        ? transactions.map((item) => item.date).maxOrNull
        : _parseDate(periodMatch.group(2)!);
    final analysisId =
        '${DateTime.now().microsecondsSinceEpoch}-${fileName.hashCode.abs()}';

    return StatementAnalysis(
      id: analysisId,
      fileName: fileName,
      bank: bankDetection.bank,
      importedAt: importedAt ?? DateTime.now(),
      transactions: List.unmodifiable(transactions.reversed),
      openingBalancePaise: opening,
      closingBalancePaise: closing,
      totalDebitsPaise: debits,
      totalCreditsPaise: credits,
      quality: quality,
      parseConfidence: confidence,
      warnings: List.unmodifiable(warnings),
      accountHint: accountDigits == null || accountDigits.length < 4
          ? null
          : '•••• ${accountDigits.substring(accountDigits.length - 4)}',
      periodStart: periodStart,
      periodEnd: periodEnd,
    );
  }

  List<_CandidateRow> _extractCandidates(String text) {
    final result = <_CandidateRow>[];
    final pending = <String>[];
    _PartialRow? partial;
    var insideTransactions = false;

    for (final rawLine in text.split('\n')) {
      final line = rawLine.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (line.isEmpty) continue;
      final upper = line.toUpperCase();

      if (_isTransactionHeader(upper)) {
        insideTransactions = true;
        pending.clear();
        continue;
      }
      if (_isFooter(upper)) {
        partial = null;
        pending.clear();
        insideTransactions = false;
        continue;
      }
      if (upper.startsWith('OPENING BALANCE')) {
        insideTransactions = true;
        pending.clear();
        continue;
      }

      final dateMatch = _dateAtStart.firstMatch(line);
      if (dateMatch != null) {
        if (partial != null) {
          final completed = _candidateFrom(
            partial.date,
            partial.content.toString(),
          );
          if (completed != null) result.add(completed);
          partial = null;
        }

        final date = _parseDate(dateMatch.group(1)!);
        if (date == null) continue;
        final rest = dateMatch.group(2)!.trim();
        final combined = [
          if (insideTransactions && pending.isNotEmpty) ...pending,
          rest,
        ].where((part) => part.isNotEmpty).join(' ');
        pending.clear();

        final candidate = _candidateFrom(date, combined);
        if (candidate != null) {
          result.add(candidate);
          insideTransactions = true;
        } else {
          partial = _PartialRow(date, StringBuffer(combined));
          insideTransactions = true;
        }
        continue;
      }

      if (partial != null) {
        partial.content.write(' $line');
        final candidate = _candidateFrom(
          partial.date,
          partial.content.toString(),
        );
        if (candidate != null) {
          result.add(candidate);
          partial = null;
        }
        continue;
      }

      if (insideTransactions && !_isNoise(upper)) {
        pending.add(line);
        if (pending.length > 4) pending.removeAt(0);
      }
    }

    if (partial != null) {
      final candidate = _candidateFrom(
        partial.date,
        partial.content.toString(),
      );
      if (candidate != null) result.add(candidate);
    }
    return result;
  }

  _CandidateRow? _candidateFrom(DateTime date, String content) {
    final matches = _money.allMatches(content).toList(growable: false);
    if (matches.length < 2) return null;

    final amountValues = matches
        .take(matches.length - 1)
        .map((match) => _parsePaise(match.group(0)!))
        .whereType<int>()
        .toList(growable: false);
    final balancePaise = _parsePaise(
      matches.last.group(0)!,
      signedBalance: true,
    );
    if (amountValues.isEmpty || balancePaise == null) return null;

    final description = content
        .substring(0, matches.first.start)
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (description.isEmpty || _isNoise(description.toUpperCase())) {
      return null;
    }

    return _CandidateRow(
      date: date,
      description: description,
      amountCandidatesPaise: amountValues,
      balancePaise: balancePaise,
      rawContent: content,
    );
  }

  List<_CandidateRow> _chronological(List<_CandidateRow> rows) {
    final firstDistinct = rows.firstWhereOrNull(
      (item) => item.date != rows.first.date,
    );
    if (firstDistinct != null && firstDistinct.date.isBefore(rows.first.date)) {
      return rows.reversed.toList(growable: false);
    }
    return rows;
  }

  _InferredTransaction _inferTransaction(
    _CandidateRow row,
    int? previousBalance,
  ) {
    if (previousBalance != null) {
      final delta = row.balancePaise - previousBalance;
      if (delta != 0) {
        final amount = delta.abs();
        final matched = row.amountCandidatesPaise.any(
          (candidate) => (candidate - amount).abs() <= 1,
        );
        return _InferredTransaction(
          amountPaise: amount,
          direction: delta > 0
              ? TransactionDirection.credit
              : TransactionDirection.debit,
          balanceMatched: matched,
        );
      }
    }

    final amount =
        row.amountCandidatesPaise
            .where((candidate) => candidate > 0)
            .firstOrNull ??
        0;
    return _InferredTransaction(
      amountPaise: amount,
      direction: _explicitDirection(row.rawContent),
      balanceMatched: previousBalance == null,
    );
  }

  TransactionDirection _explicitDirection(String value) {
    final upper = value.toUpperCase();
    if (RegExp(r'\bCR\b').hasMatch(upper) ||
        upper.contains('SALARY') ||
        upper.contains('INTEREST PAID') ||
        upper.contains('REFUND') ||
        upper.contains('REVERSAL') ||
        upper.contains('PUR REV') ||
        upper.contains('CASH DEPOSIT')) {
      return TransactionDirection.credit;
    }
    return TransactionDirection.debit;
  }

  int? _firstMoney(RegExp pattern, String text, {bool signedBalance = false}) {
    final match = pattern.firstMatch(text);
    return match == null
        ? null
        : _parsePaise(match.group(1)!, signedBalance: signedBalance);
  }

  _DeclaredTotalsStatus _declaredTotalsStatus(
    String text, {
    required int debits,
    required int credits,
  }) {
    final line = _transactionTotalLine.firstMatch(text)?.group(0);
    if (line == null) return _DeclaredTotalsStatus.unavailable;
    final values = _money
        .allMatches(line)
        .map((match) => _parsePaise(match.group(0)!))
        .whereType<int>()
        .toList(growable: false);
    if (values.length < 2) return _DeclaredTotalsStatus.malformed;
    final first = values[values.length - 2];
    final second = values.last;
    final order = _detectTotalColumnOrder(text);
    if (order == null) return _DeclaredTotalsStatus.unordered;
    final expected = order == _TotalColumnOrder.debitCredit
        ? (debits, credits)
        : (credits, debits);
    return first == expected.$1 && second == expected.$2
        ? _DeclaredTotalsStatus.matched
        : _DeclaredTotalsStatus.mismatched;
  }

  _TotalColumnOrder? _detectTotalColumnOrder(String text) {
    for (final line in text.split('\n')) {
      final upper = line.toUpperCase();
      if (!upper.contains('BALANCE')) continue;
      final debitIndexes = [
        upper.indexOf('DEBIT'),
        upper.indexOf('WITHDRAWAL'),
        upper.indexOf('WITHDRAWALS'),
      ].where((index) => index >= 0);
      final creditIndexes = [
        upper.indexOf('CREDIT'),
        upper.indexOf('DEPOSIT'),
        upper.indexOf('DEPOSITS'),
      ].where((index) => index >= 0);
      if (debitIndexes.isEmpty || creditIndexes.isEmpty) continue;
      return debitIndexes.reduce(min) < creditIndexes.reduce(min)
          ? _TotalColumnOrder.debitCredit
          : _TotalColumnOrder.creditDebit;
    }
    return null;
  }

  static int? _parsePaise(String value, {bool signedBalance = false}) {
    final suffix = RegExp(
      r'\b(DR|CR)$',
      caseSensitive: false,
    ).firstMatch(value.trim())?.group(1)?.toUpperCase();
    final leadingNegative = RegExp(r'^\s*[-−]').hasMatch(value);
    final negative =
        (value.contains('(') && value.contains(')')) ||
        leadingNegative ||
        (signedBalance && suffix == 'DR');
    final numeric = value
        .replaceAll(RegExp(r'[₹,\s()−-]'), '')
        .replaceAll(RegExp(r'(?:CR|DR)$', caseSensitive: false), '');
    final amount = double.tryParse(numeric);
    if (amount == null) return null;
    final paise = (amount * 100).round();
    return signedBalance && negative ? -paise : paise;
  }

  static DateTime? _parseDate(String value) {
    const formats = [
      'dd-MM-yyyy',
      'dd/MM/yyyy',
      'dd-MM-yy',
      'dd/MM/yy',
      'dd-MMM-yyyy',
      'dd MMM yyyy',
      'dd-MMM-yy',
      'dd MMM yy',
      'yyyy-MM-dd',
    ];
    for (final format in formats) {
      try {
        return DateFormat(format, 'en_US').parseStrict(value.toUpperCase());
      } on FormatException {
        // Try the next known bank-statement format.
      }
    }
    return null;
  }

  bool _isTransactionHeader(String upper) =>
      (upper.contains('TRAN DATE') ||
          upper.contains('TXN DATE') ||
          upper.contains('TRANSACTION DATE') ||
          upper.startsWith('DATE ')) &&
      (upper.contains('BALANCE') ||
          upper.contains('DEBIT') ||
          upper.contains('WITHDRAWAL'));

  bool _isFooter(String upper) =>
      upper.startsWith('TRANSACTION TOTAL') ||
      upper.startsWith('CLOSING BALANCE') ||
      upper.contains('END OF STATEMENT') ||
      upper.startsWith('LEGENDS :') ||
      upper.startsWith('UNLESS THE CONSTITUENT');

  bool _isNoise(String upper) =>
      upper.startsWith('PAGE ') ||
      upper.contains('CUSTOMER ID') ||
      upper.contains('REGISTERED MOBILE') ||
      upper.contains('REGISTERED EMAIL') ||
      upper.contains('IFSC CODE') ||
      upper.contains('MICR CODE') ||
      upper.contains('NOMINEE REGISTERED') ||
      upper.contains('BRANCH ADDRESS') ||
      upper.contains('CURRENCY:');

  String _formatPaise(int paise) =>
      NumberFormat.currency(locale: 'en_IN', symbol: '₹').format(paise / 100);
}

class _PartialRow {
  _PartialRow(this.date, this.content);

  final DateTime date;
  final StringBuffer content;
}

class _CandidateRow {
  const _CandidateRow({
    required this.date,
    required this.description,
    required this.amountCandidatesPaise,
    required this.balancePaise,
    required this.rawContent,
  });

  final DateTime date;
  final String description;
  final List<int> amountCandidatesPaise;
  final int balancePaise;
  final String rawContent;
}

class _InferredTransaction {
  const _InferredTransaction({
    required this.amountPaise,
    required this.direction,
    required this.balanceMatched,
  });

  final int amountPaise;
  final TransactionDirection direction;
  final bool balanceMatched;
}

enum _DeclaredTotalsStatus {
  unavailable,
  matched,
  mismatched,
  malformed,
  unordered,
}

enum _TotalColumnOrder { debitCredit, creditDebit }

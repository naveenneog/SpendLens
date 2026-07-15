import 'bank.dart';
import 'transaction.dart';

enum ParseQuality { verified, needsReview, incomplete }

extension ParseQualityLabel on ParseQuality {
  String get label => switch (this) {
    ParseQuality.verified => 'Verified',
    ParseQuality.needsReview => 'Needs review',
    ParseQuality.incomplete => 'Incomplete',
  };
}

enum ParseWarningCode {
  bankNotDetected,
  openingBalanceMissing,
  closingBalanceMissing,
  balanceMismatch,
  declaredTotalsMismatch,
  skippedRows,
  lowTransactionCount,
  encryptedPdf,
  imageOnlyPdf,
}

class ParseWarning {
  const ParseWarning({
    required this.code,
    required this.message,
    this.transactionId,
  });

  final ParseWarningCode code;
  final String message;
  final String? transactionId;

  Map<String, Object?> toJson() => {
    'code': code.name,
    'message': message,
    'transactionId': transactionId,
  };

  factory ParseWarning.fromJson(Map<String, Object?> json) => ParseWarning(
    code: ParseWarningCode.values.byName(json['code']! as String),
    message: json['message']! as String,
    transactionId: json['transactionId'] as String?,
  );
}

class StatementAnalysis {
  const StatementAnalysis({
    required this.id,
    required this.fileName,
    required this.bank,
    required this.importedAt,
    required this.transactions,
    required this.openingBalancePaise,
    required this.closingBalancePaise,
    required this.totalDebitsPaise,
    required this.totalCreditsPaise,
    required this.quality,
    required this.parseConfidence,
    required this.warnings,
    this.accountHint,
    this.periodStart,
    this.periodEnd,
  });

  final String id;
  final String fileName;
  final IndianBank? bank;
  final DateTime importedAt;
  final List<BankTransaction> transactions;
  final int? openingBalancePaise;
  final int? closingBalancePaise;
  final int totalDebitsPaise;
  final int totalCreditsPaise;
  final ParseQuality quality;
  final double parseConfidence;
  final List<ParseWarning> warnings;
  final String? accountHint;
  final DateTime? periodStart;
  final DateTime? periodEnd;

  int get netChangePaise => totalCreditsPaise - totalDebitsPaise;
  double get totalDebits => totalDebitsPaise / 100;
  double get totalCredits => totalCreditsPaise / 100;
  double? get openingBalance =>
      openingBalancePaise == null ? null : openingBalancePaise! / 100;
  double? get closingBalance =>
      closingBalancePaise == null ? null : closingBalancePaise! / 100;

  StatementAnalysis copyWith({
    List<BankTransaction>? transactions,
    ParseQuality? quality,
    List<ParseWarning>? warnings,
  }) {
    final nextTransactions = transactions ?? this.transactions;
    return StatementAnalysis(
      id: id,
      fileName: fileName,
      bank: bank,
      importedAt: importedAt,
      transactions: nextTransactions,
      openingBalancePaise: openingBalancePaise,
      closingBalancePaise: closingBalancePaise,
      totalDebitsPaise: nextTransactions
          .where((item) => item.direction == TransactionDirection.debit)
          .fold(0, (sum, item) => sum + item.amountPaise),
      totalCreditsPaise: nextTransactions
          .where((item) => item.direction == TransactionDirection.credit)
          .fold(0, (sum, item) => sum + item.amountPaise),
      quality: quality ?? this.quality,
      parseConfidence: parseConfidence,
      warnings: warnings ?? this.warnings,
      accountHint: accountHint,
      periodStart: periodStart,
      periodEnd: periodEnd,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'fileName': fileName,
    'bankId': bank?.id,
    'importedAt': importedAt.toIso8601String(),
    'transactions': transactions.map((item) => item.toJson()).toList(),
    'openingBalancePaise': openingBalancePaise,
    'closingBalancePaise': closingBalancePaise,
    'totalDebitsPaise': totalDebitsPaise,
    'totalCreditsPaise': totalCreditsPaise,
    'quality': quality.name,
    'parseConfidence': parseConfidence,
    'warnings': warnings.map((item) => item.toJson()).toList(),
    'accountHint': accountHint,
    'periodStart': periodStart?.toIso8601String(),
    'periodEnd': periodEnd?.toIso8601String(),
  };

  factory StatementAnalysis.fromJson(
    Map<String, Object?> json, {
    required IndianBank? Function(String id) bankById,
  }) {
    return StatementAnalysis(
      id: json['id']! as String,
      fileName: json['fileName']! as String,
      bank: json['bankId'] == null ? null : bankById(json['bankId']! as String),
      importedAt: DateTime.parse(json['importedAt']! as String),
      transactions: (json['transactions']! as List<Object?>)
          .cast<Map<String, Object?>>()
          .map(BankTransaction.fromJson)
          .toList(growable: false),
      openingBalancePaise: json['openingBalancePaise'] as int?,
      closingBalancePaise: json['closingBalancePaise'] as int?,
      totalDebitsPaise: json['totalDebitsPaise']! as int,
      totalCreditsPaise: json['totalCreditsPaise']! as int,
      quality: ParseQuality.values.byName(json['quality']! as String),
      parseConfidence: (json['parseConfidence']! as num).toDouble(),
      warnings: (json['warnings']! as List<Object?>)
          .cast<Map<String, Object?>>()
          .map(ParseWarning.fromJson)
          .toList(growable: false),
      accountHint: json['accountHint'] as String?,
      periodStart: json['periodStart'] == null
          ? null
          : DateTime.parse(json['periodStart']! as String),
      periodEnd: json['periodEnd'] == null
          ? null
          : DateTime.parse(json['periodEnd']! as String),
    );
  }
}

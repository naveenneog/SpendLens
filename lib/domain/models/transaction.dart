enum TransactionDirection { debit, credit }

extension TransactionDirectionLabel on TransactionDirection {
  String get label => this == TransactionDirection.debit ? 'Debit' : 'Credit';
}

enum SpendCategory {
  transfers,
  loansAndEmi,
  rentAndHousing,
  cashWithdrawal,
  homeAndHardware,
  foodAndDining,
  groceries,
  creditCardPayment,
  utilities,
  medical,
  fuel,
  transport,
  shopping,
  entertainment,
  education,
  insurance,
  governmentAndFees,
  income,
  interest,
  refund,
  other,
}

extension SpendCategoryLabel on SpendCategory {
  String get label => switch (this) {
    SpendCategory.transfers => 'Transfers',
    SpendCategory.loansAndEmi => 'Loans & EMI',
    SpendCategory.rentAndHousing => 'Rent & housing',
    SpendCategory.cashWithdrawal => 'Cash withdrawal',
    SpendCategory.homeAndHardware => 'Home & hardware',
    SpendCategory.foodAndDining => 'Food & dining',
    SpendCategory.groceries => 'Groceries',
    SpendCategory.creditCardPayment => 'Credit card payment',
    SpendCategory.utilities => 'Utilities & recharge',
    SpendCategory.medical => 'Medical',
    SpendCategory.fuel => 'Fuel',
    SpendCategory.transport => 'Transport & tolls',
    SpendCategory.shopping => 'Shopping',
    SpendCategory.entertainment => 'Entertainment',
    SpendCategory.education => 'Education',
    SpendCategory.insurance => 'Insurance',
    SpendCategory.governmentAndFees => 'Government & fees',
    SpendCategory.income => 'Income',
    SpendCategory.interest => 'Interest',
    SpendCategory.refund => 'Refund',
    SpendCategory.other => 'Other',
  };

  bool get isIncome =>
      this == SpendCategory.income ||
      this == SpendCategory.interest ||
      this == SpendCategory.refund;
}

class BankTransaction {
  const BankTransaction({
    required this.id,
    required this.date,
    required this.description,
    required this.payee,
    required this.amountPaise,
    required this.direction,
    required this.balancePaise,
    required this.category,
    required this.categoryConfidence,
    this.userEdited = false,
  });

  final String id;
  final DateTime date;
  final String description;
  final String payee;
  final int amountPaise;
  final TransactionDirection direction;
  final int balancePaise;
  final SpendCategory category;
  final double categoryConfidence;
  final bool userEdited;

  double get amount => amountPaise / 100;
  double get balance => balancePaise / 100;

  BankTransaction copyWith({
    SpendCategory? category,
    double? categoryConfidence,
    bool? userEdited,
  }) {
    return BankTransaction(
      id: id,
      date: date,
      description: description,
      payee: payee,
      amountPaise: amountPaise,
      direction: direction,
      balancePaise: balancePaise,
      category: category ?? this.category,
      categoryConfidence: categoryConfidence ?? this.categoryConfidence,
      userEdited: userEdited ?? this.userEdited,
    );
  }

  Map<String, Object?> toJson() => {
    'id': id,
    'date': date.toIso8601String(),
    'description': description,
    'payee': payee,
    'amountPaise': amountPaise,
    'direction': direction.name,
    'balancePaise': balancePaise,
    'category': category.name,
    'categoryConfidence': categoryConfidence,
    'userEdited': userEdited,
  };

  factory BankTransaction.fromJson(Map<String, Object?> json) {
    return BankTransaction(
      id: json['id']! as String,
      date: DateTime.parse(json['date']! as String),
      description: json['description']! as String,
      payee: json['payee']! as String,
      amountPaise: json['amountPaise']! as int,
      direction: TransactionDirection.values.byName(
        json['direction']! as String,
      ),
      balancePaise: json['balancePaise']! as int,
      category: SpendCategory.values.byName(json['category']! as String),
      categoryConfidence: (json['categoryConfidence']! as num).toDouble(),
      userEdited: json['userEdited'] as bool? ?? false,
    );
  }
}

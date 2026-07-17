import '../models/transaction.dart';

class CategoryMatch {
  const CategoryMatch(this.category, this.confidence);

  final SpendCategory category;
  final double confidence;
}

class TransactionCategorizer {
  const TransactionCategorizer();

  CategoryMatch categorize({
    required String description,
    required String payee,
    required TransactionDirection direction,
    Map<String, SpendCategory> merchantRules = const {},
  }) {
    final normalizedPayee = normalizeMerchant(payee);
    final learned = merchantRules[normalizedPayee];
    if (learned != null) return CategoryMatch(learned, 1);

    final text = '$description $payee'.toUpperCase();

    if (direction == TransactionDirection.credit) {
      if (_containsAny(text, const [
        'SALARY',
        'PAYROLL',
        'WAGES',
        'MICROSOFT CORPN',
      ])) {
        return const CategoryMatch(SpendCategory.income, 0.98);
      }
      if (_containsAny(text, const [
        'INT.PD',
        'INTEREST PAID',
        'INTEREST CREDIT',
      ])) {
        return const CategoryMatch(SpendCategory.interest, 0.98);
      }
      if (_containsAny(text, const [
        'REFUND',
        'REVERSAL',
        'REV TXN',
        'PUR REV',
        'CASHBACK',
      ])) {
        return const CategoryMatch(SpendCategory.refund, 0.95);
      }
      return const CategoryMatch(SpendCategory.income, 0.58);
    }

    const rules = <SpendCategory, List<String>>{
      SpendCategory.fuel: [
        'FUEL',
        'PETROL',
        'DIESEL',
        'INDIAN OIL',
        'BHARAT PETROLEUM',
        'HINDUSTAN PETROLEUM',
        'SHELL',
      ],
      SpendCategory.cashWithdrawal: [
        'ATM-CASH',
        'ATM CASH',
        'CASH WDL',
        'CWDR',
        'ATM WITHDRAWAL',
      ],
      SpendCategory.medical: [
        'MEDICAL',
        'MEDICALS',
        'PHARMACY',
        'HOSPITAL',
        'CLINIC',
        'APOLLO',
        'LABORATOR',
        'DIAGNOSTIC',
      ],
      SpendCategory.groceries: [
        'INSTAMART',
        'BIGBASKET',
        'BLINKIT',
        'ZEPTO',
        'GROCERY',
        'MART',
        'SUPERMARKET',
        'HYPERMARKET',
        'KISANSHOP',
      ],
      SpendCategory.foodAndDining: [
        'RESTAURANT',
        'HOTEL',
        'DHABA',
        'TIFFIN',
        'CAFE',
        'COFFEE',
        'SWIGGY',
        'ZOMATO',
        'FOOD',
        'BAKERY',
      ],
      SpendCategory.homeAndHardware: [
        'HARDWARE',
        'FURNITURE',
        'ELECTRICALS',
        'PLUMBING',
        'PAINTS',
        'HOME CENTRE',
        'IKEA',
      ],
      SpendCategory.utilities: [
        'AIRTEL',
        'JIO',
        'TATA PLAY',
        'BROADBAND',
        'RECHARGE',
        'BESCOM',
        'ELECTRICITY',
        'WATER BILL',
        'GAS BILL',
        'DTH',
      ],
      SpendCategory.creditCardPayment: [
        'CREDIT CARD',
        'CC PAYMENT',
        'AMERICAN EXPRESS',
        'HDFC CARD',
        'ICICI CARD',
        'SBI CARD',
      ],
      SpendCategory.loansAndEmi: [
        'ACH-DR',
        'NACH',
        ' EMI ',
        'LOAN',
        'MORTGAGE',
        'ECS DEBIT',
      ],
      SpendCategory.rentAndHousing: [
        'RENT',
        'PROPERTIES',
        'APARTMENT',
        'HOUSING',
      ],
      SpendCategory.insurance: [
        'INSURANCE',
        'LIC ',
        'GENERAL INS',
        'HEALTH INS',
      ],
      SpendCategory.transport: [
        'FASTAG',
        'TOLL',
        'UBER',
        'OLA',
        'RAPIDO',
        'METRO',
        'RAILWAY',
        'IRCTC',
        'AIRLINES',
        'AIRPORT',
      ],
      SpendCategory.shopping: [
        'AMAZON',
        'FLIPKART',
        'MYNTRA',
        'AJIO',
        'MEESHO',
        'SHOPPING',
        'RETAIL',
        'EKART',
      ],
      SpendCategory.entertainment: [
        'NETFLIX',
        'PRIME VIDEO',
        'HOTSTAR',
        'SPOTIFY',
        'BOOKMYSHOW',
        'CINEMA',
        'STEAM',
      ],
      SpendCategory.education: [
        'SCHOOL',
        'COLLEGE',
        'UNIVERSITY',
        'TUITION',
        'COURSE',
        'EDUCATION',
      ],
      SpendCategory.governmentAndFees: [
        'GOVT',
        'GOVERNMENT',
        'TAX',
        'GST',
        'ARCHAEOLOGICAL SURVEY',
        'PASSPORT',
        'REGISTRATION FEE',
      ],
    };

    for (final entry in rules.entries) {
      if (_containsAny(text, entry.value)) {
        return CategoryMatch(entry.key, 0.9);
      }
    }

    if (_containsAny(text, const [
      'UPI/P2A',
      'IMPS/P2A',
      'NEFT',
      'RTGS',
      'FUND TRANSFER',
    ])) {
      return const CategoryMatch(SpendCategory.transfers, 0.78);
    }

    return const CategoryMatch(SpendCategory.other, 0.42);
  }

  String extractPayee(String description) {
    final upi = RegExp(
      r'/P2[AM]/\d+/([^/]+?)(?:/|$)',
      caseSensitive: false,
    ).firstMatch(description);
    if (upi != null) return _cleanPayee(upi.group(1)!);

    final transfer = RegExp(
      r'(?:NEFT|IMPS|RTGS)/[^/]+/([^/]+?)(?:/|$)',
      caseSensitive: false,
    ).firstMatch(description);
    if (transfer != null) return _cleanPayee(transfer.group(1)!);

    final pos = RegExp(
      r'(?:POS|ECOM)/([^/]+?)(?:/|$)',
      caseSensitive: false,
    ).firstMatch(description);
    if (pos != null) return _cleanPayee(pos.group(1)!);

    return _cleanPayee(
      description
          .replaceAll(RegExp(r'\b\d{10,}\b'), '')
          .replaceAll(RegExp(r'\s+'), ' ')
          .trim(),
    );
  }

  static String normalizeMerchant(String value) => value
      .toUpperCase()
      .replaceAll(RegExp(r'[^A-Z0-9]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  bool _containsAny(String text, List<String> keywords) {
    return keywords.any((keyword) {
      final tokens = keyword
          .trim()
          .split(RegExp(r'\s+'))
          .map(RegExp.escape)
          .join(r'\s+');
      return RegExp(
        '(?<![A-Z0-9])$tokens(?![A-Z0-9])',
        caseSensitive: false,
      ).hasMatch(text);
    });
  }

  String _cleanPayee(String value) {
    final cleaned = value
        .replaceAll(
          RegExp(r'\b(?:PAYMENT|PAYMEN|PAY TO)\b.*$', caseSensitive: false),
          '',
        )
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.length <= 56) return cleaned;
    return '${cleaned.substring(0, 53).trimRight()}...';
  }
}

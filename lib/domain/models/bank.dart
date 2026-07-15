enum BankCategory {
  publicSector,
  privateSector,
  smallFinance,
  payments,
  regionalRural,
}

enum BankStatus { active, revoked }

extension BankCategoryLabel on BankCategory {
  String get label => switch (this) {
    BankCategory.publicSector => 'Public sector',
    BankCategory.privateSector => 'Private sector',
    BankCategory.smallFinance => 'Small finance',
    BankCategory.payments => 'Payments',
    BankCategory.regionalRural => 'Regional rural',
  };
}

class IndianBank {
  const IndianBank({
    required this.id,
    required this.name,
    required this.category,
    this.aliases = const [],
    this.ifscPrefixes = const [],
    this.status = BankStatus.active,
    this.statusNote,
  });

  final String id;
  final String name;
  final BankCategory category;
  final List<String> aliases;
  final List<String> ifscPrefixes;
  final BankStatus status;
  final String? statusNote;

  List<String> get detectionTerms => {
    name,
    name
        .replaceAll(RegExp(r'\b(?:LIMITED|LTD)\.?\b', caseSensitive: false), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim(),
    ...aliases,
  }.where((term) => term.trim().isNotEmpty).toList(growable: false);
}

class BankDetection {
  const BankDetection({
    required this.bank,
    required this.confidence,
    required this.evidence,
  });

  final IndianBank? bank;
  final double confidence;
  final List<String> evidence;

  bool get isDetected => bank != null;
}

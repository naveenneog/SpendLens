import '../../domain/models/statement.dart';
import '../../domain/models/transaction.dart';
import 'statement_repository.dart';

class InMemoryStatementRepository implements StatementRepository {
  final _statements = <String, StatementAnalysis>{};
  final _merchantRules = <String, SpendCategory>{};
  final _settings = <String, String>{};

  @override
  Future<List<StatementAnalysis>> loadStatements() async {
    final values = _statements.values.toList()
      ..sort((a, b) => b.importedAt.compareTo(a.importedAt));
    return List.unmodifiable(values);
  }

  @override
  Future<void> saveStatement(StatementAnalysis statement) async {
    _statements[statement.id] = statement;
  }

  @override
  Future<void> saveCategoryChanges({
    required List<StatementAnalysis> statements,
    String? normalizedMerchant,
    SpendCategory? merchantCategory,
  }) async {
    for (final statement in statements) {
      _statements[statement.id] = statement;
    }
    if (normalizedMerchant != null && merchantCategory != null) {
      _merchantRules[normalizedMerchant] = merchantCategory;
    }
  }

  @override
  Future<void> deleteStatement(String statementId) async {
    _statements.remove(statementId);
  }

  @override
  Future<void> clearStatements() async {
    _statements.clear();
  }

  @override
  Future<void> clearAllFinancialData() async {
    _statements.clear();
    _merchantRules.clear();
  }

  @override
  Future<Map<String, SpendCategory>> loadMerchantRules() async =>
      Map.unmodifiable(_merchantRules);

  @override
  Future<void> saveMerchantRule(
    String normalizedMerchant,
    SpendCategory category,
  ) async {
    _merchantRules[normalizedMerchant] = category;
  }

  @override
  Future<void> deleteMerchantRule(String normalizedMerchant) async {
    _merchantRules.remove(normalizedMerchant);
  }

  @override
  Future<String?> readSetting(String key) async => _settings[key];

  @override
  Future<void> writeSetting(String key, String value) async {
    _settings[key] = value;
  }

  @override
  Future<void> close() async {}
}

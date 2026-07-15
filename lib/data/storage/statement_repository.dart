import '../../domain/models/statement.dart';
import '../../domain/models/transaction.dart';

abstract interface class StatementRepository {
  Future<List<StatementAnalysis>> loadStatements();

  Future<void> saveStatement(StatementAnalysis statement);

  Future<void> saveCategoryChanges({
    required List<StatementAnalysis> statements,
    String? normalizedMerchant,
    SpendCategory? merchantCategory,
  });

  Future<void> deleteStatement(String statementId);

  Future<void> clearStatements();

  Future<void> clearAllFinancialData();

  Future<Map<String, SpendCategory>> loadMerchantRules();

  Future<void> saveMerchantRule(
    String normalizedMerchant,
    SpendCategory category,
  );

  Future<void> deleteMerchantRule(String normalizedMerchant);

  Future<String?> readSetting(String key);

  Future<void> writeSetting(String key, String value);

  Future<void> close();
}

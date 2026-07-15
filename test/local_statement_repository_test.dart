import 'package:flutter_test/flutter_test.dart';
import 'package:spend_lens/data/parsing/statement_text_parser.dart';
import 'package:spend_lens/data/storage/app_settings_store.dart';
import 'package:spend_lens/data/storage/local_statement_repository.dart';
import 'package:spend_lens/domain/models/app_settings.dart';
import 'package:spend_lens/domain/models/transaction.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'fixtures/axis_statement_text.dart';

void main() {
  sqfliteFfiInit();

  late LocalStatementRepository repository;

  setUp(() {
    repository = LocalStatementRepository(
      factory: databaseFactoryFfi,
      databasePath: inMemoryDatabasePath,
    );
  });

  tearDown(() => repository.close());

  test('persists complete statement analyses and edits', () async {
    const parser = StatementTextParser();
    final original = parser.parse(
      text: axisStatementText,
      fileName: 'axis.pdf',
      importedAt: DateTime.utc(2026, 7, 15),
    );

    await repository.saveStatement(original);
    final loaded = await repository.loadStatements();
    expect(loaded, hasLength(1));
    expect(loaded.single.bank?.id, 'axis-bank');
    expect(loaded.single.totalDebitsPaise, original.totalDebitsPaise);
    expect(loaded.single.transactions, hasLength(3));

    final target = loaded.single.transactions.first;
    final changed = loaded.single.copyWith(
      transactions: [
        for (final transaction in loaded.single.transactions)
          if (transaction.id == target.id)
            transaction.copyWith(
              category: SpendCategory.shopping,
              categoryConfidence: 1,
              userEdited: true,
            )
          else
            transaction,
      ],
    );
    await repository.saveStatement(changed);

    final reloaded = (await repository.loadStatements()).single;
    expect(
      reloaded.transactions
          .singleWhere((item) => item.id == target.id)
          .category,
      SpendCategory.shopping,
    );
  });

  test(
    'serializes concurrent first access through one database open',
    () async {
      final results = await Future.wait([
        repository.loadStatements(),
        repository.loadMerchantRules(),
        repository.readSetting('theme_preference'),
      ]).timeout(const Duration(seconds: 3));

      expect(results[0], isEmpty);
      expect(results[1], isEmpty);
      expect(results[2], isNull);
    },
  );

  test('persists merchant rules and settings', () async {
    await repository.saveMerchantRule('LOCAL SHOP', SpendCategory.groceries);
    expect(
      await repository.loadMerchantRules(),
      containsPair('LOCAL SHOP', SpendCategory.groceries),
    );

    final settingsStore = AppSettingsStore(repository);
    const settings = AppSettings(
      hasCompletedOnboarding: true,
      themePreference: ThemePreference.dark,
      largeSpendThresholdPaise: 750000,
    );
    await settingsStore.save(settings);

    final loaded = await settingsStore.load();
    expect(loaded.hasCompletedOnboarding, isTrue);
    expect(loaded.themePreference, ThemePreference.dark);
    expect(loaded.largeSpendThresholdPaise, 750000);
  });

  test('commits category edits and merchant rules together', () async {
    const parser = StatementTextParser();
    final statement = parser.parse(
      text: axisStatementText,
      fileName: 'axis.pdf',
    );
    final target = statement.transactions.first;
    final changed = statement.copyWith(
      transactions: [
        target.copyWith(
          category: SpendCategory.shopping,
          categoryConfidence: 1,
          userEdited: true,
        ),
        ...statement.transactions.skip(1),
      ],
    );

    await repository.saveCategoryChanges(
      statements: [changed],
      normalizedMerchant: 'TEST MERCHANT',
      merchantCategory: SpendCategory.shopping,
    );

    expect(
      (await repository.loadStatements()).single.transactions.first.category,
      SpendCategory.shopping,
    );
    expect(
      await repository.loadMerchantRules(),
      containsPair('TEST MERCHANT', SpendCategory.shopping),
    );
  });

  test(
    'deletes one or all statements without touching merchant rules',
    () async {
      const parser = StatementTextParser();
      final statement = parser.parse(
        text: axisStatementText,
        fileName: 'axis.pdf',
      );
      await repository.saveStatement(statement);
      await repository.saveMerchantRule('CAFE', SpendCategory.foodAndDining);

      await repository.deleteStatement(statement.id);
      expect(await repository.loadStatements(), isEmpty);
      expect(await repository.loadMerchantRules(), isNotEmpty);

      await repository.saveStatement(statement);
      await repository.clearStatements();
      expect(await repository.loadStatements(), isEmpty);
    },
  );

  test('clears statements and merchant rules in one operation', () async {
    const parser = StatementTextParser();
    final statement = parser.parse(
      text: axisStatementText,
      fileName: 'axis.pdf',
    );
    await repository.saveStatement(statement);
    await repository.saveMerchantRule('CAFE', SpendCategory.foodAndDining);

    await repository.clearAllFinancialData();

    expect(await repository.loadStatements(), isEmpty);
    expect(await repository.loadMerchantRules(), isEmpty);
  });
}

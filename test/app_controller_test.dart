import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spend_lens/application/app_controller.dart';
import 'package:spend_lens/data/importing/statement_file_picker.dart';
import 'package:spend_lens/data/parsing/pdf_text_extractor.dart';
import 'package:spend_lens/data/parsing/statement_text_parser.dart';
import 'package:spend_lens/data/storage/app_settings_store.dart';
import 'package:spend_lens/data/storage/in_memory_statement_repository.dart';
import 'package:spend_lens/domain/models/statement.dart';
import 'package:spend_lens/domain/models/transaction.dart';

import 'fixtures/axis_statement_text.dart';

void main() {
  test('imports, saves, edits, deletes, and restores a statement', () async {
    final repository = InMemoryStatementRepository();
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FakeFilePicker(),
      pdfTextExtractor: const _TextExtractor(axisStatementText),
      statementParser: const StatementTextParser(),
    );
    await controller.initialize();
    await controller.completeOnboarding();

    await controller.analyzeFile(
      PickedStatementFile(
        name: 'axis.pdf',
        bytes: Uint8List.fromList([1, 2, 3]),
      ),
    );
    expect(controller.importStatus, ImportStatus.review);
    expect(controller.pendingAnalysis?.quality.label, 'Verified');

    await controller.savePendingAnalysis();
    expect(controller.statements, hasLength(1));
    final statement = controller.statements.single;
    final target = statement.transactions.first;

    await controller.updateTransactionCategory(
      statementId: statement.id,
      transactionId: target.id,
      category: SpendCategory.shopping,
      rememberMerchant: true,
    );
    expect(
      controller.statements.single.transactions
          .singleWhere((item) => item.id == target.id)
          .category,
      SpendCategory.shopping,
    );
    expect(controller.merchantRules, isNotEmpty);

    final removed = await controller.deleteStatement(statement.id);
    expect(controller.statements, isEmpty);
    await controller.restoreStatement(removed!);
    expect(controller.statements, hasLength(1));
    controller.dispose();
  });

  test('requests a PDF password and retries without storing it', () async {
    final repository = InMemoryStatementRepository();
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FakeFilePicker(),
      pdfTextExtractor: const _PasswordExtractor(),
      statementParser: const StatementTextParser(),
    );
    await controller.initialize();
    final file = PickedStatementFile(
      name: 'protected.pdf',
      bytes: Uint8List.fromList([1]),
    );

    await controller.analyzeFile(file);
    expect(controller.importStatus, ImportStatus.passwordRequired);
    expect(controller.pendingFileName, 'protected.pdf');

    await controller.retryWithPassword('correct-horse');
    expect(controller.importStatus, ImportStatus.review);
    expect(controller.pendingFileName, isNull);
    controller.dispose();
  });

  test('releases PDF bytes after a non-password import failure', () async {
    final repository = InMemoryStatementRepository();
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FakeFilePicker(),
      pdfTextExtractor: const _ImageOnlyExtractor(),
      statementParser: const StatementTextParser(),
    );
    await controller.initialize();

    await controller.analyzeFile(
      PickedStatementFile(name: 'scan.pdf', bytes: Uint8List(1024)),
    );

    expect(controller.importStatus, ImportStatus.failed);
    expect(controller.pendingFileName, isNull);
    controller.dispose();
  });

  test('rolls back optimistic deletion when storage fails', () async {
    final repository = _FailingRepository();
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FakeFilePicker(),
      pdfTextExtractor: const _TextExtractor(axisStatementText),
      statementParser: const StatementTextParser(),
    );
    await controller.initialize();
    await controller.analyzeFile(
      PickedStatementFile(name: 'axis.pdf', bytes: Uint8List.fromList([1])),
    );
    await controller.savePendingAnalysis();
    final statementId = controller.statements.single.id;
    repository.failDelete = true;

    await expectLater(
      controller.deleteStatement(statementId),
      throwsStateError,
    );
    expect(controller.statements.single.id, statementId);
    controller.dispose();
  });

  test('keeps category state unchanged when the atomic save fails', () async {
    final repository = _FailingRepository();
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FakeFilePicker(),
      pdfTextExtractor: const _TextExtractor(axisStatementText),
      statementParser: const StatementTextParser(),
    );
    await controller.initialize();
    await controller.analyzeFile(
      PickedStatementFile(name: 'axis.pdf', bytes: Uint8List.fromList([1])),
    );
    await controller.savePendingAnalysis();
    final statement = controller.statements.single;
    final target = statement.transactions.first;
    repository.failCategorySave = true;

    await expectLater(
      controller.updateTransactionCategory(
        statementId: statement.id,
        transactionId: target.id,
        category: SpendCategory.shopping,
        rememberMerchant: true,
      ),
      throwsStateError,
    );
    expect(
      controller.statements.single.transactions
          .singleWhere((item) => item.id == target.id)
          .category,
      target.category,
    );
    expect(controller.merchantRules, isEmpty);
    controller.dispose();
  });

  test('sanitizes storage failures before reporting them', () async {
    final repository = _FailingRepository()..failLoad = true;
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FakeFilePicker(),
      pdfTextExtractor: const _TextExtractor(axisStatementText),
      statementParser: const StatementTextParser(),
    );
    FlutterErrorDetails? reported;
    final previousHandler = FlutterError.onError;
    FlutterError.onError = (details) => reported = details;
    addTearDown(() => FlutterError.onError = previousHandler);

    await controller.initialize();

    expect(controller.bootstrapStatus, BootstrapStatus.failed);
    expect(reported, isNotNull);
    expect(reported!.exceptionAsString(), isNot(contains('SECRET PAYEE')));
    controller.dispose();
  });

  test('failed concurrent deletion restores only its own statement', () async {
    final repository = _CoordinatedDeleteRepository();
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FakeFilePicker(),
      pdfTextExtractor: const _TextExtractor(axisStatementText),
      statementParser: const StatementTextParser(),
    );
    await controller.initialize();
    for (final fileName in ['first.pdf', 'second.pdf']) {
      await controller.analyzeFile(
        PickedStatementFile(name: fileName, bytes: Uint8List.fromList([1])),
      );
      await controller.savePendingAnalysis();
    }
    final firstId = controller.statements
        .singleWhere((item) => item.fileName == 'first.pdf')
        .id;
    final secondId = controller.statements
        .singleWhere((item) => item.fileName == 'second.pdf')
        .id;
    repository.failingId = firstId;

    final failingDelete = controller.deleteStatement(firstId);
    await repository.failingDeleteStarted.future;
    final successfulDelete = controller.deleteStatement(secondId);
    repository.releaseFailingDelete.complete();
    await expectLater(failingDelete, throwsStateError);
    await successfulDelete;

    expect(controller.statements.map((item) => item.id), [firstId]);
    controller.dispose();
  });

  test('clear all invalidates stale delete undo data', () async {
    final repository = InMemoryStatementRepository();
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FakeFilePicker(),
      pdfTextExtractor: const _TextExtractor(axisStatementText),
      statementParser: const StatementTextParser(),
    );
    await controller.initialize();
    await controller.analyzeFile(
      PickedStatementFile(name: 'axis.pdf', bytes: Uint8List.fromList([1])),
    );
    await controller.savePendingAnalysis();
    final statement = controller.statements.single;
    final removed = await controller.deleteStatement(statement.id);

    await controller.clearAllData();
    final restored = await controller.restoreStatement(removed!);

    expect(restored, isFalse);
    expect(controller.statements, isEmpty);
    expect(await repository.loadStatements(), isEmpty);
    controller.dispose();
  });

  test('blocks statement mutations while clear-all is in progress', () async {
    final repository = _CoordinatedClearRepository();
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FakeFilePicker(),
      pdfTextExtractor: const _TextExtractor(axisStatementText),
      statementParser: const StatementTextParser(),
    );
    await controller.initialize();
    await controller.analyzeFile(
      PickedStatementFile(name: 'axis.pdf', bytes: Uint8List.fromList([1])),
    );
    await controller.savePendingAnalysis();
    final statementId = controller.statements.single.id;

    final clearFuture = controller.clearAllData();
    await repository.clearStarted.future;
    final removed = await controller.deleteStatement(statementId);
    repository.releaseClear.complete();
    await clearFuture;

    expect(removed, isNull);
    expect(controller.statements, isEmpty);
    expect(await repository.loadStatements(), isEmpty);
    controller.dispose();
  });

  test('clear-all wins over an in-flight statement save', () async {
    final repository = _CoordinatedMutationRepository();
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FakeFilePicker(),
      pdfTextExtractor: const _TextExtractor(axisStatementText),
      statementParser: const StatementTextParser(),
    );
    await controller.initialize();
    await controller.analyzeFile(
      PickedStatementFile(name: 'axis.pdf', bytes: Uint8List.fromList([1])),
    );
    repository.delayStatementSave = true;

    final saveFuture = controller.savePendingAnalysis();
    await repository.statementSaveStarted.future;
    final clearFuture = controller.clearAllData();
    repository.releaseStatementSave.complete();
    expect(await saveFuture, isFalse);
    await clearFuture;

    expect(controller.statements, isEmpty);
    expect(await repository.loadStatements(), isEmpty);
    controller.dispose();
  });

  test('clear-all wins over an in-flight category save', () async {
    final repository = _CoordinatedMutationRepository();
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FakeFilePicker(),
      pdfTextExtractor: const _TextExtractor(axisStatementText),
      statementParser: const StatementTextParser(),
    );
    await controller.initialize();
    await controller.analyzeFile(
      PickedStatementFile(name: 'axis.pdf', bytes: Uint8List.fromList([1])),
    );
    await controller.savePendingAnalysis();
    final statement = controller.statements.single;
    final target = statement.transactions.first;
    repository.delayCategorySave = true;

    final categoryFuture = controller.updateTransactionCategory(
      statementId: statement.id,
      transactionId: target.id,
      category: SpendCategory.shopping,
      rememberMerchant: true,
    );
    await repository.categorySaveStarted.future;
    final clearFuture = controller.clearAllData();
    repository.releaseCategorySave.complete();
    await categoryFuture;
    await clearFuture;

    expect(controller.statements, isEmpty);
    expect(controller.merchantRules, isEmpty);
    expect(await repository.loadStatements(), isEmpty);
    expect(await repository.loadMerchantRules(), isEmpty);
    controller.dispose();
  });
}

class _FakeFilePicker implements StatementFilePicker {
  @override
  Future<PickedStatementFile?> pickPdf() async => null;
}

class _TextExtractor implements PdfTextExtractor {
  const _TextExtractor(this.text);

  final String text;

  @override
  Future<String> extract(Uint8List bytes, {String? password}) async => text;
}

class _PasswordExtractor implements PdfTextExtractor {
  const _PasswordExtractor();

  @override
  Future<String> extract(Uint8List bytes, {String? password}) async {
    if (password != 'correct-horse') {
      throw const PdfExtractionException(
        PdfExtractionFailure.passwordRequired,
        'This statement is password protected.',
      );
    }
    return axisStatementText;
  }
}

class _ImageOnlyExtractor implements PdfTextExtractor {
  const _ImageOnlyExtractor();

  @override
  Future<String> extract(Uint8List bytes, {String? password}) {
    throw const PdfExtractionException(
      PdfExtractionFailure.imageOnly,
      'No selectable text was found.',
    );
  }
}

class _FailingRepository extends InMemoryStatementRepository {
  bool failLoad = false;
  bool failDelete = false;
  bool failCategorySave = false;

  @override
  Future<List<StatementAnalysis>> loadStatements() {
    if (failLoad) {
      throw const FormatException('Invalid JSON', 'SECRET PAYEE');
    }
    return super.loadStatements();
  }

  @override
  Future<void> deleteStatement(String statementId) {
    if (failDelete) throw StateError('delete failed');
    return super.deleteStatement(statementId);
  }

  @override
  Future<void> saveCategoryChanges({
    required List<StatementAnalysis> statements,
    String? normalizedMerchant,
    SpendCategory? merchantCategory,
  }) {
    if (failCategorySave) throw StateError('category save failed');
    return super.saveCategoryChanges(
      statements: statements,
      normalizedMerchant: normalizedMerchant,
      merchantCategory: merchantCategory,
    );
  }
}

class _CoordinatedDeleteRepository extends InMemoryStatementRepository {
  String? failingId;
  final failingDeleteStarted = Completer<void>();
  final releaseFailingDelete = Completer<void>();

  @override
  Future<void> deleteStatement(String statementId) async {
    if (statementId == failingId) {
      failingDeleteStarted.complete();
      await releaseFailingDelete.future;
      throw StateError('delete failed');
    }
    await super.deleteStatement(statementId);
  }
}

class _CoordinatedClearRepository extends InMemoryStatementRepository {
  final clearStarted = Completer<void>();
  final releaseClear = Completer<void>();

  @override
  Future<void> clearAllFinancialData() async {
    clearStarted.complete();
    await releaseClear.future;
    await super.clearAllFinancialData();
  }
}

class _CoordinatedMutationRepository extends InMemoryStatementRepository {
  bool delayStatementSave = false;
  bool delayCategorySave = false;
  final statementSaveStarted = Completer<void>();
  final releaseStatementSave = Completer<void>();
  final categorySaveStarted = Completer<void>();
  final releaseCategorySave = Completer<void>();

  @override
  Future<void> saveStatement(StatementAnalysis statement) async {
    if (delayStatementSave) {
      statementSaveStarted.complete();
      await releaseStatementSave.future;
    }
    await super.saveStatement(statement);
  }

  @override
  Future<void> saveCategoryChanges({
    required List<StatementAnalysis> statements,
    String? normalizedMerchant,
    SpendCategory? merchantCategory,
  }) async {
    if (delayCategorySave) {
      categorySaveStarted.complete();
      await releaseCategorySave.future;
    }
    await super.saveCategoryChanges(
      statements: statements,
      normalizedMerchant: normalizedMerchant,
      merchantCategory: merchantCategory,
    );
  }
}

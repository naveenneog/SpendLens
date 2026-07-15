import 'package:flutter/foundation.dart';
import 'package:synchronized/synchronized.dart';

import '../core/error_reporting.dart';
import '../data/importing/statement_file_picker.dart';
import '../data/parsing/pdf_text_extractor.dart';
import '../data/parsing/statement_text_parser.dart';
import '../data/storage/app_settings_store.dart';
import '../data/storage/statement_repository.dart';
import '../domain/models/app_settings.dart';
import '../domain/models/statement.dart';
import '../domain/models/transaction.dart';
import '../domain/services/transaction_categorizer.dart';

enum BootstrapStatus { loading, ready, failed }

enum ImportStatus {
  idle,
  choosingFile,
  extractingText,
  parsing,
  passwordRequired,
  review,
  failed,
}

class AppController extends ChangeNotifier {
  AppController({
    required this.repository,
    required this.settingsStore,
    required this.filePicker,
    required this.pdfTextExtractor,
    required this.statementParser,
  });

  final StatementRepository repository;
  final AppSettingsStore settingsStore;
  final StatementFilePicker filePicker;
  final PdfTextExtractor pdfTextExtractor;
  final StatementTextParser statementParser;

  BootstrapStatus bootstrapStatus = BootstrapStatus.loading;
  ImportStatus importStatus = ImportStatus.idle;
  AppSettings settings = const AppSettings();
  List<StatementAnalysis> statements = const [];
  Map<String, SpendCategory> merchantRules = const {};
  StatementAnalysis? pendingAnalysis;
  String? selectedStatementId;
  String? errorMessage;
  PickedStatementFile? _pendingFile;
  int _dataGeneration = 0;
  final Map<String, int> _restorableDeletes = {};
  bool _isClearingData = false;
  final Lock _financialMutationLock = Lock();

  String? get pendingFileName => _pendingFile?.name;

  StatementAnalysis? get selectedStatement {
    final id = selectedStatementId;
    if (id == null) return statements.firstOrNull;
    return statements.where((statement) => statement.id == id).firstOrNull;
  }

  Future<void> initialize() async {
    bootstrapStatus = BootstrapStatus.loading;
    notifyListeners();
    try {
      final loaded = await Future.wait([
        repository.loadStatements(),
        repository.loadMerchantRules(),
        settingsStore.load(),
      ]);
      statements = loaded[0] as List<StatementAnalysis>;
      merchantRules = loaded[1] as Map<String, SpendCategory>;
      settings = loaded[2] as AppSettings;
      selectedStatementId = statements.firstOrNull?.id;
      bootstrapStatus = BootstrapStatus.ready;
      errorMessage = null;
    } on Object catch (error, stackTrace) {
      reportSanitizedError(
        error: error,
        stackTrace: stackTrace,
        library: 'SpendLens storage',
        operation: 'Loading local app data',
      );
      bootstrapStatus = BootstrapStatus.failed;
      errorMessage = 'SpendLens could not open its local data.';
    }
    notifyListeners();
  }

  Future<bool> completeOnboarding() async {
    final previous = settings;
    settings = settings.copyWith(hasCompletedOnboarding: true);
    try {
      await settingsStore.save(settings);
      errorMessage = null;
      notifyListeners();
      return true;
    } on Object catch (error, stackTrace) {
      settings = previous;
      reportSanitizedError(
        error: error,
        stackTrace: stackTrace,
        library: 'SpendLens settings',
        operation: 'Saving onboarding preference',
      );
      errorMessage = 'The privacy preference could not be saved.';
      notifyListeners();
      return false;
    }
  }

  Future<void> importStatement() async {
    _pendingFile = null;
    pendingAnalysis = null;
    importStatus = ImportStatus.choosingFile;
    errorMessage = null;
    notifyListeners();
    try {
      final picked = await filePicker.pickPdf();
      if (picked == null) {
        importStatus = ImportStatus.idle;
        notifyListeners();
        return;
      }
      await analyzeFile(picked);
    } on Object catch (error, stackTrace) {
      _reportUnexpectedImportError(error, stackTrace);
    }
  }

  @visibleForTesting
  Future<void> analyzeFile(PickedStatementFile file, {String? password}) async {
    _pendingFile = file;
    importStatus = ImportStatus.extractingText;
    errorMessage = null;
    notifyListeners();

    try {
      final text = await pdfTextExtractor.extract(
        file.bytes,
        password: password,
      );
      importStatus = ImportStatus.parsing;
      notifyListeners();
      pendingAnalysis = statementParser.parse(
        text: text,
        fileName: file.name,
        merchantRules: merchantRules,
      );
      _pendingFile = null;
      importStatus = ImportStatus.review;
    } on PdfExtractionException catch (error) {
      if (error.failure == PdfExtractionFailure.passwordRequired) {
        importStatus = ImportStatus.passwordRequired;
      } else {
        _pendingFile = null;
        importStatus = ImportStatus.failed;
      }
      errorMessage = error.message;
    } on StatementParseException catch (error) {
      _pendingFile = null;
      importStatus = ImportStatus.failed;
      errorMessage = error.message;
    } on Object catch (error, stackTrace) {
      _reportUnexpectedImportError(error, stackTrace);
      return;
    }
    notifyListeners();
  }

  Future<void> retryWithPassword(String password) async {
    final file = _pendingFile;
    if (file == null) {
      importStatus = ImportStatus.failed;
      errorMessage = 'The selected file is no longer available.';
      notifyListeners();
      return;
    }
    await analyzeFile(file, password: password);
  }

  Future<bool> savePendingAnalysis() async {
    return _financialMutationLock.synchronized(() async {
      if (_isClearingData) return false;
      final analysis = pendingAnalysis;
      if (analysis == null) return false;
      try {
        await repository.saveStatement(analysis);
        if (_isClearingData) return false;
        statements = [
          analysis,
          ...statements.where((item) => item.id != analysis.id),
        ];
        selectedStatementId = analysis.id;
        pendingAnalysis = null;
        _pendingFile = null;
        importStatus = ImportStatus.idle;
        errorMessage = null;
        notifyListeners();
        return true;
      } on Object catch (error, stackTrace) {
        reportSanitizedError(
          error: error,
          stackTrace: stackTrace,
          library: 'SpendLens storage',
          operation: 'Saving an imported statement',
        );
        errorMessage = 'The analysis could not be saved on this device.';
        notifyListeners();
        return false;
      }
    });
  }

  void cancelImport() {
    pendingAnalysis = null;
    _pendingFile = null;
    importStatus = ImportStatus.idle;
    errorMessage = null;
    notifyListeners();
  }

  void selectStatement(String statementId) {
    selectedStatementId = statementId;
    notifyListeners();
  }

  Future<void> updateTransactionCategory({
    required String statementId,
    required String transactionId,
    required SpendCategory category,
    required bool rememberMerchant,
  }) async {
    await _financialMutationLock.synchronized(() async {
      if (_isClearingData) return;
      final statement = statements
          .where((item) => item.id == statementId)
          .firstOrNull;
      if (statement == null) return;
      final target = statement.transactions
          .where((item) => item.id == transactionId)
          .firstOrNull;
      if (target == null) return;

      final merchantKey = TransactionCategorizer.normalizeMerchant(
        target.payee,
      );
      final affectedStatements = <StatementAnalysis>[];
      final changedStatements = <StatementAnalysis>[];
      for (final current in statements) {
        var changed = false;
        final updatedTransactions = current.transactions
            .map((transaction) {
              final isTarget =
                  current.id == statementId && transaction.id == transactionId;
              final matchesMerchant =
                  rememberMerchant &&
                  merchantKey.isNotEmpty &&
                  TransactionCategorizer.normalizeMerchant(transaction.payee) ==
                      merchantKey;
              if (!isTarget && !matchesMerchant) return transaction;
              changed = true;
              return transaction.copyWith(
                category: category,
                categoryConfidence: 1,
                userEdited: true,
              );
            })
            .toList(growable: false);
        if (changed) {
          final updated = current.copyWith(transactions: updatedTransactions);
          affectedStatements.add(updated);
          changedStatements.add(updated);
        } else {
          affectedStatements.add(current);
        }
      }

      final shouldRemember = rememberMerchant && merchantKey.isNotEmpty;
      await repository.saveCategoryChanges(
        statements: changedStatements,
        normalizedMerchant: shouldRemember ? merchantKey : null,
        merchantCategory: shouldRemember ? category : null,
      );
      if (_isClearingData) return;
      statements = affectedStatements;
      if (shouldRemember) {
        merchantRules = {...merchantRules, merchantKey: category};
      }
      notifyListeners();
    });
  }

  Future<StatementAnalysis?> deleteStatement(String statementId) async {
    if (_isClearingData) return null;
    final removedIndex = statements.indexWhere(
      (item) => item.id == statementId,
    );
    if (removedIndex < 0) return null;
    final removed = statements[removedIndex];
    final previousSelection = selectedStatementId;
    final deleteGeneration = _dataGeneration;
    statements = statements.where((item) => item.id != statementId).toList();
    if (selectedStatementId == statementId) {
      selectedStatementId = statements.firstOrNull?.id;
    }
    notifyListeners();
    try {
      await _financialMutationLock.synchronized(
        () => repository.deleteStatement(statementId),
      );
      if (_dataGeneration == deleteGeneration) {
        _restorableDeletes[removed.id] = deleteGeneration;
      }
      return removed;
    } on Object {
      if (_dataGeneration == deleteGeneration &&
          !statements.any((item) => item.id == removed.id)) {
        final restored = statements.toList();
        final insertionIndex = removedIndex > restored.length
            ? restored.length
            : removedIndex;
        restored.insert(insertionIndex, removed);
        statements = restored;
      }
      if (_dataGeneration == deleteGeneration &&
          previousSelection == removed.id) {
        selectedStatementId = removed.id;
      } else if (_dataGeneration == deleteGeneration) {
        selectedStatementId ??= statements.firstOrNull?.id;
      }
      notifyListeners();
      rethrow;
    }
  }

  Future<bool> restoreStatement(StatementAnalysis statement) async {
    return _financialMutationLock.synchronized(() async {
      if (_isClearingData) return false;
      final restoreGeneration = _restorableDeletes.remove(statement.id);
      if (restoreGeneration == null || restoreGeneration != _dataGeneration) {
        return false;
      }
      await repository.saveStatement(statement);
      if (_isClearingData || restoreGeneration != _dataGeneration) {
        return false;
      }
      statements = [statement, ...statements];
      selectedStatementId = statement.id;
      notifyListeners();
      return true;
    });
  }

  Future<void> updateTheme(ThemePreference preference) async {
    final previous = settings;
    settings = settings.copyWith(themePreference: preference);
    notifyListeners();
    try {
      await settingsStore.save(settings);
    } on Object catch (error, stackTrace) {
      settings = previous;
      reportSanitizedError(
        error: error,
        stackTrace: stackTrace,
        library: 'SpendLens settings',
        operation: 'Saving theme preference',
      );
      notifyListeners();
    }
  }

  Future<void> updateLargeSpendThreshold(int paise) async {
    final previous = settings;
    settings = settings.copyWith(largeSpendThresholdPaise: paise);
    notifyListeners();
    try {
      await settingsStore.save(settings);
    } on Object catch (error, stackTrace) {
      settings = previous;
      reportSanitizedError(
        error: error,
        stackTrace: stackTrace,
        library: 'SpendLens settings',
        operation: 'Saving large-spend preference',
      );
      notifyListeners();
    }
  }

  Future<void> clearAllData() async {
    if (_isClearingData) return;
    _isClearingData = true;
    final previousStatements = statements;
    final previousRules = merchantRules;
    final previousSelection = selectedStatementId;
    _dataGeneration++;
    _restorableDeletes.clear();
    statements = const [];
    merchantRules = const {};
    selectedStatementId = null;
    pendingAnalysis = null;
    _pendingFile = null;
    notifyListeners();
    try {
      await _financialMutationLock.synchronized(
        repository.clearAllFinancialData,
      );
    } on Object {
      statements = previousStatements;
      merchantRules = previousRules;
      selectedStatementId = previousSelection;
      rethrow;
    } finally {
      _dataGeneration++;
      _restorableDeletes.clear();
      _isClearingData = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    repository.close();
    super.dispose();
  }

  void _reportUnexpectedImportError(Object error, StackTrace stackTrace) {
    _pendingFile = null;
    reportSanitizedError(
      error: error,
      stackTrace: stackTrace,
      library: 'SpendLens import',
      operation: 'Importing a statement',
    );
    importStatus = ImportStatus.failed;
    errorMessage = 'The statement could not be imported.';
    notifyListeners();
  }
}

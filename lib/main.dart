import 'package:flutter/material.dart';

import 'app.dart';
import 'application/app_controller.dart';
import 'data/importing/statement_file_picker.dart';
import 'data/parsing/pdf_text_extractor.dart';
import 'data/parsing/statement_text_parser.dart';
import 'data/storage/app_settings_store.dart';
import 'data/storage/local_statement_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final repository = LocalStatementRepository();
  runApp(
    SpendLensApp(
      controller: AppController(
        repository: repository,
        settingsStore: AppSettingsStore(repository),
        filePicker: const NativeStatementFilePicker(),
        pdfTextExtractor: const NativePdfTextExtractor(),
        statementParser: const StatementTextParser(),
      ),
    ),
  );
}

import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:spend_lens/app.dart';
import 'package:spend_lens/application/app_controller.dart';
import 'package:spend_lens/data/importing/statement_file_picker.dart';
import 'package:spend_lens/data/parsing/pdf_text_extractor.dart';
import 'package:spend_lens/data/parsing/statement_text_parser.dart';
import 'package:spend_lens/data/storage/app_settings_store.dart';
import 'package:spend_lens/data/storage/in_memory_statement_repository.dart';
import 'package:spend_lens/domain/models/app_settings.dart';

import 'fixtures/axis_statement_text.dart';

void main() {
  testWidgets('onboards, imports, reviews, and displays an analysis', (
    tester,
  ) async {
    final repository = InMemoryStatementRepository();
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FixtureFilePicker(),
      pdfTextExtractor: const _FixtureTextExtractor(),
      statementParser: const StatementTextParser(),
    );

    await tester.pumpWidget(SpendLensApp(controller: controller));
    await tester.pumpAndSettle();
    expect(find.text('Continue privately'), findsOneWidget);

    await tester.tap(find.text('Continue privately'));
    await tester.pumpAndSettle();
    expect(find.text('Import your first statement'), findsOneWidget);
    expect(find.text('Stored only on this device'), findsOneWidget);

    await tester.ensureVisible(find.text('Choose statement PDF'));
    await tester.tap(find.text('Choose statement PDF'));
    await tester.pumpAndSettle();
    expect(find.text('Review import'), findsOneWidget);
    expect(find.text('Verified'), findsOneWidget);
    expect(find.text('3 transactions · axis.pdf'), findsOneWidget);

    final saveButton = find.text('Save and view analysis');
    await tester.scrollUntilVisible(
      saveButton,
      300,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(saveButton);
    await tester.pumpAndSettle();
    expect(find.text('Total spent'), findsOneWidget);
    expect(find.text('Spend by category'), findsOneWidget);
  });

  testWidgets('shows all compact navigation destinations', (tester) async {
    final repository = InMemoryStatementRepository();
    await AppSettingsStore(
      repository,
    ).save(const AppSettings(hasCompletedOnboarding: true));
    final controller = AppController(
      repository: repository,
      settingsStore: AppSettingsStore(repository),
      filePicker: _FixtureFilePicker(),
      pdfTextExtractor: const _FixtureTextExtractor(),
      statementParser: const StatementTextParser(),
    );

    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(SpendLensApp(controller: controller));
    await tester.pumpAndSettle();

    expect(find.text('Overview'), findsWidgets);
    expect(find.text('Transactions'), findsOneWidget);
    expect(find.text('Statements'), findsOneWidget);
    expect(find.text('Settings'), findsOneWidget);
  });
}

class _FixtureFilePicker implements StatementFilePicker {
  @override
  Future<PickedStatementFile?> pickPdf() async => PickedStatementFile(
    name: 'axis.pdf',
    bytes: Uint8List.fromList([1, 2, 3]),
  );
}

class _FixtureTextExtractor implements PdfTextExtractor {
  const _FixtureTextExtractor();

  @override
  Future<String> extract(Uint8List bytes, {String? password}) async =>
      axisStatementText;
}

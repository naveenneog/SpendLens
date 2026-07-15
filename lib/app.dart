import 'package:flutter/material.dart';

import 'application/app_controller.dart';
import 'core/theme/app_theme.dart';
import 'domain/models/app_settings.dart';
import 'presentation/importing/import_flow_screens.dart';
import 'presentation/onboarding/onboarding_screen.dart';
import 'presentation/shell/adaptive_shell.dart';
import 'presentation/widgets/common.dart';

class SpendLensApp extends StatefulWidget {
  const SpendLensApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<SpendLensApp> createState() => _SpendLensAppState();
}

class _SpendLensAppState extends State<SpendLensApp> {
  @override
  void initState() {
    super.initState();
    widget.controller.initialize();
  }

  @override
  void dispose() {
    widget.controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final controller = widget.controller;
        return MaterialApp(
          title: 'SpendLens',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: switch (controller.settings.themePreference) {
            ThemePreference.system => ThemeMode.system,
            ThemePreference.light => ThemeMode.light,
            ThemePreference.dark => ThemeMode.dark,
          },
          home: _homeFor(controller),
        );
      },
    );
  }

  Widget _homeFor(AppController controller) {
    if (controller.bootstrapStatus == BootstrapStatus.loading) {
      return const _BootstrapLoadingScreen();
    }
    if (controller.bootstrapStatus == BootstrapStatus.failed) {
      return _BootstrapFailureScreen(
        message: controller.errorMessage ?? 'Local data could not be opened.',
        onRetry: controller.initialize,
      );
    }
    if (!controller.settings.hasCompletedOnboarding) {
      return OnboardingScreen(onContinue: controller.completeOnboarding);
    }

    return switch (controller.importStatus) {
      ImportStatus.choosingFile ||
      ImportStatus.extractingText ||
      ImportStatus.parsing => ImportProcessingScreen(
        status: controller.importStatus,
      ),
      ImportStatus.passwordRequired => PasswordScreen(
        fileName: controller.pendingFileName ?? 'Bank statement',
        onSubmit: controller.retryWithPassword,
        onCancel: controller.cancelImport,
      ),
      ImportStatus.failed => ImportFailureScreen(
        message: controller.errorMessage ?? 'The PDF could not be read.',
        onTryAnother: controller.importStatement,
        onCancel: controller.cancelImport,
      ),
      ImportStatus.review => ImportReviewScreen(
        analysis: controller.pendingAnalysis!,
        onSave: controller.savePendingAnalysis,
        onCancel: controller.cancelImport,
      ),
      ImportStatus.idle => AdaptiveShell(controller: controller),
    };
  }
}

class _BootstrapLoadingScreen extends StatelessWidget {
  const _BootstrapLoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        child: Center(child: CircularProgressIndicator.adaptive()),
      ),
    );
  }
}

class _BootstrapFailureScreen extends StatelessWidget {
  const _BootstrapFailureScreen({required this.message, required this.onRetry});

  final String message;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 520,
          child: EmptyState(
            icon: Icons.storage_outlined,
            title: 'Local data is unavailable',
            message: message,
            action: FilledButton(
              onPressed: onRetry,
              child: const Text('Try again'),
            ),
          ),
        ),
      ),
    );
  }
}

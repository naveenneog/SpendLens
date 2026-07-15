import '../../domain/models/app_settings.dart';
import 'statement_repository.dart';

class AppSettingsStore {
  const AppSettingsStore(this.repository);

  static const _onboardingKey = 'has_completed_onboarding';
  static const _themeKey = 'theme_preference';
  static const _largeSpendKey = 'large_spend_threshold_paise';

  final StatementRepository repository;

  Future<AppSettings> load() async {
    final onboarding = await repository.readSetting(_onboardingKey);
    final theme = await repository.readSetting(_themeKey);
    final largeSpend = await repository.readSetting(_largeSpendKey);
    return AppSettings(
      hasCompletedOnboarding: onboarding == 'true',
      themePreference: ThemePreference.values.firstWhere(
        (item) => item.name == theme,
        orElse: () => ThemePreference.system,
      ),
      largeSpendThresholdPaise:
          int.tryParse(largeSpend ?? '') ??
          const AppSettings().largeSpendThresholdPaise,
    );
  }

  Future<void> save(AppSettings settings) async {
    await Future.wait([
      repository.writeSetting(
        _onboardingKey,
        settings.hasCompletedOnboarding.toString(),
      ),
      repository.writeSetting(_themeKey, settings.themePreference.name),
      repository.writeSetting(
        _largeSpendKey,
        settings.largeSpendThresholdPaise.toString(),
      ),
    ]);
  }
}

enum ThemePreference { system, light, dark }

class AppSettings {
  const AppSettings({
    this.hasCompletedOnboarding = false,
    this.themePreference = ThemePreference.system,
    this.largeSpendThresholdPaise = 500000,
  });

  final bool hasCompletedOnboarding;
  final ThemePreference themePreference;
  final int largeSpendThresholdPaise;

  AppSettings copyWith({
    bool? hasCompletedOnboarding,
    ThemePreference? themePreference,
    int? largeSpendThresholdPaise,
  }) {
    return AppSettings(
      hasCompletedOnboarding:
          hasCompletedOnboarding ?? this.hasCompletedOnboarding,
      themePreference: themePreference ?? this.themePreference,
      largeSpendThresholdPaise:
          largeSpendThresholdPaise ?? this.largeSpendThresholdPaise,
    );
  }
}

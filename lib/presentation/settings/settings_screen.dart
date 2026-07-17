import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import '../../core/error_reporting.dart';
import '../../core/formatters.dart';
import '../../data/banks/indian_bank_registry.dart';
import '../../domain/models/app_settings.dart';
import '../../domain/models/bank.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            ResponsiveBody(
              maxWidth: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const ScreenHeading(
                    title: 'Preferences',
                    subtitle:
                        'Appearance, analysis thresholds, and local data controls',
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Appearance',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 10),
                  _ThemeControl(
                    value: controller.settings.themePreference,
                    onChanged: controller.updateTheme,
                  ),
                  const SizedBox(height: 28),
                  Text(
                    'Large-spend threshold',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Transactions at or above this amount appear in the large-spend list.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: controller.settings.largeSpendThresholdPaise,
                    decoration: const InputDecoration(labelText: 'Threshold'),
                    items: [
                      for (final value in const [
                        100000,
                        250000,
                        500000,
                        1000000,
                        2500000,
                        5000000,
                      ])
                        DropdownMenuItem(
                          value: value,
                          child: Text(AppFormatters.currencyFromPaise(value)),
                        ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        controller.updateLargeSpendThreshold(value);
                      }
                    },
                  ),
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 24),
                  Text(
                    'Parsing coverage',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.account_balance_outlined),
                    title: const Text('Supported bank registry'),
                    subtitle: Text(
                      '${IndianBankRegistry.banks.length} RBI-listed scheduled retail banks',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (context) => const SupportedBanksScreen(),
                      ),
                    ),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.tune_rounded),
                    title: const Text('Remembered merchant rules'),
                    subtitle: Text(
                      '${controller.merchantRules.length} saved on this device',
                    ),
                  ),
                  const SizedBox(height: 24),
                  const PrivacyNotice(),
                  const SizedBox(height: 32),
                  const Divider(),
                  const SizedBox(height: 24),
                  Text(
                    'Local data',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed:
                        controller.statements.isEmpty &&
                            controller.merchantRules.isEmpty
                        ? null
                        : () => _confirmClearData(context),
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: const Text('Delete statements and rules'),
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'SpendLens 0.2.0 · Offline deterministic analysis',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmClearData(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog.adaptive(
        title: const Text('Delete local financial data?'),
        content: const Text(
          'This removes all imported statements, transaction edits, and remembered merchant rules from this device. It cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete data'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).clearSnackBars();
    try {
      await controller.clearAllData();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Local statement data deleted.')),
      );
    } on Object catch (error, stackTrace) {
      reportSanitizedError(
        error: error,
        stackTrace: stackTrace,
        library: 'SpendLens settings',
        operation: 'Deleting local data',
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Local data could not be deleted.')),
      );
    }
  }
}

class _ThemeControl extends StatelessWidget {
  const _ThemeControl({required this.value, required this.onChanged});

  final ThemePreference value;
  final ValueChanged<ThemePreference> onChanged;

  @override
  Widget build(BuildContext context) {
    final labels = {
      ThemePreference.system: 'System',
      ThemePreference.light: 'Light',
      ThemePreference.dark: 'Dark',
    };
    if (Theme.of(context).platform == TargetPlatform.iOS) {
      return CupertinoSlidingSegmentedControl<ThemePreference>(
        groupValue: value,
        children: {
          for (final entry in labels.entries)
            entry.key: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(entry.value),
            ),
        },
        onValueChanged: (next) {
          if (next != null) onChanged(next);
        },
      );
    }
    return SegmentedButton<ThemePreference>(
      segments: [
        for (final entry in labels.entries)
          ButtonSegment(value: entry.key, label: Text(entry.value)),
      ],
      selected: {value},
      showSelectedIcon: false,
      onSelectionChanged: (selection) => onChanged(selection.single),
    );
  }
}

class SupportedBanksScreen extends StatelessWidget {
  const SupportedBanksScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final groups = {
      for (final category in BankCategory.values)
        category: IndianBankRegistry.banks
            .where((bank) => bank.category == category)
            .toList(growable: false),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('Bank registry')),
      body: SafeArea(
        top: false,
        child: ListView(
          children: [
            ResponsiveBody(
              maxWidth: 760,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    '${IndianBankRegistry.banks.length} scheduled retail banks',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Names and categories follow the RBI Bank Links directory checked ${IndianBankRegistry.sourceCheckedOn}. Every bank uses deterministic detection plus the generic balance-sequence parser; unfamiliar layouts are marked for review.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  for (final entry in groups.entries)
                    Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      child: ExpansionTile(
                        title: Text(entry.key.label),
                        subtitle: Text('${entry.value.length} banks'),
                        children: [
                          for (final bank in entry.value)
                            ListTile(
                              title: Text(bank.name),
                              subtitle: bank.statusNote == null
                                  ? null
                                  : Text(bank.statusNote!),
                              trailing: bank.status == BankStatus.revoked
                                  ? const Chip(label: Text('Historical'))
                                  : null,
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

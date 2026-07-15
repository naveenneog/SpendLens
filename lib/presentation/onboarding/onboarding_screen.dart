import 'package:flutter/material.dart';

import '../widgets/common.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key, required this.onContinue});

  final Future<bool> Function() onContinue;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _saving = false;
  bool _saveFailed = false;

  Future<void> _continue() async {
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    final saved = await widget.onContinue();
    if (!mounted || saved) return;
    setState(() {
      _saving = false;
      _saveFailed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 620,
          padding: const EdgeInsets.fromLTRB(24, 32, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          color: scheme.primary,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.document_scanner_outlined,
                          size: 34,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 32),
                      Text(
                        'See where your money went. Keep the statement private.',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'SpendLens reads bank-statement PDFs on your phone, checks the totals, and turns transactions into clear categories and daily trends.',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 36),
                      const _Principle(
                        icon: Icons.cloud_off_outlined,
                        title: 'No upload',
                        message:
                            'The PDF and extracted transactions stay on this device.',
                      ),
                      const _Principle(
                        icon: Icons.account_balance_outlined,
                        title: 'No bank connection',
                        message:
                            'Import a statement without sharing credentials or OTPs.',
                      ),
                      const _Principle(
                        icon: Icons.rule_outlined,
                        title: 'Reviewable results',
                        message:
                            'Balance checks and uncertain rows are shown before you save.',
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              if (_saveFailed) ...[
                Text(
                  'SpendLens could not save this preference. Check available device storage and try again.',
                  textAlign: TextAlign.center,
                  style: Theme.of(
                    context,
                  ).textTheme.bodyMedium?.copyWith(color: scheme.error),
                ),
                const SizedBox(height: 12),
              ],
              FilledButton.icon(
                onPressed: _saving ? null : _continue,
                icon: const Icon(Icons.arrow_forward_rounded),
                label: Text(_saving ? 'Saving…' : 'Continue privately'),
              ),
              const SizedBox(height: 8),
              Text(
                'SpendLens never asks for bank credentials.',
                textAlign: TextAlign.center,
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Principle extends StatelessWidget {
  const _Principle({
    required this.icon,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 48,
            height: 48,
            child: Icon(icon, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 3),
                Text(message, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

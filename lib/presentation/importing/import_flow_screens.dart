import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/statement.dart';
import '../../domain/models/transaction.dart';
import '../widgets/common.dart';

class ImportProcessingScreen extends StatelessWidget {
  const ImportProcessingScreen({super.key, required this.status});

  final ImportStatus status;

  @override
  Widget build(BuildContext context) {
    final label = switch (status) {
      ImportStatus.choosingFile => 'Opening your files…',
      ImportStatus.extractingText => 'Reading statement text on-device…',
      ImportStatus.parsing => 'Checking transactions and balances…',
      _ => 'Preparing your statement…',
    };
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Semantics(
            liveRegion: true,
            label: label,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(
                  width: 44,
                  height: 44,
                  child: CircularProgressIndicator.adaptive(),
                ),
                const SizedBox(height: 24),
                Text(label, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                Text(
                  'Nothing is uploaded.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class PasswordScreen extends StatefulWidget {
  const PasswordScreen({
    super.key,
    required this.fileName,
    required this.onSubmit,
    required this.onCancel,
  });

  final String fileName;
  final Future<void> Function(String password) onSubmit;
  final VoidCallback onCancel;

  @override
  State<PasswordScreen> createState() => _PasswordScreenState();
}

class _PasswordScreenState extends State<PasswordScreen> {
  final _controller = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  bool _submitting = false;
  bool _obscure = true;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    await widget.onSubmit(_controller.text);
    if (mounted) setState(() => _submitting = false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: _submitting ? null : widget.onCancel,
          icon: const Icon(Icons.close),
          tooltip: 'Cancel import',
        ),
        title: const Text('Unlock statement'),
      ),
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 520,
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 32),
                Icon(
                  Icons.lock_outline_rounded,
                  size: 48,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 20),
                Text(
                  'This PDF is password protected',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                Text(
                  widget.fileName,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 28),
                TextFormField(
                  controller: _controller,
                  obscureText: _obscure,
                  autofocus: true,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                  decoration: InputDecoration(
                    labelText: 'PDF password',
                    helperText:
                        'The password is used once in memory and is not saved.',
                    suffixIcon: IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure ? Icons.visibility : Icons.visibility_off,
                      ),
                      tooltip: _obscure ? 'Show password' : 'Hide password',
                    ),
                  ),
                  validator: (value) => value == null || value.isEmpty
                      ? 'Enter the PDF password'
                      : null,
                ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _submitting ? null : _submit,
                  child: Text(_submitting ? 'Unlocking…' : 'Unlock and read'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ImportFailureScreen extends StatelessWidget {
  const ImportFailureScreen({
    super.key,
    required this.message,
    required this.onTryAnother,
    required this.onCancel,
  });

  final String message;
  final Future<void> Function() onTryAnother;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: onCancel,
          icon: const Icon(Icons.close),
          tooltip: 'Close',
        ),
        title: const Text('Statement needs another format'),
      ),
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 560,
          child: EmptyState(
            icon: Icons.description_outlined,
            title: 'We could not read this statement',
            message:
                '$message\n\nUse a text-based PDF exported by your bank. Scanned photos are not supported yet.',
            action: FilledButton.icon(
              onPressed: onTryAnother,
              icon: const Icon(Icons.folder_open_outlined),
              label: const Text('Choose another PDF'),
            ),
          ),
        ),
      ),
    );
  }
}

class ImportReviewScreen extends StatelessWidget {
  const ImportReviewScreen({
    super.key,
    required this.analysis,
    required this.onSave,
    required this.onCancel,
  });

  final StatementAnalysis analysis;
  final Future<bool> Function() onSave;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final equation =
        analysis.openingBalancePaise != null &&
            analysis.closingBalancePaise != null
        ? '${AppFormatters.currencyFromPaise(analysis.openingBalancePaise!)} + '
              '${AppFormatters.currencyFromPaise(analysis.totalCreditsPaise)} − '
              '${AppFormatters.currencyFromPaise(analysis.totalDebitsPaise)} = '
              '${AppFormatters.currencyFromPaise(analysis.closingBalancePaise!)}'
        : 'Some statement summary balances were not available.';

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: onCancel,
          icon: const Icon(Icons.close),
          tooltip: 'Cancel import',
        ),
        title: const Text('Review import'),
      ),
      body: SafeArea(
        child: ResponsiveBody(
          maxWidth: 760,
          child: ListView(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      analysis.bank?.name ?? 'Bank not detected',
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  QualityBadge(analysis.quality),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                '${analysis.transactions.length} transactions · ${analysis.fileName}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (analysis.bank?.status.name == 'revoked') ...[
                const SizedBox(height: 16),
                _ReviewNotice(
                  icon: Icons.history_rounded,
                  color: AppTheme.warningFor(Theme.of(context).brightness),
                  title: 'Historical bank licence',
                  message: analysis.bank!.statusNote!,
                ),
              ],
              const SizedBox(height: 28),
              const SectionHeading(
                title: 'Balance check',
                subtitle:
                    'The statement is accepted only with visible reconciliation status.',
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        equation,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontFeatures: tabularFigures),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        analysis.quality == ParseQuality.verified
                            ? 'The extracted balance sequence reconciles.'
                            : 'Review the notes below before saving.',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
              ),
              if (analysis.warnings.isNotEmpty) ...[
                const SizedBox(height: 24),
                Text(
                  'Review notes',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                for (final warning in analysis.warnings)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      Icons.info_outline_rounded,
                      color: scheme.error,
                    ),
                    title: Text(warning.message),
                  ),
              ],
              const SizedBox(height: 24),
              const SectionHeading(
                title: 'Transaction preview',
                subtitle: 'The most recent extracted rows',
              ),
              const SizedBox(height: 8),
              for (final transaction in analysis.transactions.take(5))
                _ReviewTransaction(transaction: transaction),
              if (analysis.transactions.length > 5)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'And ${analysis.transactions.length - 5} more transactions',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              const SizedBox(height: 32),
              _ReviewActions(
                verified: analysis.quality == ParseQuality.verified,
                onSave: onSave,
                onCancel: onCancel,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReviewActions extends StatefulWidget {
  const _ReviewActions({
    required this.verified,
    required this.onSave,
    required this.onCancel,
  });

  final bool verified;
  final Future<bool> Function() onSave;
  final VoidCallback onCancel;

  @override
  State<_ReviewActions> createState() => _ReviewActionsState();
}

class _ReviewActionsState extends State<_ReviewActions> {
  bool _saving = false;
  bool _saveFailed = false;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _saveFailed = false;
    });
    final saved = await widget.onSave();
    if (!mounted || saved) return;
    setState(() {
      _saving = false;
      _saveFailed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_saveFailed) ...[
          Text(
            'The analysis could not be saved. Check available device storage and try again.',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.error,
            ),
          ),
          const SizedBox(height: 12),
        ],
        FilledButton.icon(
          onPressed: _saving ? null : _save,
          icon: const Icon(Icons.check_rounded),
          label: Text(
            _saving
                ? 'Saving…'
                : widget.verified
                ? 'Save and view analysis'
                : 'Save with review note',
          ),
        ),
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _saving ? null : widget.onCancel,
          child: const Text('Discard import'),
        ),
      ],
    );
  }
}

class _ReviewNotice extends StatelessWidget {
  const _ReviewNotice({
    required this.icon,
    required this.color,
    required this.title,
    required this.message,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String message;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 3),
                  Text(message),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewTransaction extends StatelessWidget {
  const _ReviewTransaction({required this.transaction});

  final BankTransaction transaction;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDebit = transaction.direction == TransactionDirection.debit;
    return Column(
      children: [
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(transaction.payee),
          subtitle: Text(
            '${AppFormatters.date(transaction.date)} · ${transaction.category.label}',
          ),
          trailing: AmountText(
            paise: transaction.amountPaise,
            semanticPrefix: transaction.direction.label,
            color: isDebit
                ? scheme.onSurface
                : AppTheme.successFor(Theme.of(context).brightness),
            style: Theme.of(context).textTheme.titleSmall,
          ),
        ),
        const Divider(),
      ],
    );
  }
}

import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import '../../core/error_reporting.dart';
import '../../core/formatters.dart';
import '../../domain/models/statement.dart';
import '../widgets/common.dart';

class StatementsScreen extends StatelessWidget {
  const StatementsScreen({
    super.key,
    required this.controller,
    required this.onOpenStatement,
  });

  final AppController controller;
  final ValueChanged<String> onOpenStatement;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Statements'),
        actions: [
          IconButton(
            onPressed: controller.importStatement,
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Import statement',
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ResponsiveBody(
          child: controller.statements.isEmpty
              ? EmptyState(
                  icon: Icons.folder_open_outlined,
                  title: 'No saved statements',
                  message:
                      'Imported analyses appear here until you delete them.',
                  action: FilledButton.icon(
                    onPressed: controller.importStatement,
                    icon: const Icon(Icons.upload_file_outlined),
                    label: const Text('Import statement'),
                  ),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ScreenHeading(
                      title: '${controller.statements.length} saved',
                      subtitle:
                          'All analyses and category edits remain on this device.',
                    ),
                    const SizedBox(height: 20),
                    Expanded(
                      child: Card(
                        child: ListView.separated(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          itemCount: controller.statements.length,
                          separatorBuilder: (context, index) => const Divider(),
                          itemBuilder: (context, index) {
                            final statement = controller.statements[index];
                            return Dismissible(
                              key: ValueKey(statement.id),
                              direction: DismissDirection.endToStart,
                              background: _DeleteBackground(
                                label:
                                    'Delete ${statement.bank?.name ?? 'statement'}',
                              ),
                              onDismissed: (_) =>
                                  _deleteStatement(context, statement),
                              child: _StatementTile(
                                statement: statement,
                                selected:
                                    controller.selectedStatementId ==
                                    statement.id,
                                onTap: () {
                                  controller.selectStatement(statement.id);
                                  onOpenStatement(statement.id);
                                },
                                onDelete: () =>
                                    _deleteStatement(context, statement),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Future<void> _deleteStatement(
    BuildContext context,
    StatementAnalysis statement,
  ) async {
    try {
      final removed = await controller.deleteStatement(statement.id);
      if (!context.mounted || removed == null) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('${statement.bank?.name ?? 'Statement'} deleted'),
            action: SnackBarAction(
              label: 'Undo',
              onPressed: () => _restoreStatement(context, removed),
            ),
          ),
        );
    } on Object catch (error, stackTrace) {
      reportSanitizedError(
        error: error,
        stackTrace: stackTrace,
        library: 'SpendLens statements',
        operation: 'Deleting a statement',
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The statement could not be deleted.')),
      );
    }
  }

  Future<void> _restoreStatement(
    BuildContext context,
    StatementAnalysis statement,
  ) async {
    try {
      final restored = await controller.restoreStatement(statement);
      if (!restored && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This undo is no longer available.')),
        );
      }
    } on Object catch (error, stackTrace) {
      reportSanitizedError(
        error: error,
        stackTrace: stackTrace,
        library: 'SpendLens statements',
        operation: 'Restoring a deleted statement',
      );
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The statement could not be restored.')),
      );
    }
  }
}

class _StatementTile extends StatelessWidget {
  const _StatementTile({
    required this.statement,
    required this.selected,
    required this.onTap,
    required this.onDelete,
  });

  final StatementAnalysis statement;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final period = statement.periodStart != null && statement.periodEnd != null
        ? '${AppFormatters.date(statement.periodStart!)} – ${AppFormatters.date(statement.periodEnd!)}'
        : AppFormatters.date(statement.importedAt);
    return ListTile(
      onTap: onTap,
      selected: selected,
      selectedTileColor: scheme.primary.withValues(alpha: 0.07),
      contentPadding: const EdgeInsets.fromLTRB(8, 8, 0, 8),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(Icons.account_balance_outlined, color: scheme.primary),
      ),
      title: Text(statement.bank?.name ?? 'Bank not detected'),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          '$period\n${statement.transactions.length} transactions · Spent ${AppFormatters.currencyFromPaise(statement.totalDebitsPaise)}',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      isThreeLine: true,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          QualityBadge(statement.quality),
          PopupMenuButton<String>(
            tooltip: 'Statement actions',
            onSelected: (value) {
              if (value == 'delete') onDelete();
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'delete',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.delete_outline),
                  title: Text('Delete'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DeleteBackground extends StatelessWidget {
  const _DeleteBackground({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        color: Theme.of(context).colorScheme.error,
        child: Icon(
          Icons.delete_outline,
          color: Theme.of(context).colorScheme.onError,
        ),
      ),
    );
  }
}

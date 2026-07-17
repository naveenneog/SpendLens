import 'dart:math';

import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import '../../core/error_reporting.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/statement.dart';
import '../../domain/models/transaction.dart';
import '../widgets/common.dart';

enum _DirectionFilter { all, debit, credit }

class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key, required this.controller});

  final AppController controller;

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  final _searchController = TextEditingController();
  String _query = '';
  SpendCategory? _category;
  _DirectionFilter _direction = _DirectionFilter.all;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final statement = widget.controller.selectedStatement;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Transactions'),
        actions: [
          IconButton(
            onPressed: widget.controller.importStatement,
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Import statement',
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: statement == null
            ? ResponsiveBody(
                child: EmptyState(
                  icon: Icons.receipt_long_outlined,
                  title: 'No transactions yet',
                  message:
                      'Import a statement to search, filter, and correct transaction categories.',
                  action: FilledButton.icon(
                    onPressed: widget.controller.importStatement,
                    icon: const Icon(Icons.upload_file_outlined),
                    label: const Text('Import statement'),
                  ),
                ),
              )
            : _buildTransactions(context, statement),
      ),
    );
  }

  Widget _buildTransactions(BuildContext context, StatementAnalysis statement) {
    final normalizedQuery = _query.trim().toLowerCase();
    final filtered = statement.transactions
        .where((transaction) {
          final matchesQuery =
              normalizedQuery.isEmpty ||
              transaction.payee.toLowerCase().contains(normalizedQuery) ||
              transaction.description.toLowerCase().contains(normalizedQuery);
          final matchesCategory =
              _category == null || transaction.category == _category;
          final matchesDirection = switch (_direction) {
            _DirectionFilter.all => true,
            _DirectionFilter.debit =>
              transaction.direction == TransactionDirection.debit,
            _DirectionFilter.credit =>
              transaction.direction == TransactionDirection.credit,
          };
          return matchesQuery && matchesCategory && matchesDirection;
        })
        .toList(growable: false);

    return ResponsiveBody(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ScreenHeading(
            title: '${statement.transactions.length} transactions',
            subtitle:
                '${statement.bank?.name ?? 'Imported statement'} · Tap a row to edit its category',
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            decoration: InputDecoration(
              labelText: 'Search transactions',
              hintText: 'Payee or description',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.clear_rounded),
                      tooltip: 'Clear search',
                    ),
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (context, constraints) {
              final direction = SegmentedButton<_DirectionFilter>(
                segments: const [
                  ButtonSegment(
                    value: _DirectionFilter.all,
                    label: Text('All'),
                  ),
                  ButtonSegment(
                    value: _DirectionFilter.debit,
                    label: Text('Spent'),
                  ),
                  ButtonSegment(
                    value: _DirectionFilter.credit,
                    label: Text('Received'),
                  ),
                ],
                selected: {_direction},
                showSelectedIcon: false,
                onSelectionChanged: (selection) =>
                    setState(() => _direction = selection.single),
              );
              final category = DropdownButtonFormField<SpendCategory?>(
                initialValue: _category,
                decoration: const InputDecoration(
                  labelText: 'Category',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 11,
                  ),
                ),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text('All categories'),
                  ),
                  for (final item in SpendCategory.values)
                    DropdownMenuItem(value: item, child: Text(item.label)),
                ],
                onChanged: (value) => setState(() => _category = value),
              );
              if (constraints.maxWidth < 640) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: direction,
                    ),
                    const SizedBox(height: 12),
                    category,
                  ],
                );
              }
              return Row(
                children: [
                  direction,
                  const SizedBox(width: 16),
                  Expanded(child: category),
                ],
              );
            },
          ),
          const SizedBox(height: 16),
          Text(
            '${filtered.length} shown',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: filtered.isEmpty
                ? EmptyState(
                    icon: Icons.filter_alt_off_outlined,
                    title: 'No matching transactions',
                    message:
                        'Adjust the search term, direction, or category filter.',
                    action: OutlinedButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() {
                          _query = '';
                          _category = null;
                          _direction = _DirectionFilter.all;
                        });
                      },
                      child: const Text('Clear filters'),
                    ),
                  )
                : Card(
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      itemCount: filtered.length,
                      separatorBuilder: (context, index) => const Divider(),
                      itemBuilder: (context, index) {
                        final transaction = filtered[index];
                        return _TransactionTile(
                          transaction: transaction,
                          onTap: () => _showCategoryEditor(
                            context,
                            statement,
                            transaction,
                          ),
                        );
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Future<void> _showCategoryEditor(
    BuildContext context,
    StatementAnalysis statement,
    BankTransaction transaction,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _CategoryEditor(
        transaction: transaction,
        onSave: (category, remember) =>
            widget.controller.updateTransactionCategory(
              statementId: statement.id,
              transactionId: transaction.id,
              category: category,
              rememberMerchant: remember,
            ),
      ),
    );
  }
}

class _TransactionTile extends StatelessWidget {
  const _TransactionTile({required this.transaction, required this.onTap});

  final BankTransaction transaction;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final categoryColor = AppTheme.categoryColor(
      transaction.category,
      Theme.of(context).brightness,
    );
    final isCredit = transaction.direction == TransactionDirection.credit;
    return Semantics(
      button: true,
      label:
          '${transaction.payee}, ${transaction.category.label}, ${transaction.direction.label} ${AppFormatters.currencyFromPaise(transaction.amountPaise)}, ${AppFormatters.date(transaction.date)}. Edit category.',
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 3),
        leading: ExcludeSemantics(
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: categoryColor.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(
              _categoryIcon(transaction.category),
              size: 20,
              color: categoryColor,
            ),
          ),
        ),
        title: Text(
          transaction.payee,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          '${AppFormatters.date(transaction.date)} · ${transaction.category.label}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: ExcludeSemantics(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              AmountText(
                paise: transaction.amountPaise,
                color: isCredit
                    ? AppTheme.successFor(Theme.of(context).brightness)
                    : scheme.onSurface,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              Text(
                transaction.direction.label,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryEditor extends StatefulWidget {
  const _CategoryEditor({required this.transaction, required this.onSave});

  final BankTransaction transaction;
  final Future<void> Function(SpendCategory category, bool remember) onSave;

  @override
  State<_CategoryEditor> createState() => _CategoryEditorState();
}

class _CategoryEditorState extends State<_CategoryEditor> {
  late SpendCategory _selected = widget.transaction.category;
  bool _remember = false;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(_selected, _remember);
      if (mounted) Navigator.pop(context);
    } on Object catch (error, stackTrace) {
      reportSanitizedError(
        error: error,
        stackTrace: stackTrace,
        library: 'SpendLens categories',
        operation: 'Saving a category change',
      );
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'The category change could not be saved.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + bottomInset),
      child: SizedBox(
        height: min(MediaQuery.sizeOf(context).height * 0.78, 700),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Change category',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 4),
            Text(
              widget.transaction.payee,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: ListView(
                children: [
                  for (final category in SpendCategory.values)
                    ListTile(
                      onTap: () => setState(() => _selected = category),
                      leading: Icon(
                        _categoryIcon(category),
                        color: AppTheme.categoryColor(
                          category,
                          Theme.of(context).brightness,
                        ),
                      ),
                      title: Text(category.label),
                      trailing: _selected == category
                          ? Icon(
                              Icons.check_circle_rounded,
                              color: Theme.of(context).colorScheme.primary,
                            )
                          : null,
                    ),
                ],
              ),
            ),
            const Divider(),
            SwitchListTile.adaptive(
              value: _remember,
              onChanged: (value) => setState(() => _remember = value),
              contentPadding: EdgeInsets.zero,
              title: const Text('Remember for this merchant'),
              subtitle: const Text(
                'Apply this category to matching saved and future transactions.',
              ),
            ),
            const SizedBox(height: 8),
            if (_error != null) ...[
              Text(
                _error!,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.error,
                ),
              ),
              const SizedBox(height: 8),
            ],
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Text(_saving ? 'Saving…' : 'Save category'),
            ),
          ],
        ),
      ),
    );
  }
}

IconData _categoryIcon(SpendCategory category) => switch (category) {
  SpendCategory.transfers => Icons.swap_horiz_rounded,
  SpendCategory.loansAndEmi => Icons.calendar_month_outlined,
  SpendCategory.rentAndHousing => Icons.apartment_outlined,
  SpendCategory.cashWithdrawal => Icons.local_atm_outlined,
  SpendCategory.homeAndHardware => Icons.home_repair_service_outlined,
  SpendCategory.foodAndDining => Icons.restaurant_outlined,
  SpendCategory.groceries => Icons.shopping_basket_outlined,
  SpendCategory.creditCardPayment => Icons.credit_card_outlined,
  SpendCategory.utilities => Icons.bolt_outlined,
  SpendCategory.medical => Icons.local_pharmacy_outlined,
  SpendCategory.fuel => Icons.local_gas_station_outlined,
  SpendCategory.transport => Icons.directions_transit_outlined,
  SpendCategory.shopping => Icons.shopping_bag_outlined,
  SpendCategory.entertainment => Icons.movie_outlined,
  SpendCategory.education => Icons.school_outlined,
  SpendCategory.insurance => Icons.health_and_safety_outlined,
  SpendCategory.governmentAndFees => Icons.account_balance_outlined,
  SpendCategory.income => Icons.payments_outlined,
  SpendCategory.interest => Icons.savings_outlined,
  SpendCategory.refund => Icons.replay_rounded,
  SpendCategory.other => Icons.category_outlined,
};

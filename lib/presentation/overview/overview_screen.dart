import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import '../../application/app_controller.dart';
import '../../core/formatters.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/models/statement.dart';
import '../../domain/models/transaction.dart';
import '../widgets/common.dart';

class OverviewScreen extends StatelessWidget {
  const OverviewScreen({super.key, required this.controller});

  final AppController controller;

  @override
  Widget build(BuildContext context) {
    final statement = controller.selectedStatement;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Overview'),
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
        child: statement == null
            ? ResponsiveBody(
                child: Column(
                  children: [
                    const PrivacyNotice(),
                    Expanded(
                      child: EmptyState(
                        icon: Icons.insights_outlined,
                        title: 'Import your first statement',
                        message:
                            'Choose a text-based bank PDF. SpendLens will detect the bank, check the balance sequence, and show the result before saving.',
                        action: FilledButton.icon(
                          onPressed: controller.importStatement,
                          icon: const Icon(Icons.upload_file_outlined),
                          label: const Text('Choose statement PDF'),
                        ),
                      ),
                    ),
                  ],
                ),
              )
            : _AnalysisOverview(
                statement: statement,
                statements: controller.statements,
                thresholdPaise: controller.settings.largeSpendThresholdPaise,
                onSelectStatement: controller.selectStatement,
              ),
      ),
    );
  }
}

class _AnalysisOverview extends StatelessWidget {
  const _AnalysisOverview({
    required this.statement,
    required this.statements,
    required this.thresholdPaise,
    required this.onSelectStatement,
  });

  final StatementAnalysis statement;
  final List<StatementAnalysis> statements;
  final int thresholdPaise;
  final ValueChanged<String> onSelectStatement;

  @override
  Widget build(BuildContext context) {
    final categoryTotals = <SpendCategory, int>{};
    final dailyTotals = <DateTime, int>{};
    for (final transaction in statement.transactions) {
      if (transaction.direction != TransactionDirection.debit) continue;
      categoryTotals.update(
        transaction.category,
        (value) => value + transaction.amountPaise,
        ifAbsent: () => transaction.amountPaise,
      );
      final day = DateTime(
        transaction.date.year,
        transaction.date.month,
        transaction.date.day,
      );
      dailyTotals.update(
        day,
        (value) => value + transaction.amountPaise,
        ifAbsent: () => transaction.amountPaise,
      );
    }
    final sortedCategories = categoryTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final daily = dailyTotals.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final largeSpends =
        statement.transactions
            .where(
              (item) =>
                  item.direction == TransactionDirection.debit &&
                  item.amountPaise >= thresholdPaise,
            )
            .toList()
          ..sort((a, b) => b.amountPaise.compareTo(a.amountPaise));

    return ListView(
      children: [
        ResponsiveBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PrivacyNotice(compact: true),
              const SizedBox(height: 24),
              ScreenHeading(
                title: statement.bank?.name ?? 'Imported statement',
                subtitle: _statementSubtitle(statement),
                trailing: QualityBadge(statement.quality),
              ),
              if (statements.length > 1) ...[
                const SizedBox(height: 16),
                _StatementSelector(
                  selected: statement,
                  statements: statements,
                  onSelected: onSelectStatement,
                ),
              ],
              const SizedBox(height: 24),
              _SummaryPanel(statement: statement),
              const SizedBox(height: 32),
              LayoutBuilder(
                builder: (context, constraints) {
                  final expanded = constraints.maxWidth >= 820;
                  if (!expanded) {
                    return Column(
                      children: [
                        _CategoryPanel(categories: sortedCategories),
                        const SizedBox(height: 24),
                        _DailyPanel(daily: daily),
                      ],
                    );
                  }
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: _CategoryPanel(categories: sortedCategories),
                      ),
                      const SizedBox(width: 24),
                      Expanded(child: _DailyPanel(daily: daily)),
                    ],
                  );
                },
              ),
              const SizedBox(height: 32),
              _LargeSpendsPanel(
                transactions: largeSpends,
                thresholdPaise: thresholdPaise,
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _statementSubtitle(StatementAnalysis statement) {
    final period = statement.periodStart != null && statement.periodEnd != null
        ? '${AppFormatters.date(statement.periodStart!)} – ${AppFormatters.date(statement.periodEnd!)}'
        : statement.fileName;
    return [
      period,
      if (statement.accountHint != null) statement.accountHint!,
      '${statement.transactions.length} transactions',
    ].join(' · ');
  }
}

class _StatementSelector extends StatelessWidget {
  const _StatementSelector({
    required this.selected,
    required this.statements,
    required this.onSelected,
  });

  final StatementAnalysis selected;
  final List<StatementAnalysis> statements;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      key: ValueKey(selected.id),
      initialValue: selected.id,
      decoration: const InputDecoration(
        labelText: 'Statement',
        prefixIcon: Icon(Icons.account_balance_outlined),
      ),
      items: [
        for (final statement in statements)
          DropdownMenuItem(
            value: statement.id,
            child: Text(
              '${statement.bank?.name ?? 'Unknown bank'} · ${AppFormatters.monthYear(statement.periodEnd ?? statement.importedAt)}',
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: (value) {
        if (value != null) onSelected(value);
      },
    );
  }
}

class _SummaryPanel extends StatelessWidget {
  const _SummaryPanel({required this.statement});

  final StatementAnalysis statement;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.maxWidth >= 760 ? 4 : 2;
          final itemWidth = (constraints.maxWidth - (columns - 1)) / columns;
          final items = [
            ('Total spent', statement.totalDebitsPaise, scheme.onSurface),
            (
              'Total received',
              statement.totalCreditsPaise,
              AppTheme.successFor(Theme.of(context).brightness),
            ),
            (
              'Opening balance',
              statement.openingBalancePaise,
              scheme.onSurface,
            ),
            (
              'Closing balance',
              statement.closingBalancePaise,
              scheme.onSurface,
            ),
          ];
          return Wrap(
            children: [
              for (var index = 0; index < items.length; index++)
                SizedBox(
                  width: itemWidth,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 116),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      border: Border(
                        right: index % columns != columns - 1
                            ? BorderSide(color: scheme.outlineVariant)
                            : BorderSide.none,
                        bottom: columns == 2 && index < 2
                            ? BorderSide(color: scheme.outlineVariant)
                            : BorderSide.none,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          items[index].$1,
                          style: Theme.of(context).textTheme.labelMedium
                              ?.copyWith(color: scheme.onSurfaceVariant),
                        ),
                        const SizedBox(height: 8),
                        if (items[index].$2 != null)
                          AmountText(
                            paise: items[index].$2!,
                            color: items[index].$3,
                            style: Theme.of(context).textTheme.titleLarge,
                          )
                        else
                          Text(
                            'Not found',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _CategoryPanel extends StatelessWidget {
  const _CategoryPanel({required this.categories});

  final List<MapEntry<SpendCategory, int>> categories;

  @override
  Widget build(BuildContext context) {
    final maxValue = categories.isEmpty ? 1 : categories.first.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SectionHeading(
          title: 'Spend by category',
          subtitle: 'Debits grouped by their current category',
        ),
        const SizedBox(height: 16),
        if (categories.isEmpty)
          const Text('No debit transactions in this statement.')
        else
          for (final entry in categories.take(8))
            _CategoryBar(
              category: entry.key,
              amountPaise: entry.value,
              fraction: entry.value / maxValue,
            ),
      ],
    );
  }
}

class _CategoryBar extends StatelessWidget {
  const _CategoryBar({
    required this.category,
    required this.amountPaise,
    required this.fraction,
  });

  final SpendCategory category;
  final int amountPaise;
  final double fraction;

  @override
  Widget build(BuildContext context) {
    final color = AppTheme.categoryColor(
      category,
      Theme.of(context).brightness,
    );
    return Semantics(
      label:
          '${category.label}, ${AppFormatters.currencyFromPaise(amountPaise)}',
      child: Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: ExcludeSemantics(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      category.label,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  AmountText(
                    paise: amountPaise,
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ],
              ),
              const SizedBox(height: 7),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: fraction,
                  minHeight: 9,
                  color: color,
                  backgroundColor: Theme.of(
                    context,
                  ).colorScheme.surfaceContainer,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DailyPanel extends StatelessWidget {
  const _DailyPanel({required this.daily});

  final List<MapEntry<DateTime, int>> daily;

  @override
  Widget build(BuildContext context) {
    final total = daily.fold<int>(0, (sum, entry) => sum + entry.value);
    final accessibleSummary = daily
        .map(
          (entry) =>
              '${AppFormatters.date(entry.key)} ${AppFormatters.currencyFromPaise(entry.value)}',
        )
        .join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(
          title: 'Daily spend',
          subtitle: daily.isEmpty
              ? 'No debit activity'
              : '${daily.length} active days · ${AppFormatters.currencyFromPaise(total)}',
        ),
        const SizedBox(height: 16),
        if (daily.isEmpty)
          const Text('No debit transactions in this statement.')
        else
          Semantics(
            label: 'Daily spend chart. $accessibleSummary',
            child: ExcludeSemantics(
              child: SizedBox(
                height: 230,
                child: BarChart(
                  BarChartData(
                    alignment: BarChartAlignment.spaceAround,
                    maxY:
                        daily.map((entry) => entry.value / 100).reduce(max) *
                        1.15,
                    minY: 0,
                    barTouchData: BarTouchData(enabled: true),
                    borderData: FlBorderData(show: false),
                    gridData: const FlGridData(
                      show: true,
                      drawVerticalLine: false,
                    ),
                    titlesData: FlTitlesData(
                      leftTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      topTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      rightTitles: const AxisTitles(
                        sideTitles: SideTitles(showTitles: false),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: 34,
                          getTitlesWidget: (value, meta) {
                            final index = value.toInt();
                            if (index < 0 || index >= daily.length) {
                              return const SizedBox.shrink();
                            }
                            final interval = max(1, (daily.length / 5).ceil());
                            if (index % interval != 0 &&
                                index != daily.length - 1) {
                              return const SizedBox.shrink();
                            }
                            return SideTitleWidget(
                              meta: meta,
                              child: Text(
                                AppFormatters.shortDate(daily[index].key),
                                style: Theme.of(context).textTheme.labelSmall,
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    barGroups: [
                      for (var index = 0; index < daily.length; index++)
                        BarChartGroupData(
                          x: index,
                          barRods: [
                            BarChartRodData(
                              toY: daily[index].value / 100,
                              width: max(7, min(18, 160 / daily.length)),
                              color: Theme.of(context).colorScheme.primary,
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : const Duration(milliseconds: 220),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _LargeSpendsPanel extends StatelessWidget {
  const _LargeSpendsPanel({
    required this.transactions,
    required this.thresholdPaise,
  });

  final List<BankTransaction> transactions;
  final int thresholdPaise;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeading(
          title: 'Large spends',
          subtitle:
              'Debits of ${AppFormatters.currencyFromPaise(thresholdPaise)} or more',
        ),
        const SizedBox(height: 8),
        if (transactions.isEmpty)
          Text(
            'No transactions crossed this threshold.',
            style: Theme.of(context).textTheme.bodyMedium,
          )
        else
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                children: [
                  for (
                    var index = 0;
                    index < min(8, transactions.length);
                    index++
                  ) ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(transactions[index].payee),
                      subtitle: Text(
                        '${AppFormatters.date(transactions[index].date)} · ${transactions[index].category.label}',
                      ),
                      trailing: AmountText(
                        paise: transactions[index].amountPaise,
                        semanticPrefix: 'Debit',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                    if (index != min(8, transactions.length) - 1)
                      const Divider(),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }
}

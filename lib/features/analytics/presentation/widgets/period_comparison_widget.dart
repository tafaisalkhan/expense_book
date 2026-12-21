import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:myexpence/core/providers/core_providers.dart';
import 'package:myexpence/core/utils/currency_formatters.dart';
import 'package:myexpence/core/utils/date_formatters.dart';
import 'package:myexpence/features/categories/presentation/providers/category_providers.dart';
import 'package:myexpence/features/expenses/domain/models/expense.dart';
import 'package:myexpence/features/subscription/presentation/providers/subscription_providers.dart';

enum ComparisonPeriod {
  todayVsYesterday,
  thisWeekVsLastWeek,
  thisMonthVsLastMonth,
  thisYearVsLastYear,
}

class PeriodComparisonData {
  final double periodAAmount;
  final double periodBAmount;
  final String periodALabel;
  final String periodBLabel;

  const PeriodComparisonData({
    required this.periodAAmount,
    required this.periodBAmount,
    required this.periodALabel,
    required this.periodBLabel,
  });

  double get difference => periodAAmount - periodBAmount;
  double get percentageChange => periodBAmount > 0
      ? ((periodAAmount - periodBAmount) / periodBAmount) * 100
      : 0.0;
}

final selectedComparisonPeriodProvider = StateProvider<ComparisonPeriod>(
    (ref) => ComparisonPeriod.thisMonthVsLastMonth);

final periodComparisonDataProvider =
    FutureProvider<PeriodComparisonData>((ref) async {
  final comparison = ref.watch(selectedComparisonPeriodProvider);
  final repo = ref.watch(expenseRepositoryProvider);
  final now = DateTime.now();

  switch (comparison) {
    case ComparisonPeriod.todayVsYesterday:
      final todayIso = DateFormatters.todayIso();
      final yesterdayIso = DateFormatters.yesterdayIso();
      final todayTotal = await repo.getTotalSpentForPeriod(
          startDate: todayIso, endDate: todayIso);
      final yesterdayTotal = await repo.getTotalSpentForPeriod(
          startDate: yesterdayIso, endDate: yesterdayIso);
      return PeriodComparisonData(
        periodAAmount: todayTotal,
        periodBAmount: yesterdayTotal,
        periodALabel: 'Today',
        periodBLabel: 'Yesterday',
      );

    case ComparisonPeriod.thisWeekVsLastWeek:
      final thisWeekStart = now.subtract(Duration(days: now.weekday - 1));
      final thisWeekEnd = thisWeekStart.add(const Duration(days: 6));
      final lastWeekStart = thisWeekStart.subtract(const Duration(days: 7));
      final lastWeekEnd = lastWeekStart.add(const Duration(days: 6));

      final thisWeekTotal = await repo.getTotalSpentForPeriod(
        startDate: DateFormatters.formatDateIso(thisWeekStart),
        endDate: DateFormatters.formatDateIso(thisWeekEnd),
      );
      final lastWeekTotal = await repo.getTotalSpentForPeriod(
        startDate: DateFormatters.formatDateIso(lastWeekStart),
        endDate: DateFormatters.formatDateIso(lastWeekEnd),
      );
      return PeriodComparisonData(
        periodAAmount: thisWeekTotal,
        periodBAmount: lastWeekTotal,
        periodALabel: 'This Week',
        periodBLabel: 'Last Week',
      );

    case ComparisonPeriod.thisMonthVsLastMonth:
      final thisMonthStart = DateTime(now.year, now.month, 1);
      final thisMonthEnd = DateTime(now.year, now.month + 1, 0);
      final lastMonthStart = DateTime(now.year, now.month - 1, 1);
      final lastMonthEnd = DateTime(now.year, now.month, 0);

      final thisMonthTotal = await repo.getTotalSpentForPeriod(
        startDate: DateFormatters.formatDateIso(thisMonthStart),
        endDate: DateFormatters.formatDateIso(thisMonthEnd),
      );
      final lastMonthTotal = await repo.getTotalSpentForPeriod(
        startDate: DateFormatters.formatDateIso(lastMonthStart),
        endDate: DateFormatters.formatDateIso(lastMonthEnd),
      );
      return PeriodComparisonData(
        periodAAmount: thisMonthTotal,
        periodBAmount: lastMonthTotal,
        periodALabel: 'This Month',
        periodBLabel: 'Last Month',
      );

    case ComparisonPeriod.thisYearVsLastYear:
      final thisYearStart = DateTime(now.year, 1, 1);
      final thisYearEnd = DateTime(now.year, 12, 31);
      final lastYearStart = DateTime(now.year - 1, 1, 1);
      final lastYearEnd = DateTime(now.year - 1, 12, 31);
      final thisYearTotal = await repo.getTotalSpentForPeriod(
        startDate: DateFormatters.formatDateIso(thisYearStart),
        endDate: DateFormatters.formatDateIso(thisYearEnd),
      );
      final lastYearTotal = await repo.getTotalSpentForPeriod(
        startDate: DateFormatters.formatDateIso(lastYearStart),
        endDate: DateFormatters.formatDateIso(lastYearEnd),
      );
      return PeriodComparisonData(
        periodAAmount: thisYearTotal,
        periodBAmount: lastYearTotal,
        periodALabel: 'This Year',
        periodBLabel: 'Last Year',
      );
  }
});

class PeriodComparisonWidget extends ConsumerWidget {
  const PeriodComparisonWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedPeriod = ref.watch(selectedComparisonPeriodProvider);
    final comparisonAsync = ref.watch(periodComparisonDataProvider);
    final isPremium = ref.watch(isPremiumUserProvider);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text(
                    'Period Comparison',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                DropdownButton<ComparisonPeriod>(
                  value: selectedPeriod,
                  underline: const SizedBox.shrink(),
                  isDense: true,
                  items: const [
                    DropdownMenuItem(
                        value: ComparisonPeriod.todayVsYesterday,
                        child: Text('Today vs Yesterday',
                            style: TextStyle(fontSize: 12))),
                    DropdownMenuItem(
                        value: ComparisonPeriod.thisWeekVsLastWeek,
                        child: Text('This Week vs Last Week',
                            style: TextStyle(fontSize: 12))),
                    DropdownMenuItem(
                        value: ComparisonPeriod.thisMonthVsLastMonth,
                        child: Text('This Month vs Last Month',
                            style: TextStyle(fontSize: 12))),
                    DropdownMenuItem(
                        value: ComparisonPeriod.thisYearVsLastYear,
                        child: Text('This Year vs Last Year',
                            style: TextStyle(fontSize: 12))),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      if (!isPremium &&
                          val != ComparisonPeriod.thisMonthVsLastMonth) {
                        context.push('/paywall',
                            extra: 'Advanced Period Comparisons');
                        return;
                      }
                      ref
                          .read(selectedComparisonPeriodProvider.notifier)
                          .state = val;
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            comparisonAsync.when(
              loading: () => const Center(
                  child: Padding(
                      padding: EdgeInsets.all(12.0),
                      child: CircularProgressIndicator())),
              error: (err, _) => Text('Error loading comparison: $err'),
              data: (data) {
                final diff = data.difference;
                final isIncrease = diff > 0;
                final pctStr =
                    '${data.percentageChange.abs().toStringAsFixed(1)}%';

                return Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(data.periodALabel,
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              CurrencyFormatters.format(data.periodAAmount),
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 17),
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(data.periodBLabel,
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey)),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              CurrencyFormatters.format(data.periodBAmount),
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 17),
                              maxLines: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 6),
                      decoration: BoxDecoration(
                        color: (isIncrease ? Colors.red : Colors.green)
                            .withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isIncrease
                                ? Icons.arrow_upward
                                : Icons.arrow_downward,
                            size: 13,
                            color: isIncrease ? Colors.red : Colors.green,
                          ),
                          const SizedBox(width: 2),
                          Text(
                            pctStr,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                              color: isIncrease ? Colors.red : Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

enum CategoryComparisonPeriod {
  week('Week', 'This Week', 'Last Week'),
  month('Month', 'This Month', 'Last Month'),
  year('Year', 'This Year', 'Last Year');

  final String label;
  final String currentLabel;
  final String previousLabel;
  const CategoryComparisonPeriod(
      this.label, this.currentLabel, this.previousLabel);
}

enum ReportChartType { pie, bar, line }

final selectedReportChartTypeProvider =
    StateProvider<ReportChartType>((ref) => ReportChartType.pie);

class CategoryPeriodMetrics {
  final double quantity;
  final double total;

  const CategoryPeriodMetrics({required this.quantity, required this.total});

  double get averagePrice => quantity > 0 ? total / quantity : 0;
}

class CategoryComparisonRow {
  final String categoryId;
  final CategoryPeriodMetrics current;
  final CategoryPeriodMetrics previous;

  const CategoryComparisonRow({
    required this.categoryId,
    required this.current,
    required this.previous,
  });

  double get totalChangePercent => previous.total > 0
      ? ((current.total - previous.total) / previous.total) * 100
      : 0;
}

List<CategoryComparisonRow> buildCategoryComparisonRows(
  List<Expense> current,
  List<Expense> previous,
) {
  Map<String, CategoryPeriodMetrics> aggregate(List<Expense> expenses) {
    final quantities = <String, double>{};
    final totals = <String, double>{};
    for (final expense in expenses) {
      if (expense.isDeleted || expense.status == ExpenseStatus.cancelled) {
        continue;
      }
      final rawQuantity = expense.details['quantity'];
      final parsedQuantity = rawQuantity is num
          ? rawQuantity.toDouble()
          : double.tryParse(rawQuantity?.toString() ?? '');
      final quantity =
          parsedQuantity != null && parsedQuantity > 0 ? parsedQuantity : 1.0;
      quantities[expense.categoryId] =
          (quantities[expense.categoryId] ?? 0) + quantity;
      totals[expense.categoryId] =
          (totals[expense.categoryId] ?? 0) + expense.amount;
    }
    return {
      for (final id in totals.keys)
        id: CategoryPeriodMetrics(
          quantity: quantities[id] ?? 0,
          total: totals[id] ?? 0,
        ),
    };
  }

  final currentMap = aggregate(current);
  final previousMap = aggregate(previous);
  final ids = {...currentMap.keys, ...previousMap.keys};
  final rows = ids
      .map((id) => CategoryComparisonRow(
            categoryId: id,
            current: currentMap[id] ??
                const CategoryPeriodMetrics(quantity: 0, total: 0),
            previous: previousMap[id] ??
                const CategoryPeriodMetrics(quantity: 0, total: 0),
          ))
      .toList();
  rows.sort((a, b) => b.current.total.compareTo(a.current.total));
  return rows;
}

final selectedCategoryComparisonPeriodProvider =
    StateProvider<CategoryComparisonPeriod>(
        (ref) => CategoryComparisonPeriod.month);

final categoryComparisonRowsProvider =
    FutureProvider<List<CategoryComparisonRow>>((ref) async {
  final period = ref.watch(selectedCategoryComparisonPeriodProvider);
  final repo = ref.watch(expenseRepositoryProvider);
  final now = DateTime.now();
  late DateTime currentStart;
  late DateTime currentEnd;
  late DateTime previousStart;
  late DateTime previousEnd;

  switch (period) {
    case CategoryComparisonPeriod.week:
      currentStart = now.subtract(Duration(days: now.weekday - 1));
      currentEnd = currentStart.add(const Duration(days: 6));
      previousStart = currentStart.subtract(const Duration(days: 7));
      previousEnd = previousStart.add(const Duration(days: 6));
      break;
    case CategoryComparisonPeriod.month:
      currentStart = DateTime(now.year, now.month, 1);
      currentEnd = DateTime(now.year, now.month + 1, 0);
      previousStart = DateTime(now.year, now.month - 1, 1);
      previousEnd = DateTime(now.year, now.month, 0);
      break;
    case CategoryComparisonPeriod.year:
      currentStart = DateTime(now.year, 1, 1);
      currentEnd = DateTime(now.year, 12, 31);
      previousStart = DateTime(now.year - 1, 1, 1);
      previousEnd = DateTime(now.year - 1, 12, 31);
      break;
  }

  final current = await repo.getExpensesForPeriod(
    startDate: DateFormatters.formatDateIso(currentStart),
    endDate: DateFormatters.formatDateIso(currentEnd),
  );
  final previous = await repo.getExpensesForPeriod(
    startDate: DateFormatters.formatDateIso(previousStart),
    endDate: DateFormatters.formatDateIso(previousEnd),
  );
  return buildCategoryComparisonRows(current, previous);
});

class CategoryComparisonWidget extends ConsumerWidget {
  const CategoryComparisonWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(selectedCategoryComparisonPeriodProvider);
    final chartType = ref.watch(selectedReportChartTypeProvider);
    final isPremium = ref.watch(isPremiumUserProvider);
    final rowsAsync = ref.watch(categoryComparisonRowsProvider);
    final categories = ref.watch(categoriesListProvider).valueOrNull ?? [];
    final names = {
      for (final category in categories) category.id: category.name
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Category Comparison Report',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            const SizedBox(height: 4),
            const Text('Compare quantity, average price, and total spending',
                style: TextStyle(fontSize: 12, color: Colors.grey)),
            const SizedBox(height: 12),
            SegmentedButton<CategoryComparisonPeriod>(
              segments: CategoryComparisonPeriod.values
                  .map((value) => ButtonSegment(
                        value: value,
                        label: Text(value.label),
                      ))
                  .toList(),
              selected: {period},
              onSelectionChanged: (selection) {
                final selected = selection.first;
                if (!isPremium && selected != CategoryComparisonPeriod.month) {
                  context.push('/paywall', extra: 'Advanced Report Periods');
                  return;
                }
                ref
                    .read(selectedCategoryComparisonPeriodProvider.notifier)
                    .state = selected;
              },
            ),
            const SizedBox(height: 10),
            SegmentedButton<ReportChartType>(
              segments: const [
                ButtonSegment(
                    value: ReportChartType.pie,
                    icon: Icon(Icons.pie_chart_outline),
                    label: Text('Pie')),
                ButtonSegment(
                    value: ReportChartType.bar,
                    icon: Icon(Icons.bar_chart),
                    label: Text('Bar')),
                ButtonSegment(
                    value: ReportChartType.line,
                    icon: Icon(Icons.show_chart),
                    label: Text('Line')),
              ],
              selected: {chartType},
              onSelectionChanged: (selection) {
                final selected = selection.first;
                if (!isPremium && selected != ReportChartType.pie) {
                  context.push('/paywall', extra: 'Advanced Report Graphs');
                  return;
                }
                ref.read(selectedReportChartTypeProvider.notifier).state =
                    selected;
              },
            ),
            if (!isPremium) ...[
              const SizedBox(height: 10),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => context.push('/paywall', extra: 'Full Reports'),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.amber.shade700),
                  ),
                  child: const Row(children: [
                    Icon(Icons.lock_outline, color: Colors.amber),
                    SizedBox(width: 8),
                    Expanded(
                        child: Text(
                            'Free: monthly pie and top 3 categories. Unlock all periods, graphs, and details.')),
                    Icon(Icons.chevron_right),
                  ]),
                ),
              ),
            ],
            const SizedBox(height: 16),
            rowsAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (error, _) =>
                  Text('Could not load category report: $error'),
              data: (rows) {
                final visibleRows = isPremium ? rows : rows.take(3).toList();
                return rows.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 20),
                        child:
                            Center(child: Text('No expenses to compare yet.')),
                      )
                    : Column(
                        children: [
                          _CategoryComparisonChart(
                            rows: visibleRows,
                            names: names,
                            type: chartType,
                          ),
                          const SizedBox(height: 16),
                          ...visibleRows.map((row) => _CategoryComparisonTile(
                                name: names[row.categoryId] ??
                                    row.categoryId
                                        .replaceFirst('cat_', '')
                                        .toUpperCase(),
                                row: row,
                                period: period,
                              )),
                        ],
                      );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryComparisonChart extends StatelessWidget {
  final List<CategoryComparisonRow> rows;
  final Map<String, String> names;
  final ReportChartType type;

  const _CategoryComparisonChart(
      {required this.rows, required this.names, required this.type});

  String _name(CategoryComparisonRow row) =>
      names[row.categoryId] ??
      row.categoryId.replaceFirst('cat_', '').toUpperCase();

  @override
  Widget build(BuildContext context) {
    if (rows.isEmpty) return const SizedBox.shrink();
    if (type == ReportChartType.pie) {
      final total = rows.fold<double>(0, (sum, row) => sum + row.current.total);
      return Column(children: [
        SizedBox(
          height: 220,
          child: PieChart(PieChartData(
            centerSpaceRadius: 38,
            sectionsSpace: 3,
            sections: List.generate(rows.length, (index) {
              final row = rows[index];
              final colors = [
                Colors.teal,
                Colors.blue,
                Colors.orange,
                Colors.purple,
                Colors.red,
                Colors.green
              ];
              return PieChartSectionData(
                value: row.current.total,
                color: colors[index % colors.length],
                radius: 64,
                title: total == 0
                    ? '0%'
                    : '${(row.current.total / total * 100).round()}%',
                titleStyle: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold),
              );
            }),
          )),
        ),
        Wrap(
          spacing: 12,
          runSpacing: 6,
          children: List.generate(rows.length, (index) {
            final colors = [
              Colors.teal,
              Colors.blue,
              Colors.orange,
              Colors.purple,
              Colors.red,
              Colors.green
            ];
            return Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  width: 10, height: 10, color: colors[index % colors.length]),
              const SizedBox(width: 4),
              Text(_name(rows[index]), style: const TextStyle(fontSize: 11)),
            ]);
          }),
        ),
      ]);
    }
    final maxValue = rows.fold<double>(0, (max, row) {
      final value = row.current.total > row.previous.total
          ? row.current.total
          : row.previous.total;
      return value > max ? value : max;
    });
    if (type == ReportChartType.bar) {
      return SizedBox(
        height: 260,
        child: BarChart(BarChartData(
          maxY: maxValue <= 0 ? 1 : maxValue * 1.2,
          barGroups: List.generate(
              rows.length,
              (index) => BarChartGroupData(x: index, barRods: [
                    BarChartRodData(
                        toY: rows[index].previous.total,
                        width: 9,
                        color: Colors.grey),
                    BarChartRodData(
                        toY: rows[index].current.total,
                        width: 9,
                        color: Colors.teal),
                  ])),
          titlesData: FlTitlesData(
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                    showTitles: true,
                    getTitlesWidget: (value, meta) {
                      final index = value.toInt();
                      if (index < 0 || index >= rows.length) {
                        return const SizedBox.shrink();
                      }
                      final name = _name(rows[index]);
                      return Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                              name.length > 5 ? name.substring(0, 5) : name,
                              style: const TextStyle(fontSize: 9)));
                    })),
          ),
        )),
      );
    }
    return SizedBox(
      height: 260,
      child: LineChart(LineChartData(
        minY: 0,
        maxY: maxValue <= 0 ? 1 : maxValue * 1.2,
        lineBarsData: [
          LineChartBarData(
              spots: List.generate(rows.length,
                  (i) => FlSpot(i.toDouble(), rows[i].previous.total)),
              color: Colors.grey,
              barWidth: 3),
          LineChartBarData(
              spots: List.generate(rows.length,
                  (i) => FlSpot(i.toDouble(), rows[i].current.total)),
              color: Colors.teal,
              barWidth: 3),
        ],
        titlesData: const FlTitlesData(
          topTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          rightTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
          bottomTitles: AxisTitles(sideTitles: SideTitles(showTitles: false)),
        ),
      )),
    );
  }
}

class _CategoryComparisonTile extends StatelessWidget {
  final String name;
  final CategoryComparisonRow row;
  final CategoryComparisonPeriod period;

  const _CategoryComparisonTile({
    required this.name,
    required this.row,
    required this.period,
  });

  String _quantity(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final change = row.totalChangePercent;
    final changeColor = change > 0 ? Colors.red : Colors.green;
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () {
        showModalBottomSheet<void>(
          context: context,
          builder: (ctx) => SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          '$name Details',
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold),
                        ),
                      ),
                      Text(
                        '${change >= 0 ? '+' : ''}${change.toStringAsFixed(1)}%',
                        style: TextStyle(
                            color: changeColor,
                            fontSize: 15,
                            fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  _metricRow(
                      'Period', period.currentLabel, period.previousLabel),
                  _metricRow('Quantity', _quantity(row.current.quantity),
                      _quantity(row.previous.quantity)),
                  _metricRow(
                      'Avg. price',
                      CurrencyFormatters.format(row.current.averagePrice),
                      CurrencyFormatters.format(row.previous.averagePrice)),
                  _metricRow(
                      'Total',
                      CurrencyFormatters.format(row.current.total),
                      CurrencyFormatters.format(row.previous.total),
                      bold: true),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        );
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(name,
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                Text(
                  '${change >= 0 ? '+' : ''}${change.toStringAsFixed(1)}%',
                  style: TextStyle(
                      color: changeColor, fontWeight: FontWeight.bold),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, size: 16),
              ],
            ),
            const SizedBox(height: 10),
            _metricRow('Period', period.currentLabel, period.previousLabel),
            _metricRow('Quantity', _quantity(row.current.quantity),
                _quantity(row.previous.quantity)),
            _metricRow(
                'Avg. price',
                CurrencyFormatters.format(row.current.averagePrice),
                CurrencyFormatters.format(row.previous.averagePrice)),
            _metricRow('Total', CurrencyFormatters.format(row.current.total),
                CurrencyFormatters.format(row.previous.total),
                bold: true),
          ],
        ),
      ),
    );
  }

  Widget _metricRow(String label, String current, String previous,
      {bool bold = false}) {
    final style = TextStyle(
        fontSize: 12, fontWeight: bold ? FontWeight.bold : FontWeight.normal);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(flex: 3, child: Text(label, style: style)),
          Expanded(flex: 4, child: Text(current, style: style)),
          Expanded(flex: 4, child: Text(previous, style: style)),
        ],
      ),
    );
  }
}

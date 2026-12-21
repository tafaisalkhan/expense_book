import 'dart:math' as math;
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:myexpence/core/theme/app_theme.dart';
import 'package:myexpence/core/utils/currency_formatters.dart';
import 'package:myexpence/features/ads/presentation/providers/ad_providers.dart';
import 'package:myexpence/features/categories/domain/models/category.dart';
import 'package:myexpence/features/categories/presentation/providers/category_providers.dart';
import 'package:myexpence/features/expenses/domain/models/expense.dart';
import 'package:myexpence/features/expenses/presentation/providers/expense_providers.dart';
import 'package:myexpence/features/people/domain/models/person.dart';
import 'package:myexpence/features/people/presentation/providers/people_providers.dart';

enum AnalyticsPeriod { day, week, month, year }

enum AnalyticsChartType { bar, line, pie }

class _PeriodBucket {
  final String label;
  final double amount;
  const _PeriodBucket(this.label, this.amount);
}

class DashboardAnalyticsChartsSection extends ConsumerStatefulWidget {
  const DashboardAnalyticsChartsSection({super.key});

  @override
  ConsumerState<DashboardAnalyticsChartsSection> createState() =>
      _DashboardAnalyticsChartsSectionState();
}

class _DashboardAnalyticsChartsSectionState
    extends ConsumerState<DashboardAnalyticsChartsSection> {
  bool _unlocked = false;

  @override
  Widget build(BuildContext context) {
    final adState = ref.watch(adNotifierProvider);
    final isVip = adState.isAdsRemoved || adState.hasActiveSubscription;

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  (_unlocked || isVip) ? Icons.bar_chart : Icons.lock_outline,
                  color: AppTheme.primaryColor,
                ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    'Interactive Graphs & Comparisons',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Open horizontally scrollable Day / Week / Month / Year graphs (Bar, Line, Pie), period comparisons, family member & category breakdowns, and expenses.',
              style: TextStyle(fontSize: 13, color: Colors.grey[700]),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: Icon((_unlocked || isVip)
                    ? Icons.open_in_new
                    : Icons.play_circle_outline),
                label: Text((_unlocked || isVip)
                    ? 'Open Interactive Graphs'
                    : 'Watch Rewarded Ad to Open Graphs'),
                onPressed: () {
                  void openScreen() {
                    if (!context.mounted) return;
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const DashboardAnalyticsScreen(),
                      ),
                    );
                  }

                  if (_unlocked || isVip) {
                    openScreen();
                  } else {
                    ref.read(adNotifierProvider.notifier).runWithRewardedAd(
                          context,
                          featureName: 'Dashboard Graphs',
                          onRewardGranted: () {
                            if (mounted) setState(() => _unlocked = true);
                            openScreen();
                          },
                        );
                  }
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class DashboardAnalyticsScreen extends ConsumerStatefulWidget {
  const DashboardAnalyticsScreen({super.key});

  @override
  ConsumerState<DashboardAnalyticsScreen> createState() =>
      _DashboardAnalyticsScreenState();
}

class _DashboardAnalyticsScreenState
    extends ConsumerState<DashboardAnalyticsScreen> {
  AnalyticsPeriod _period = AnalyticsPeriod.month;
  AnalyticsChartType _chartType = AnalyticsChartType.bar;
  String? _selectedMemberId;

  static const List<Color> _palette = [
    Color(0xFF4F46E5),
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
    Color(0xFF8B5CF6),
    Color(0xFFEC4899),
    Color(0xFF14B8A6),
  ];

  @override
  Widget build(BuildContext context) {
    final expensesAsync = ref.watch(allExpensesProvider);
    final people = ref.watch(peopleListProvider).valueOrNull ?? <Person>[];
    final categories =
        ref.watch(categoriesListProvider).valueOrNull ?? <Category>[];
    final categoryMap = {for (final c in categories) c.id: c};
    final personMap = <String, Person>{};
    for (final p in people) {
      if (p.id != null) personMap[p.id!.toString()] = p;
      if (p.uuid.isNotEmpty) personMap[p.uuid] = p;
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Interactive Analytics')),
      body: expensesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(child: Text('Error loading graphs: $err')),
        data: (expenses) {
          final buckets = _buildBuckets(expenses);
          final periodExpenses = _filterByCurrentPeriod(expenses);
          final comparisons = _buildComparisons(expenses);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Interactive Analytics',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),

                // Period Selector (Default: Month)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: AnalyticsPeriod.values.map((p) {
                      final label = p.name[0].toUpperCase() + p.name.substring(1);
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _period == p,
                          onSelected: (_) => setState(() => _period = p),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 8),

                // Chart Type Switcher (Bar / Line / Pie)
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: AnalyticsChartType.values.map((t) {
                      final label =
                          '${t.name[0].toUpperCase()}${t.name.substring(1)} Chart';
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(label),
                          selected: _chartType == t,
                          onSelected: (_) => setState(() => _chartType = t),
                        ),
                      );
                    }).toList(),
                  ),
                ),
                const SizedBox(height: 14),

                // Horizontally Scrollable Chart
                if (buckets.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(child: Text('No expense data for this period.')),
                  )
                else
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: math.max(
                          MediaQuery.of(context).size.width - 64,
                          buckets.length * 56.0),
                      height: 230,
                      child: _buildChart(buckets),
                    ),
                  ),

                // Period Comparisons (if previous data available)
                if (comparisons.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  const Text(
                    'Period Comparisons',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: comparisons),
                  ),
                ],

                // Family Member Breakdown
                if (people.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  Text(
                    'By Family Member (${_period.name.toUpperCase()})',
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  _buildMemberBreakdown(periodExpenses, personMap),
                ],

                // Category Breakdown (with optional Family Member filter)
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'By Category (${_period.name.toUpperCase()})',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    if (people.isNotEmpty)
                      DropdownButton<String?>(
                        value: _selectedMemberId,
                        hint: const Text('All Members',
                            style: TextStyle(fontSize: 12)),
                        underline: const SizedBox.shrink(),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All Members',
                                style: TextStyle(fontSize: 12)),
                          ),
                          ...people.map((p) => DropdownMenuItem<String?>(
                                value: p.id?.toString(),
                                child: Text(p.name,
                                    style: const TextStyle(fontSize: 12)),
                              )),
                        ],
                        onChanged: (val) =>
                            setState(() => _selectedMemberId = val),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                _buildCategoryBreakdown(periodExpenses, categoryMap),

                // Expenses List for Selected Period (Day / Week / Month / Year)
                const SizedBox(height: 18),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Expenses (${_period.name.toUpperCase()}) (${periodExpenses.length})',
                      style: const TextStyle(
                          fontSize: 15, fontWeight: FontWeight.bold),
                    ),
                    if (periodExpenses.isNotEmpty)
                      TextButton(
                        onPressed: () => _showExpenseListSheet(
                          '${_period.name.toUpperCase()} Expenses',
                          periodExpenses,
                        ),
                        child: const Text('View All',
                            style: TextStyle(fontSize: 12)),
                      ),
                  ],
                ),
                if (periodExpenses.isEmpty)
                  const Text('No expenses in this period.',
                      style: TextStyle(fontSize: 12))
                else
                  Column(
                    children: periodExpenses.take(10).map((e) {
                      final catName =
                          categoryMap[e.categoryId]?.name ?? e.categoryId;
                      final title = (e.merchant?.isNotEmpty == true
                              ? e.merchant!
                              : (e.description?.isNotEmpty == true
                                  ? e.description!
                                  : catName))
                          .trim();
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500),
                                  ),
                                  Text(
                                    '${e.expenseDate} • $catName',
                                    style: TextStyle(
                                        fontSize: 11, color: Colors.grey[600]),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              CurrencyFormatters.format(e.amount),
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildChart(List<_PeriodBucket> buckets) {
    final maxY = buckets.fold<double>(
            0.0, (m, b) => b.amount > m ? b.amount : m) *
        1.2;
    final safeMaxY = maxY <= 0 ? 100.0 : maxY;

    switch (_chartType) {
      case AnalyticsChartType.bar:
        return BarChart(
          BarChartData(
            maxY: safeMaxY,
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (val, _) {
                    final idx = val.toInt();
                    if (idx < 0 || idx >= buckets.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(buckets[idx].label,
                          style: const TextStyle(fontSize: 10)),
                    );
                  },
                ),
              ),
            ),
            barGroups: List.generate(buckets.length, (i) {
              return BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: buckets[i].amount,
                    color: _palette[i % _palette.length],
                    width: 20,
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(6)),
                  ),
                ],
              );
            }),
          ),
        );

      case AnalyticsChartType.line:
        return LineChart(
          LineChartData(
            minY: 0,
            maxY: safeMaxY,
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  getTitlesWidget: (val, _) {
                    final idx = val.toInt();
                    if (idx < 0 || idx >= buckets.length) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(buckets[idx].label,
                          style: const TextStyle(fontSize: 10)),
                    );
                  },
                ),
              ),
            ),
            lineBarsData: [
              LineChartBarData(
                spots: List.generate(
                  buckets.length,
                  (i) => FlSpot(i.toDouble(), buckets[i].amount),
                ),
                isCurved: true,
                color: AppTheme.primaryColor,
                barWidth: 3,
                dotData: const FlDotData(show: true),
                belowBarData: BarAreaData(
                  show: true,
                  color: AppTheme.primaryColor.withValues(alpha: 0.15),
                ),
              ),
            ],
          ),
        );

      case AnalyticsChartType.pie:
        final nonZero = buckets.where((b) => b.amount > 0).toList();
        if (nonZero.isEmpty) {
          return const Center(child: Text('No spending in this period.'));
        }
        return Row(
          children: [
            SizedBox(
              width: 200,
              height: 200,
              child: PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 36,
                  sections: List.generate(nonZero.length, (i) {
                    return PieChartSectionData(
                      value: nonZero[i].amount,
                      color: _palette[i % _palette.length],
                      title: nonZero[i].label,
                      radius: 56,
                      titleStyle: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: Colors.white),
                    );
                  }),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(nonZero.length, (i) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        color: _palette[i % _palette.length],
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${nonZero[i].label}: ${CurrencyFormatters.format(nonZero[i].amount)}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ],
        );
    }
  }

  List<_PeriodBucket> _buildBuckets(List<Expense> expenses) {
    final now = DateTime.now();
    switch (_period) {
      case AnalyticsPeriod.day:
        return List.generate(14, (i) {
          final day = now.subtract(Duration(days: 13 - i));
          final key = DateFormat('yyyy-MM-dd').format(day);
          final sum = expenses
              .where((e) => e.expenseDate == key)
              .fold<double>(0.0, (s, e) => s + e.amount);
          return _PeriodBucket(DateFormat('d MMM').format(day), sum);
        });
      case AnalyticsPeriod.week:
        return List.generate(8, (i) {
          final weekStart =
              now.subtract(Duration(days: (7 - i) * 7 + (now.weekday - 1)));
          final weekEnd = weekStart.add(const Duration(days: 6));
          final sum = expenses.where((e) {
            final dt = DateTime.tryParse(e.expenseDate);
            if (dt == null) return false;
            return !dt.isBefore(DateTime(
                    weekStart.year, weekStart.month, weekStart.day)) &&
                !dt.isAfter(
                    DateTime(weekEnd.year, weekEnd.month, weekEnd.day));
          }).fold<double>(0.0, (s, e) => s + e.amount);
          return _PeriodBucket(DateFormat('d/M').format(weekStart), sum);
        });
      case AnalyticsPeriod.month:
        return List.generate(12, (i) {
          final m = i + 1;
          final sum = expenses.where((e) {
            final dt = DateTime.tryParse(e.expenseDate);
            return dt != null && dt.year == now.year && dt.month == m;
          }).fold<double>(0.0, (s, e) => s + e.amount);
          return _PeriodBucket(DateFormat('MMM').format(DateTime(now.year, m)), sum);
        });
      case AnalyticsPeriod.year:
        final years = <int>{now.year};
        for (final e in expenses) {
          final dt = DateTime.tryParse(e.expenseDate);
          if (dt != null) years.add(dt.year);
        }
        final sorted = years.toList()..sort();
        return sorted.map((y) {
          final sum = expenses.where((e) {
            final dt = DateTime.tryParse(e.expenseDate);
            return dt != null && dt.year == y;
          }).fold<double>(0.0, (s, e) => s + e.amount);
          return _PeriodBucket('$y', sum);
        }).toList();
    }
  }

  List<Expense> _filterByCurrentPeriod(List<Expense> expenses) {
    final now = DateTime.now();
    return expenses.where((e) {
      final dt = DateTime.tryParse(e.expenseDate);
      if (dt == null) return false;
      switch (_period) {
        case AnalyticsPeriod.day:
          return dt.year == now.year &&
              dt.month == now.month &&
              dt.day == now.day;
        case AnalyticsPeriod.week:
          final start = now.subtract(const Duration(days: 6));
          final sDate = DateTime(start.year, start.month, start.day);
          final eDate = DateTime(now.year, now.month, now.day);
          return !dt.isBefore(sDate) && !dt.isAfter(eDate);
        case AnalyticsPeriod.month:
          return dt.year == now.year && dt.month == now.month;
        case AnalyticsPeriod.year:
          return dt.year == now.year;
      }
    }).toList();
  }

  List<Widget> _buildComparisons(List<Expense> expenses) {
    final now = DateTime.now();
    double sumRange(DateTime start, DateTime end) {
      return expenses.where((e) {
        final dt = DateTime.tryParse(e.expenseDate);
        if (dt == null) return false;
        return !dt.isBefore(start) && !dt.isAfter(end);
      }).fold<double>(0.0, (s, e) => s + e.amount);
    }

    final cards = <Widget>[];
    void addCard(String title, double current, double previous) {
      if (previous <= 0 && current <= 0) return;
      final diffPct =
          previous > 0 ? ((current - previous) / previous) * 100.0 : 0.0;
      cards.add(
        Container(
          width: 155,
          margin: const EdgeInsets.only(right: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: 0.4),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              Text('Now: ${CurrencyFormatters.format(current)}',
                  style: const TextStyle(fontSize: 11)),
              Text('Prev: ${CurrencyFormatters.format(previous)}',
                  style: TextStyle(fontSize: 11, color: Colors.grey[700])),
              if (previous > 0)
                Text(
                  '${diffPct >= 0 ? '+' : ''}${diffPct.toStringAsFixed(1)}%',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: diffPct > 0 ? Colors.red : Colors.green,
                  ),
                ),
            ],
          ),
        ),
      );
    }

    // Day comparison
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    addCard('Day (Today vs Yest)', sumRange(today, today),
        sumRange(yesterday, yesterday));

    // Week comparison
    final thisWeekStart = today.subtract(Duration(days: today.weekday - 1));
    final lastWeekStart = thisWeekStart.subtract(const Duration(days: 7));
    addCard(
      'Week (This vs Last)',
      sumRange(thisWeekStart, thisWeekStart.add(const Duration(days: 6))),
      sumRange(lastWeekStart, lastWeekStart.add(const Duration(days: 6))),
    );

    // Month comparison
    final thisMonthStart = DateTime(now.year, now.month, 1);
    final thisMonthEnd = DateTime(now.year, now.month + 1, 0);
    final lastMonthStart = DateTime(now.year, now.month - 1, 1);
    final lastMonthEnd = DateTime(now.year, now.month, 0);
    addCard('Month (This vs Last)', sumRange(thisMonthStart, thisMonthEnd),
        sumRange(lastMonthStart, lastMonthEnd));

    // Year comparison
    addCard(
      'Year (${now.year} vs ${now.year - 1})',
      sumRange(DateTime(now.year, 1, 1), DateTime(now.year, 12, 31)),
      sumRange(DateTime(now.year - 1, 1, 1), DateTime(now.year - 1, 12, 31)),
    );

    return cards;
  }

  Widget _buildMemberBreakdown(
      List<Expense> periodExpenses, Map<String, Person> personMap) {
    final totals = <String, double>{};
    for (final e in periodExpenses) {
      final pid = (e.personId == null || e.personId.toString().isEmpty)
          ? 'self'
          : e.personId.toString();
      totals[pid] = (totals[pid] ?? 0.0) + e.amount;
    }
    if (totals.isEmpty) {
      return const Text('No member expenses in this period.',
          style: TextStyle(fontSize: 12));
    }
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      children: entries.map((entry) {
        final name = entry.key == 'self'
            ? 'Complete Family Expense'
            : (personMap[entry.key]?.name ?? entry.key);
        final memberExpenses = periodExpenses.where((e) {
          final pid = (e.personId == null || e.personId.toString().isEmpty)
              ? 'self'
              : e.personId.toString();
          return pid == entry.key;
        }).toList();
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _showExpenseListSheet(name, memberExpenses),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13)),
                ),
                const SizedBox(width: 8),
                Row(
                  children: [
                    Text(
                      CurrencyFormatters.format(entry.value),
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right, size: 16),
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildCategoryBreakdown(
      List<Expense> periodExpenses, Map<String, Category> categoryMap) {
    final filtered = _selectedMemberId == null
        ? periodExpenses
        : periodExpenses
            .where((e) => e.personId?.toString() == _selectedMemberId)
            .toList();
    final totals = <String, double>{};
    for (final e in filtered) {
      totals[e.categoryId] = (totals[e.categoryId] ?? 0.0) + e.amount;
    }
    if (totals.isEmpty) {
      return const Text('No category expenses in this period.',
          style: TextStyle(fontSize: 12));
    }
    final entries = totals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      children: entries.map((entry) {
        final name = categoryMap[entry.key]?.name ?? entry.key;
        final catExpenses =
            filtered.where((e) => e.categoryId == entry.key).toList();
        return InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _showExpenseListSheet(name, catExpenses),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13)),
                ),
                const SizedBox(width: 8),
                Row(
                  children: [
                    Text(
                      CurrencyFormatters.format(entry.value),
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right, size: 16),
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  void _showExpenseListSheet(String title, List<Expense> items) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => SafeArea(
        child: DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.55,
          maxChildSize: 0.9,
          builder: (_, scrollController) => Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        '$title (${items.length})',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.bold),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  itemCount: items.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final e = items[i];
                    final subtitle = (e.merchant?.isNotEmpty == true
                            ? e.merchant!
                            : (e.description ?? ''))
                        .trim();
                    return ListTile(
                      title: Text(
                        subtitle.isEmpty ? e.categoryId : subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      subtitle: Text(e.expenseDate),
                      trailing: Text(
                        CurrencyFormatters.format(e.amount),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

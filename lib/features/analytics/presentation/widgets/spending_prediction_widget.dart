import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:myexpence/core/providers/core_providers.dart';
import 'package:myexpence/core/utils/currency_formatters.dart';
import 'package:myexpence/core/utils/date_formatters.dart';
import 'package:myexpence/features/subscription/presentation/providers/subscription_providers.dart';

enum PredictionPeriod { day, week, month, year }

class PredictionBaseline {
  final String label;
  final double amount;
  final double weight;
  const PredictionBaseline(this.label, this.amount, this.weight);
}

class SpendingPrediction {
  final String periodLabel;
  final double predictedAmount;
  final double actualSoFar;
  final List<PredictionBaseline> baselines;

  const SpendingPrediction({
    required this.periodLabel,
    required this.predictedAmount,
    required this.actualSoFar,
    required this.baselines,
  });

  double get difference => actualSoFar - predictedAmount;
  double get differencePercent =>
      predictedAmount > 0 ? difference / predictedAmount * 100 : 0;
}

final selectedPredictionPeriodProvider =
    StateProvider<PredictionPeriod>((ref) => PredictionPeriod.day);

DateTime _safeDate(int year, int month, int day) {
  final first = DateTime(year, month, 1);
  final lastDay = DateTime(first.year, first.month + 1, 0).day;
  return DateTime(first.year, first.month, day.clamp(1, lastDay));
}

final spendingPredictionProvider =
    FutureProvider<SpendingPrediction>((ref) async {
  final period = ref.watch(selectedPredictionPeriodProvider);
  final repo = ref.watch(expenseRepositoryProvider);
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  Future<double?> totalIfData(DateTime start, DateTime end) async {
    final startIso = DateFormatters.formatDateIso(start);
    final endIso = DateFormatters.formatDateIso(end);
    final expenses =
        await repo.getExpensesForPeriod(startDate: startIso, endDate: endIso);
    final valid = expenses
        .where((expense) =>
            !expense.isDeleted && expense.status.code != 'CANCELLED')
        .toList();
    if (valid.isEmpty) return null;
    return valid.fold<double>(0, (sum, expense) => sum + expense.amount);
  }

  late DateTime currentStart;
  late DateTime currentEnd;
  late String label;
  final candidates =
      <({String label, DateTime start, DateTime end, double weight})>[];

  switch (period) {
    case PredictionPeriod.day:
      currentStart = today;
      currentEnd = today;
      label = 'Today';
      final yesterday = today.subtract(const Duration(days: 1));
      final lastWeekDay = today.subtract(const Duration(days: 7));
      final lastMonthDay = _safeDate(today.year, today.month - 1, today.day);
      final lastYearDay = _safeDate(today.year - 1, today.month, today.day);
      candidates.addAll([
        (label: 'Yesterday', start: yesterday, end: yesterday, weight: .40),
        (
          label: 'Same weekday last week',
          start: lastWeekDay,
          end: lastWeekDay,
          weight: .25
        ),
        (
          label: 'Same day last month',
          start: lastMonthDay,
          end: lastMonthDay,
          weight: .20
        ),
        (
          label: 'Same day last year',
          start: lastYearDay,
          end: lastYearDay,
          weight: .15
        ),
      ]);
      break;
    case PredictionPeriod.week:
      currentStart = today.subtract(Duration(days: today.weekday - 1));
      currentEnd = currentStart.add(const Duration(days: 6));
      label = 'This Week';
      candidates.addAll([
        (
          label: 'Last week',
          start: currentStart.subtract(const Duration(days: 7)),
          end: currentEnd.subtract(const Duration(days: 7)),
          weight: .55
        ),
        (
          label: 'Same week last month',
          start: _safeDate(
              currentStart.year, currentStart.month - 1, currentStart.day),
          end: _safeDate(currentEnd.year, currentEnd.month - 1, currentEnd.day),
          weight: .25
        ),
        (
          label: 'Same week last year',
          start: _safeDate(
              currentStart.year - 1, currentStart.month, currentStart.day),
          end: _safeDate(currentEnd.year - 1, currentEnd.month, currentEnd.day),
          weight: .20
        ),
      ]);
      break;
    case PredictionPeriod.month:
      currentStart = DateTime(today.year, today.month, 1);
      currentEnd = DateTime(today.year, today.month + 1, 0);
      label = 'This Month';
      candidates.addAll([
        (
          label: 'Last month',
          start: DateTime(today.year, today.month - 1, 1),
          end: DateTime(today.year, today.month, 0),
          weight: .65
        ),
        (
          label: 'Same month last year',
          start: DateTime(today.year - 1, today.month, 1),
          end: DateTime(today.year - 1, today.month + 1, 0),
          weight: .35
        ),
      ]);
      break;
    case PredictionPeriod.year:
      currentStart = DateTime(today.year, 1, 1);
      currentEnd = DateTime(today.year, 12, 31);
      label = 'This Year';
      candidates.addAll([
        (
          label: 'Last year',
          start: DateTime(today.year - 1, 1, 1),
          end: DateTime(today.year - 1, 12, 31),
          weight: .70
        ),
        (
          label: 'Two years ago',
          start: DateTime(today.year - 2, 1, 1),
          end: DateTime(today.year - 2, 12, 31),
          weight: .30
        ),
      ]);
      break;
  }

  final actualSoFar = await totalIfData(
          currentStart, currentEnd.isAfter(today) ? today : currentEnd) ??
      0;
  final baselines = <PredictionBaseline>[];
  for (final candidate in candidates) {
    final amount = await totalIfData(candidate.start, candidate.end);
    if (amount != null) {
      baselines
          .add(PredictionBaseline(candidate.label, amount, candidate.weight));
    }
  }
  final availableWeight =
      baselines.fold<double>(0, (sum, item) => sum + item.weight);
  final predicted = availableWeight == 0
      ? 0.0
      : baselines.fold<double>(
              0, (sum, item) => sum + item.amount * item.weight) /
          availableWeight;

  return SpendingPrediction(
    periodLabel: label,
    predictedAmount: predicted,
    actualSoFar: actualSoFar,
    baselines: baselines,
  );
});

class SpendingPredictionWidget extends ConsumerWidget {
  const SpendingPredictionWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(selectedPredictionPeriodProvider);
    final prediction = ref.watch(spendingPredictionProvider);
    final premium = ref.watch(isPremiumUserProvider);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Row(children: [
            Icon(Icons.auto_graph, color: Colors.teal),
            SizedBox(width: 8),
            Expanded(
                child: Text('Spending Prediction',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.bold))),
          ]),
          const SizedBox(height: 4),
          const Text(
              'Calculated only from historical periods that contain expense data.',
              style: TextStyle(fontSize: 12, color: Colors.grey)),
          const SizedBox(height: 12),
          SegmentedButton<PredictionPeriod>(
            segments: PredictionPeriod.values
                .map((value) => ButtonSegment(
                    value: value,
                    label: Text(
                        value.name[0].toUpperCase() + value.name.substring(1))))
                .toList(),
            selected: {period},
            onSelectionChanged: (selection) {
              final selected = selection.first;
              if (!premium && selected != PredictionPeriod.day) {
                context.push('/paywall',
                    extra: 'Week, Month & Year Predictions');
                return;
              }
              ref.read(selectedPredictionPeriodProvider.notifier).state =
                  selected;
            },
          ),
          const SizedBox(height: 16),
          prediction.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => Text('Could not calculate prediction: $error'),
            data: (data) {
              if (data.baselines.isEmpty) {
                return const Padding(
                  padding: EdgeInsets.symmetric(vertical: 18),
                  child: Text(
                      'Not enough historical expense data for a prediction yet.'),
                );
              }
              final over = data.difference > 0;
              return Column(children: [
                Row(children: [
                  Expanded(
                      child: _PredictionValue(
                          label: '${data.periodLabel} prediction',
                          value: data.predictedAmount)),
                  Expanded(
                      child: _PredictionValue(
                          label: 'Actual so far', value: data.actualSoFar)),
                ]),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: data.predictedAmount <= 0
                      ? 0
                      : (data.actualSoFar / data.predictedAmount).clamp(0, 1),
                  minHeight: 9,
                  borderRadius: BorderRadius.circular(8),
                  color: over ? Colors.red : Colors.teal,
                ),
                const SizedBox(height: 8),
                Text(
                  '${data.difference.abs() < .01 ? 'On prediction' : over ? 'Above prediction' : 'Below prediction'} ${data.difference.abs() < .01 ? '' : 'by ${CurrencyFormatters.format(data.difference.abs())} (${data.differencePercent.abs().toStringAsFixed(1)}%)'}',
                  style: TextStyle(
                      color: over ? Colors.red : Colors.teal,
                      fontWeight: FontWeight.bold),
                ),
                const Divider(height: 24),
                ...data.baselines.map((item) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(children: [
                        Expanded(child: Text(item.label)),
                        Text(CurrencyFormatters.format(item.amount),
                            style:
                                const TextStyle(fontWeight: FontWeight.w600)),
                      ]),
                    )),
              ]);
            },
          ),
        ]),
      ),
    );
  }
}

class _PredictionValue extends StatelessWidget {
  final String label;
  final double value;
  const _PredictionValue({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 11, color: Colors.grey)),
          const SizedBox(height: 3),
          FittedBox(
              child: Text(CurrencyFormatters.format(value),
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold))),
        ],
      );
}

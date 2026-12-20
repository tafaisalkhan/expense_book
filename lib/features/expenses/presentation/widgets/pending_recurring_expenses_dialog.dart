import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myexpence/core/providers/core_providers.dart';
import 'package:myexpence/core/utils/currency_formatters.dart';
import 'package:myexpence/features/categories/presentation/providers/category_providers.dart';
import 'package:myexpence/features/expenses/domain/models/expense.dart';
import 'package:myexpence/features/expenses/presentation/providers/expense_providers.dart';

Future<void> showPendingRecurringExpensesDialog(
    BuildContext context, WidgetRef ref) async {
  final pending = await ref.read(pendingRecurringExpensesProvider.future);
  if (pending.isEmpty || !context.mounted) return;
  await Navigator.of(context).push<void>(MaterialPageRoute(
    fullscreenDialog: true,
    builder: (_) => const PendingRecurringExpensesScreen(),
  ));
}

class PendingRecurringExpensesScreen extends ConsumerStatefulWidget {
  const PendingRecurringExpensesScreen({super.key});

  @override
  ConsumerState<PendingRecurringExpensesScreen> createState() =>
      _PendingRecurringExpensesScreenState();
}

class _PendingRecurringExpensesScreenState
    extends ConsumerState<PendingRecurringExpensesScreen> {
  final _repeat = <String, bool>{};
  final _busy = <String>{};

  String? _scheduleId(Expense expense) {
    final id = expense.recurringOccurrenceId;
    return id != null && id.contains(':') ? id.split(':').first : null;
  }

  String _cleanId(String id) => id
      .replaceFirst('cat_', '')
      .split('_')
      .where((word) => word.isNotEmpty)
      .map((word) => '${word[0].toUpperCase()}${word.substring(1)}')
      .join(' ');

  String _name(Expense expense, Map<String, String> categoryNames,
      Map<String, String> subcategoryNames) {
    final subcategory = expense.subcategoryId == null
        ? null
        : subcategoryNames[expense.subcategoryId!];
    if (subcategory != null && subcategory.isNotEmpty) return subcategory;
    final description = expense.description?.trim();
    if (description != null &&
        description.isNotEmpty &&
        description != expense.categoryId) {
      return description;
    }
    for (final key in const [
      'itemName',
      'itemOrService',
      'serviceName',
      'productName'
    ]) {
      final value = expense.details[key]?.toString().trim();
      if (value != null && value.isNotEmpty) return value;
    }
    final merchant = expense.merchant?.trim();
    if (merchant != null && merchant.isNotEmpty) return merchant;
    return categoryNames[expense.categoryId] ?? _cleanId(expense.categoryId);
  }

  Future<void> _setRepeat(Expense expense, bool value) async {
    final scheduleId = _scheduleId(expense);
    if (scheduleId == null) return;
    setState(() => _repeat[expense.uuid] = value);
    await ref
        .read(recurringExpenseServiceProvider)
        .setScheduleActive(scheduleId, value);
  }

  Future<void> _review(Expense expense, bool approve) async {
    if (_busy.contains(expense.uuid)) return;
    setState(() => _busy.add(expense.uuid));
    try {
      final notifier = ref.read(expenseNotifierProvider.notifier);
      if (approve) {
        await notifier.approveExpense(expense.uuid);
      } else {
        await notifier.rejectExpense(expense.uuid);
        final scheduleId = _scheduleId(expense);
        if (scheduleId != null && (_repeat[expense.uuid] ?? true)) {
          await ref
              .read(recurringExpenseServiceProvider)
              .scheduleNextDayRetry(scheduleId);
        }
      }
    } finally {
      if (mounted) setState(() => _busy.remove(expense.uuid));
    }
  }

  Future<void> _editAmount(Expense expense) async {
    final ctrl =
        TextEditingController(text: expense.amount.toStringAsFixed(2));
    final newAmt = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Update Rate / Amount'),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'New Amount (${CurrencyFormatters.defaultCurrency})',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              final val = double.tryParse(ctrl.text.trim());
              Navigator.pop(ctx, (val != null && val > 0) ? val : null);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (newAmt == null || !mounted) return;
    await ref.read(recurringExpenseServiceProvider).updatePendingAmountAndTemplate(
          expenseUuid: expense.uuid,
          scheduleId: _scheduleId(expense),
          newAmount: newAmt,
        );
    ref.invalidate(pendingRecurringExpensesProvider);
  }

  Future<void> _approveAll(List<Expense> expenses) async {
    for (final expense in expenses) {
      await _review(expense, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending = ref.watch(pendingRecurringExpensesProvider);
    final categories = ref.watch(categoriesListProvider).valueOrNull ?? [];
    final categoryNames = <String, String>{};
    final subcategoryNames = <String, String>{};
    for (final category in categories) {
      categoryNames[category.id] = category.name;
      if (category.uuid != null) categoryNames[category.uuid!] = category.name;
      for (final subcategory in category.subcategories) {
        subcategoryNames[subcategory.id] = subcategory.name;
        if (subcategory.uuid != null) {
          subcategoryNames[subcategory.uuid!] = subcategory.name;
        }
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Recurring expenses'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Done')),
        ],
      ),
      body: pending.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) => Center(child: Text('Could not load: $error')),
        data: (expenses) => expenses.isEmpty
            ? const Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.task_alt, color: Colors.green, size: 64),
                  SizedBox(height: 16),
                  Text('All recurring expenses have been reviewed.'),
                ]),
              )
            : Column(children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Skip this time removes only today’s expense. It will appear again tomorrow unless Repeat again is turned off.',
                    style: TextStyle(
                        height: 1.35,
                        color: Theme.of(context).colorScheme.onSurfaceVariant),
                  ),
                ),
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
                    itemCount: expenses.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (_, index) => _expenseCard(
                      expenses[index],
                      categoryNames,
                      subcategoryNames,
                    ),
                  ),
                ),
              ]),
      ),
      bottomNavigationBar: pending.valueOrNull?.isNotEmpty == true
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: FilledButton.icon(
                  onPressed: () => _approveAll(pending.valueOrNull!),
                  icon: const Icon(Icons.done_all),
                  label: const Text('Approve all'),
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52)),
                ),
              ),
            )
          : null,
    );
  }

  Widget _expenseCard(Expense expense, Map<String, String> categoryNames,
      Map<String, String> subcategoryNames) {
    final repeating = _repeat[expense.uuid] ?? true;
    final busy = _busy.contains(expense.uuid);
    final quantity = expense.details['quantity']?.toString();
    final unitPrice =
        double.tryParse(expense.details['unitPrice']?.toString() ?? '');
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_name(expense, categoryNames, subcategoryNames),
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const Divider(height: 24),
          _InfoRow('Due date', expense.expenseDate),
          if (quantity != null && quantity.isNotEmpty)
            _InfoRow(
                'Quantity',
                unitPrice == null
                    ? quantity
                    : '$quantity × ${CurrencyFormatters.format(unitPrice)}'),
          Row(children: [
            Expanded(
              child: _InfoRow('Total', CurrencyFormatters.format(expense.amount),
                  bold: true),
            ),
            IconButton(
              tooltip: 'Edit rate / amount',
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: busy ? null : () => _editAmount(expense),
            ),
          ]),
          SwitchListTile.adaptive(
            contentPadding: EdgeInsets.zero,
            title: const Text('Repeat again'),
            subtitle: Text(repeating
                ? 'Create the next scheduled expense'
                : 'Recurring schedule is stopped'),
            value: repeating,
            onChanged: busy ? null : (value) => _setRepeat(expense, value),
          ),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: busy ? null : () => _review(expense, false),
                icon: const Icon(Icons.close),
                label: const Text('Skip this time'),
                style: OutlinedButton.styleFrom(
                    foregroundColor: Colors.red,
                    minimumSize: const Size(0, 48)),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: busy ? null : () => _review(expense, true),
                icon: const Icon(Icons.check),
                label: const Text('Approve'),
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool bold;
  const _InfoRow(this.label, this.value, {this.bold = false});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(children: [
          Expanded(child: Text(label)),
          Text(value,
              style: TextStyle(
                  fontWeight: bold ? FontWeight.bold : FontWeight.w500,
                  fontSize: bold ? 16 : 14)),
        ]),
      );
}

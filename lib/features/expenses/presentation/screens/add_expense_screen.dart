import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:myexpence/core/theme/app_theme.dart';
import 'package:myexpence/core/utils/date_formatters.dart';
import 'package:myexpence/core/widgets/draggable_floating_action_button.dart';
import 'package:myexpence/features/ads/presentation/providers/ad_providers.dart';
import 'package:myexpence/features/categories/domain/models/category.dart';
import 'package:myexpence/features/categories/presentation/providers/category_providers.dart';
import 'package:myexpence/features/expenses/domain/models/expense.dart';
import 'package:myexpence/features/expenses/domain/models/expense_classification.dart';
import 'package:myexpence/features/expenses/domain/models/expense_allocation.dart';
import 'package:myexpence/core/providers/core_providers.dart';
import 'package:myexpence/core/utils/currency_formatters.dart';
import 'package:myexpence/features/expenses/presentation/providers/expense_providers.dart';
import 'package:myexpence/features/people/domain/models/person.dart';
import 'package:myexpence/features/people/presentation/providers/people_providers.dart';
import 'package:uuid/uuid.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:myexpence/features/receipts/domain/models/receipt.dart';
import 'package:myexpence/core/utils/math_evaluator.dart';
import 'package:myexpence/features/document_scanner/presentation/widgets/voice_expense_sheet.dart';
import 'package:myexpence/features/expenses/presentation/widgets/expense_voice_note_widget.dart';
import 'package:myexpence/features/expenses/presentation/widgets/multi_item_picker_sheet.dart';
import 'package:myexpence/features/settings/presentation/providers/settings_providers.dart';

class AddExpenseScreen extends ConsumerStatefulWidget {
  final Expense? expenseToEdit;
  final bool returnDraftOnly;

  const AddExpenseScreen({
    super.key,
    this.expenseToEdit,
    this.returnDraftOnly = false,
  });

  @override
  ConsumerState<AddExpenseScreen> createState() => _AddExpenseScreenState();
}

class _AddExpenseScreenState extends ConsumerState<AddExpenseScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _merchantController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _notesController = TextEditingController();
  String? _pendingReceiptPath;
  bool _removeReceipt = false;

  late final String _expenseUuid;
  String? _voiceNotePath;
  String? _voiceNoteBase64;
  int? _voiceDurationSeconds;

  DateTime _selectedDate = DateTime.now();
  TimeOfDay? _selectedTime;
  Category? _selectedCategory;
  Subcategory? _selectedSubcategory;
  PaymentMethod _paymentMethod = PaymentMethod.cash;

  bool _initializedEditFields = false;

  /// Items picked from the grocery multi-item popup. Each one is saved as a
  /// separate expense under its own subcategory.
  List<MultiItemLine> _multiItems = [];

  bool get _isMultiItemMode => _multiItems.isNotEmpty;

  double get _multiItemsTotal =>
      _multiItems.fold(0.0, (sum, i) => sum + i.amount);

  @override
  void initState() {
    super.initState();
    _expenseUuid = widget.expenseToEdit?.uuid ?? const Uuid().v4();
    if (widget.expenseToEdit != null) {
      final e = widget.expenseToEdit!;
      _amountController.text = e.amount.toString();
      _merchantController.text = e.merchant ?? '';
      _descriptionController.text = e.description ?? '';
      _notesController.text = e.notes ?? '';
      _paymentMethod = e.paymentMethod;
      _voiceNotePath = e.voiceNotePath;
      _voiceNoteBase64 = e.voiceNoteBase64;
      _voiceDurationSeconds = e.voiceDurationSeconds;
      try {
        _selectedDate = DateFormatters.parseDateIso(e.expenseDate);
      } catch (_) {}
      if (e.expenseTime != null && e.expenseTime!.contains(':')) {
        final parts = e.expenseTime!.split(':');
        _selectedTime = TimeOfDay(
          hour: int.tryParse(parts[0]) ?? 0,
          minute: int.tryParse(parts[1]) ?? 0,
        );
      }
    }
  }

  void _initEditCategoryAndPerson(
      List<Category> categories, List<Person> people) {
    if (_initializedEditFields || widget.expenseToEdit == null) return;
    _initializedEditFields = true;

    final e = widget.expenseToEdit!;
    final catIndex = categories.indexWhere((c) => c.id == e.categoryId);
    if (catIndex != -1) {
      _selectedCategory = categories[catIndex];
      if (e.subcategoryId != null) {
        final subIndex = _selectedCategory!.subcategories
            .indexWhere((s) => s.id == e.subcategoryId);
        if (subIndex != -1) {
          _selectedSubcategory = _selectedCategory!.subcategories[subIndex];
        }
      }
    }

    String? personName;
    if (e.personId != null) {
      final pIndex = people.indexWhere((p) => p.uuid == e.personId);
      if (pIndex != -1) {
        personName = people[pIndex].name;
      }
    }

    // If editing an existing expense under a category that has subcategories,
    // populate _multiItems with the current expense line so the multi-subcategory
    // breakdown is shown and editable.
    if (_multiItems.isEmpty &&
        _selectedCategory != null &&
        _selectedCategory!.subcategories.isNotEmpty) {
      String subName = _selectedSubcategory?.name ?? '';
      if (subName.isEmpty &&
          e.description != null &&
          e.description!.isNotEmpty) {
        subName = e.description!;
      }
      if (subName.isEmpty) {
        subName = _selectedCategory!.name;
      }
      _multiItems = [
        MultiItemLine(
          name: subName,
          subcategoryId: e.subcategoryId,
          amount: e.amount,
          quantity: e.details['quantity']?.toString(),
          unitPrice: double.tryParse(e.details['unitPrice']?.toString() ?? ''),
          details: Map<String, dynamic>.from(e.details),
          classification: e.classification,
          personId: e.personId,
          personName: personName,
          allocations: e.allocations,
        ),
      ];
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _onCategoryChanged(Category? cat) {
    setState(() {
      _selectedCategory = cat;
      _selectedSubcategory = null;
      _multiItems = [];
    });
    // For any category with subcategories: open the multi-item popup automatically (new expenses only)
    if (widget.expenseToEdit == null &&
        cat != null &&
        cat.subcategories.isNotEmpty) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _openMultiItemPicker());
    }
  }

  Future<void> _openMultiItemPicker() async {
    final cat = _selectedCategory;
    if (cat == null || !mounted) return;
    final evalAmt = MathEvaluator.tryEvaluate(_amountController.text.trim());
    if (evalAmt != null && evalAmt > 0) {
      _amountController.text = MathEvaluator.format(evalAmt);
    }
    final currentAmount = double.tryParse(_amountController.text.trim());
    final result = await showMultiItemPickerSheet(
      context,
      category: cat,
      initial: _multiItems,
      targetTotal:
          currentAmount != null && currentAmount > 0 ? currentAmount : null,
    );
    if (result == null || !mounted) return;
    setState(() {
      _multiItems = result.items;
      if (result.items.isNotEmpty) {
        _selectedSubcategory = null;
        final t = _multiItemsTotal;
        _amountController.text = t == t.roundToDouble()
            ? t.toStringAsFixed(0)
            : t.toStringAsFixed(2);
      } else if (result.targetTotal != null && result.targetTotal! > 0) {
        final t = result.targetTotal!;
        _amountController.text = t == t.roundToDouble()
            ? t.toStringAsFixed(0)
            : t.toStringAsFixed(2);
      }
    });
  }

  Future<void> _confirmDeleteExpense() async {
    if (widget.expenseToEdit == null) return;
    final sym = CurrencyFormatters.defaultCurrency;
    final amtStr = _amountController.text.trim();
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Delete Expense'),
          ],
        ),
        content: Text(
          'Are you sure you want to delete this expense of $sym $amtStr? This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      await ref
          .read(expenseNotifierProvider.notifier)
          .deleteExpense(widget.expenseToEdit!.uuid);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Expense deleted successfully'),
            backgroundColor: Colors.red,
            duration: Duration(seconds: 2),
          ),
        );
        ref.read(adNotifierProvider.notifier).recordNavigation(context);
        context.pop();
      }
    }
  }

  void _pressAmountKey(String char) {
    final text = _amountController.text;
    if (char == '=') {
      final evaluated = MathEvaluator.tryEvaluate(text);
      if (evaluated != null && evaluated > 0) {
        setState(() {
          _amountController.text = MathEvaluator.format(evaluated);
        });
      }
      return;
    }

    if (char == 'delete') {
      if (text.isEmpty) return;
      _amountController.text = text.substring(0, text.length - 1);
    } else if (char == '+' || char == '-') {
      if (text.isEmpty) return;
      if (text.endsWith('+') || text.endsWith('-')) {
        _amountController.text = '${text.substring(0, text.length - 1)}$char';
      } else if (!text.endsWith('.')) {
        _amountController.text = '$text$char';
      }
    } else if (char == '.') {
      final currentNumber = text.split(RegExp(r'[+-]')).last;
      if (currentNumber.contains('.')) return;
      _amountController.text = '$text${currentNumber.isEmpty ? '0' : ''}.';
    } else {
      _amountController.text = '$text$char';
    }
    _amountController.selection =
        TextSelection.collapsed(offset: _amountController.text.length);
    setState(() {});
  }

  String? _getAmountHelperText() {
    if (_isMultiItemMode) return null;
    final text = _amountController.text.trim();
    if (MathEvaluator.hasOperator(text)) {
      final eval = MathEvaluator.tryEvaluate(text);
      if (eval != null) {
        return '= ${CurrencyFormatters.defaultCurrency} ${MathEvaluator.format(eval)}';
      }
    }
    return null;
  }

  void _showAmountKeypad() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ValueListenableBuilder<TextEditingValue>(
                valueListenable: _amountController,
                builder: (context, value, _) => Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    '${CurrencyFormatters.defaultCurrency} ${value.text.isEmpty ? '0' : value.text}',
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              for (final row in const [
                ['7', '8', '9', 'delete'],
                ['4', '5', '6', '+'],
                ['1', '2', '3', '-'],
                ['.', '0', '=', 'Done'],
              ])
                Row(
                  children: [
                    for (final key in row)
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(3),
                          child: OutlinedButton(
                            onPressed: () {
                              if (key == 'Done') {
                                _pressAmountKey('=');
                                Navigator.pop(sheetContext);
                              } else {
                                _pressAmountKey(key);
                              }
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              child: key == 'delete'
                                  ? const Icon(Icons.backspace_outlined)
                                  : Text(key,
                                      style: const TextStyle(fontSize: 22)),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Returns the subcategory id for [line], creating a new subcategory under
  /// the selected category when the item doesn't exist yet.
  Future<String> _ensureSubcategoryId(MultiItemLine line) async {
    final cat = _selectedCategory!;
    if (line.subcategoryId != null) return line.subcategoryId!;
    final existing = [...cat.subcategories, ..._createdSubs]
        .where((s) =>
            s.name.trim().toLowerCase() == line.name.trim().toLowerCase())
        .firstOrNull;
    if (existing != null) return existing.id;

    final maxSort = [...cat.subcategories, ..._createdSubs]
        .fold<int>(0, (m, s) => s.sortOrder > m ? s.sortOrder : m);
    final sub = Subcategory(
      id: 'sub_custom_${const Uuid().v4()}',
      categoryId: cat.id,
      name: line.name.trim(),
      defaultClassification: cat.defaultClassification,
      sortOrder: maxSort + 1,
    );
    await ref.read(categoryRepositoryProvider).addSubcategory(sub);
    _createdSubs.add(sub);
    return sub.id;
  }

  /// Subcategories auto-created during the current multi-item save.
  final List<Subcategory> _createdSubs = [];

  Future<void> _pickReceipt() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
    );
    if (!mounted || result == null || result.files.single.path == null) return;
    setState(() {
      _pendingReceiptPath = result.files.single.path;
      _removeReceipt = false;
    });
  }

  Future<String?> _savePendingReceipt(String dateIso, String nowStr) async {
    final sourcePath = _pendingReceiptPath;
    if (sourcePath == null) {
      return _removeReceipt ? null : widget.expenseToEdit?.receiptId;
    }
    final directory = Directory(path.join(
      (await getApplicationDocumentsDirectory()).path,
      'receipts',
    ));
    await directory.create(recursive: true);
    final uuid = const Uuid().v4();
    final destination = path.join(
      directory.path,
      '$uuid${path.extension(sourcePath).toLowerCase()}',
    );
    await File(sourcePath).copy(destination);
    final saved = await ref.read(receiptRepositoryProvider).saveReceipt(Receipt(
          uuid: uuid,
          imagePath: destination,
          scanDate: dateIso,
          createdAt: nowStr,
        ));
    return saved.uuid;
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedCategory == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a category')),
      );
      return;
    }

    final evalAmt = MathEvaluator.tryEvaluate(_amountController.text.trim());
    if (evalAmt != null && evalAmt > 0) {
      _amountController.text = MathEvaluator.format(evalAmt);
    }
    final amount = double.tryParse(_amountController.text) ?? 0.0;
    final isEdit = widget.expenseToEdit != null;
    final nowStr = DateTime.now().toIso8601String();
    final dateIso = DateFormatters.formatDateIso(_selectedDate);
    final timeStr = _selectedTime != null
        ? '${_selectedTime!.hour.toString().padLeft(2, '0')}:${_selectedTime!.minute.toString().padLeft(2, '0')}'
        : null;

    String? receiptId;
    try {
      receiptId = await _savePendingReceipt(dateIso, nowStr);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not attach receipt: $error')),
        );
      }
      return;
    }
    if (!mounted) return;

    if (_isMultiItemMode) {
      final diff = (amount - _multiItemsTotal).abs();
      if (diff > 0.01) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Total amount above (Rs ${amount.toStringAsFixed(0)}) must match the sum of subcategories (Rs ${_multiItemsTotal.toStringAsFixed(0)}).',
            ),
            backgroundColor: Colors.red[800],
          ),
        );
        return;
      }
      await _saveMultiItems(dateIso, timeStr, nowStr, receiptId);
      return;
    }

    final expense = Expense(
      id: widget.expenseToEdit?.id,
      uuid: _expenseUuid,
      amount: amount,
      categoryId: _selectedCategory!.id,
      subcategoryId: _selectedSubcategory?.id,
      personId: null,
      classification: widget.expenseToEdit?.classification ??
          _selectedCategory?.defaultClassification ??
          ExpenseClassification.required,
      expenseDate: dateIso,
      expenseTime: timeStr,
      createdAt: isEdit ? widget.expenseToEdit!.createdAt : nowStr,
      updatedAt: nowStr,
      merchant: _merchantController.text.trim().isNotEmpty
          ? _merchantController.text.trim()
          : null,
      description: _descriptionController.text.trim().isNotEmpty
          ? _descriptionController.text.trim()
          : null,
      paymentMethod: _paymentMethod,
      notes: _notesController.text.trim().isNotEmpty
          ? _notesController.text.trim()
          : null,
      receiptId: receiptId,
      status: isEdit ? widget.expenseToEdit!.status : ExpenseStatus.paid,
      currency: CurrencyFormatters.defaultCurrency,
      allocations: const [],
      details: widget.expenseToEdit?.details ?? const {},
      voiceNotePath: _voiceNotePath,
      voiceNoteBase64: _voiceNoteBase64,
      voiceDurationSeconds: _voiceDurationSeconds,
    );

    if (widget.returnDraftOnly) {
      if (mounted) {
        Navigator.of(context).pop(expense);
      }
      return;
    }

    if (isEdit) {
      await ref.read(expenseNotifierProvider.notifier).updateExpense(expense);
    } else {
      await ref.read(expenseNotifierProvider.notifier).addExpense(expense);
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(isEdit
                ? 'Expense updated successfully!'
                : 'Expense added successfully!')),
      );
      ref.read(adNotifierProvider.notifier).recordNavigation(context);
      context.pop();
    }
  }

  /// Saves every selected grocery item as its own expense row (own
  /// subcategory, own amount). Shared fields (date, payment, notes)
  /// are copied to each row; the voice note is attached to the first row.
  Future<void> _saveMultiItems(
    String dateIso,
    String? timeStr,
    String nowStr,
    String? receiptId,
  ) async {
    final notifier = ref.read(expenseNotifierProvider.notifier);
    final merchant = _merchantController.text.trim();
    final notes = _notesController.text.trim();
    final isEdit = widget.expenseToEdit != null;
    var first = true;

    for (final item in _multiItems) {
      final subId = await _ensureSubcategoryId(item);
      final List<ExpenseAllocation> itemAllocations =
          item.allocations.isNotEmpty
              ? item.allocations
              : item.personId != null
                  ? [
                      ExpenseAllocation(
                        personId: item.personId!,
                        personName: item.personName ?? 'Member',
                        percentage: 100,
                        amount: item.amount,
                      )
                    ]
                  : const [];

      final String? assignedPersonId =
          itemAllocations.length == 1 ? itemAllocations.first.personId : null;

      final expense = Expense(
        uuid: first && isEdit
            ? widget.expenseToEdit!.uuid
            : (first ? _expenseUuid : const Uuid().v4()),
        amount: item.amount,
        categoryId: _selectedCategory!.id,
        subcategoryId: subId,
        personId: assignedPersonId,
        classification: item.classification,
        expenseDate: dateIso,
        expenseTime: timeStr,
        createdAt: first && isEdit ? widget.expenseToEdit!.createdAt : nowStr,
        updatedAt: nowStr,
        merchant: merchant.isNotEmpty ? merchant : null,
        description: item.displayName,
        details: item.details,
        paymentMethod: _paymentMethod,
        currency: CurrencyFormatters.defaultCurrency,
        notes: notes.isNotEmpty ? notes : null,
        receiptId: receiptId,
        status:
            first && isEdit ? widget.expenseToEdit!.status : ExpenseStatus.paid,
        allocations: itemAllocations,
        voiceNotePath: first ? _voiceNotePath : null,
        voiceNoteBase64: first ? _voiceNoteBase64 : null,
        voiceDurationSeconds: first ? _voiceDurationSeconds : null,
      );

      if (first && isEdit) {
        await notifier.updateExpense(expense);
      } else {
        await notifier.addExpense(expense);
      }

      if (item.isRecurring) {
        await ref.read(recurringExpenseServiceProvider).saveSchedule(
              template: expense,
              frequency: item.recurrenceFrequency,
              intervalDays: item.intervalDays,
              existingScheduleId: first && isEdit
                  ? widget.expenseToEdit?.recurringOccurrenceId
                      ?.split(':')
                      .first
                  : null,
            );
      }
      first = false;
    }

    if (!mounted) return;
    final container = ProviderScope.containerOf(context, listen: false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          isEdit
              ? (_multiItems.length > 1
                  ? 'Updated expense and created ${_multiItems.length - 1} additional items!'
                  : 'Expense updated successfully!')
              : '${_multiItems.length} items saved as separate expenses!',
        ),
      ),
    );
    ref.read(adNotifierProvider.notifier).recordNavigation(context);
    context.pop();
    // Refresh categories (new custom subcategories) after leaving this screen
    if (_createdSubs.isNotEmpty) container.invalidate(categoriesListProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(currencyNotifierProvider);
    final categoriesAsync = ref.watch(categoriesListProvider);
    final peopleAsync = ref.watch(peopleListProvider);

    _initEditCategoryAndPerson(
      categoriesAsync.valueOrNull ?? [],
      peopleAsync.valueOrNull ?? [],
    );

    final bool hasSubcategories = _selectedCategory != null &&
        _selectedCategory!.subcategories.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title:
            Text(widget.expenseToEdit != null ? 'Edit Expense' : 'Add Expense'),
        actions: [
          IconButton(
            icon: const Icon(Icons.mic_rounded),
            tooltip: 'Voice to Expense (10s)',
            onPressed: () => showVoiceExpenseSheet(context),
          ),
          IconButton(
            icon: const Icon(Icons.receipt_long),
            tooltip: 'Share / Attach Receipt Slip',
            onPressed: () => context.push('/share-receipt'),
          ),
          if (widget.expenseToEdit != null)
            IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              tooltip: 'Delete Expense',
              onPressed: _confirmDeleteExpense,
            ),
        ],
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.only(
                left: 16.0, right: 16.0, top: 16.0, bottom: 90.0),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 1. Amount Field
                  TextFormField(
                    controller: _amountController,
                    readOnly: true,
                    showCursor: false,
                    onTap: _isMultiItemMode ? null : _showAmountKeypad,
                    style: const TextStyle(
                        fontSize: 28, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      labelText: _isMultiItemMode
                          ? 'Total of ${_multiItems.length} items'
                          : 'Amount *',
                      prefixText: '${CurrencyFormatters.defaultCurrency} ',
                      prefixStyle: const TextStyle(
                          fontSize: 28, fontWeight: FontWeight.bold),
                      border: const OutlineInputBorder(),
                      helperText: _getAmountHelperText(),
                      helperStyle: const TextStyle(
                          color: Colors.green, fontWeight: FontWeight.bold),
                    ),
                    onChanged: (_) => setState(() {}),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Enter amount';
                      }
                      final amt = MathEvaluator.tryEvaluate(val);
                      if (amt == null || amt <= 0) {
                        return 'Enter valid positive amount (e.g. 500 or 800+100)';
                      }
                      if (_isMultiItemMode) {
                        final diff = (amt - _multiItemsTotal).abs();
                        if (diff > 0.01) {
                          return 'Amount must match subcategories total (${CurrencyFormatters.defaultCurrency} ${_multiItemsTotal.toStringAsFixed(0)})';
                        }
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 20),

                  // 2. Quick Date Buttons (TODAY, YESTERDAY, SELECT DATE)
                  const Text('Transaction Date *',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 8),
                            minimumSize: const Size(0, 38),
                            backgroundColor:
                                DateFormatters.formatDateIso(_selectedDate) ==
                                        DateFormatters.todayIso()
                                    ? AppTheme.primaryColor.withOpacity(0.15)
                                    : null,
                          ),
                          onPressed: () {
                            setState(() => _selectedDate = DateTime.now());
                          },
                          child: const Text('TODAY',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 8),
                            minimumSize: const Size(0, 38),
                            backgroundColor:
                                DateFormatters.formatDateIso(_selectedDate) ==
                                        DateFormatters.yesterdayIso()
                                    ? AppTheme.primaryColor.withOpacity(0.15)
                                    : null,
                          ),
                          onPressed: () {
                            setState(() => _selectedDate = DateTime.now()
                                .subtract(const Duration(days: 1)));
                          },
                          child: const Text('YESTERDAY',
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12)),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 8),
                            minimumSize: const Size(0, 38),
                          ),
                          icon: const Icon(Icons.calendar_today, size: 14),
                          label: Text(
                            DateFormatters.formatDateShort(_selectedDate),
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12),
                          ),
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _selectedDate,
                              firstDate: DateTime(2020),
                              lastDate:
                                  DateTime.now().add(const Duration(days: 365)),
                            );
                            if (picked != null) {
                              setState(() => _selectedDate = picked);
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),

                  // 3. Category & Subcategory Selection
                  categoriesAsync.when(
                    loading: () => const CircularProgressIndicator(),
                    error: (e, _) => Text('Error loading categories: $e'),
                    data: (categories) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          DropdownButtonFormField<Category>(
                            value: _selectedCategory,
                            decoration: const InputDecoration(
                              labelText: 'Category *',
                              border: OutlineInputBorder(),
                            ),
                            items: categories.map((cat) {
                              return DropdownMenuItem<Category>(
                                value: cat,
                                child: Text(cat.name),
                              );
                            }).toList(),
                            onChanged: _onCategoryChanged,
                          ),
                          if (hasSubcategories) ...[
                            const SizedBox(height: 12),
                            _buildMultiItemSection(),
                          ],
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),

                  // Payment Method
                  DropdownButtonFormField<PaymentMethod>(
                    value: _paymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment Method',
                      border: OutlineInputBorder(),
                    ),
                    items: PaymentMethod.values.map((method) {
                      return DropdownMenuItem<PaymentMethod>(
                        value: method,
                        child: Text(method.label),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) setState(() => _paymentMethod = val);
                    },
                  ),
                  const SizedBox(height: 16),

                  // 7. Merchant & Description
                  TextFormField(
                    controller: _merchantController,
                    decoration: const InputDecoration(
                      labelText: 'Merchant / Store / Payee',
                      border: OutlineInputBorder(),
                      hintText: 'e.g. Metro Cash & Carry, Shell, ABC School',
                    ),
                  ),
                  const SizedBox(height: 16),

                  TextFormField(
                    controller: _notesController,
                    decoration: const InputDecoration(
                      labelText: 'Notes / Description',
                      border: OutlineInputBorder(),
                      hintText: 'e.g. Exam fee payment for 1st term',
                    ),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _pickReceipt,
                          icon: const Icon(Icons.attach_file),
                          label: Text(_pendingReceiptPath != null
                              ? path.basename(_pendingReceiptPath!)
                              : widget.expenseToEdit?.receiptId != null &&
                                      !_removeReceipt
                                  ? 'Receipt attached - replace'
                                  : 'Attach receipt (optional)'),
                        ),
                      ),
                      if (_pendingReceiptPath != null ||
                          (widget.expenseToEdit?.receiptId != null &&
                              !_removeReceipt))
                        IconButton(
                          tooltip: 'Remove receipt',
                          onPressed: () => setState(() {
                            _pendingReceiptPath = null;
                            _removeReceipt = true;
                          }),
                          icon: const Icon(Icons.close),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // 8. Voice Note
                  ExpenseVoiceNoteWidget(
                    expenseUuid: _expenseUuid,
                    initialVoiceNotePath: _voiceNotePath,
                    initialVoiceNoteBase64: _voiceNoteBase64,
                    initialDurationSeconds: _voiceDurationSeconds,
                    onVoiceNoteChanged: (
                        {localPath, base64Data, durationSeconds}) {
                      setState(() {
                        _voiceNotePath = localPath;
                        _voiceNoteBase64 = base64Data;
                        _voiceDurationSeconds = durationSeconds;
                      });
                    },
                  ),
                  if (widget.expenseToEdit != null) ...[
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.delete_outline),
                        label: const Text('Delete Expense',
                            style: TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: _confirmDeleteExpense,
                      ),
                    ),
                  ],
                  const SizedBox(height: 28),
                ],
              ),
            ),
          ),
          DraggableSaveButton(
            onPressed: _submitForm,
            label: widget.expenseToEdit != null
                ? 'Update Expense'
                : 'Save Expense',
            icon: Icons.check_circle,
            initialBottom: 24,
            initialRight: 16,
          ),
        ],
      ),
    );
  }

  Widget _buildMultiItemSection() {
    String fmt(double v) =>
        v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.green.withValues(alpha: 0.06),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.withValues(alpha: 0.4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.playlist_add_check,
                  color: Colors.green, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _multiItems.isEmpty
                      ? 'Select multiple ${_selectedCategory?.name ?? "sub-items"}'
                      : '${_multiItems.length} items (saved separately)',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              TextButton.icon(
                onPressed: _openMultiItemPicker,
                icon: Icon(_multiItems.isEmpty ? Icons.add : Icons.edit,
                    size: 18),
                label: Text(_multiItems.isEmpty ? 'Select' : 'Edit'),
              ),
            ],
          ),
          if (_multiItems.isEmpty)
            Text(
              'Select multiple items above, or pick a single subcategory below.',
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
          ..._multiItems.map((item) => Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _openMultiItemPicker,
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                    child: Row(
                      children: [
                        const Icon(Icons.check_circle,
                            size: 16, color: Colors.green),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w500)),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: _getClassificationColor(
                                              item.classification)
                                          .withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      item.classification.label,
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: _getClassificationColor(
                                            item.classification),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Text(
                            '${CurrencyFormatters.defaultCurrency} ${fmt(item.amount)}',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close, size: 16),
                          tooltip: 'Remove',
                          onPressed: () => setState(() {
                            _multiItems = [..._multiItems]..remove(item);
                            _amountController.text = _multiItems.isEmpty
                                ? ''
                                : fmt(_multiItemsTotal);
                          }),
                        ),
                      ],
                    ),
                  ),
                ),
              )),
          if (_multiItems.isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Subcategories Total:',
                      style:
                          TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  Text(
                      '${CurrencyFormatters.defaultCurrency} ${fmt(_multiItemsTotal)}',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                          color: Colors.green)),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Color _getClassificationColor(ExpenseClassification classification) {
    switch (classification) {
      case ExpenseClassification.urgent:
        return AppTheme.urgentColor;
      case ExpenseClassification.required:
        return AppTheme.requiredColor;
      case ExpenseClassification.optional:
        return AppTheme.optionalColor;
      case ExpenseClassification.lost:
        return AppTheme.lostColor;
    }
  }
}

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:myexpence/features/sms_parser/domain/services/sms_parser_service.dart';
import 'package:myexpence/features/sms_parser/presentation/widgets/voice_expense_input_button.dart';

/// Screen for reviewing, editing, approving, or rejecting parsed shared data
/// (SMS text, OCR image text, or voice input) before saving to the expense book.
class SharedExpenseApprovalScreen extends StatefulWidget {
  final SmsParseResult initialResult;
  final String? sourceLabel;
  final ValueChanged<SmsParseResult>? onApprove;
  final VoidCallback? onReject;

  const SharedExpenseApprovalScreen({
    super.key,
    required this.initialResult,
    this.sourceLabel,
    this.onApprove,
    this.onReject,
  });

  @override
  State<SharedExpenseApprovalScreen> createState() =>
      _SharedExpenseApprovalScreenState();
}

class _SharedExpenseApprovalScreenState
    extends State<SharedExpenseApprovalScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _amountController;
  late TextEditingController _merchantController;
  late TextEditingController _categoryController;
  late DateTime _selectedDate;
  late SmsParseResult _currentResult;
  bool _isFromVoice = false;

  @override
  void initState() {
    super.initState();
    _currentResult = widget.initialResult;
    _amountController = TextEditingController(
      text: _currentResult.amount > 0
          ? _currentResult.amount.toStringAsFixed(2)
          : '',
    );
    _merchantController = TextEditingController(
      text: _currentResult.merchant ?? '',
    );
    _categoryController = TextEditingController(
      text: _currentResult.suggestedCategoryId,
    );
    _selectedDate = _currentResult.detectedDate;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _merchantController.dispose();
    _categoryController.dispose();
    super.dispose();
  }

  void _applyParsedResult(SmsParseResult result, {bool fromVoice = false}) {
    setState(() {
      _currentResult = result;
      _isFromVoice = fromVoice;
      if (result.amount > 0) {
        _amountController.text = result.amount.toStringAsFixed(2);
      }
      if (result.merchant != null && result.merchant!.isNotEmpty) {
        _merchantController.text = result.merchant!;
      }
      _categoryController.text = result.suggestedCategoryId;
      _selectedDate = result.detectedDate;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  void _handleReject() {
    if (widget.onReject != null) {
      widget.onReject!();
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(false);
    }
  }

  void _handleApprove() {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final parsedAmount = double.tryParse(_amountController.text.trim()) ?? 0;
    final approvedResult = SmsParseResult(
      amount: parsedAmount,
      merchant: _merchantController.text.trim().isEmpty
          ? null
          : _merchantController.text.trim(),
      suggestedCategoryId: _categoryController.text.trim().isEmpty
          ? _currentResult.suggestedCategoryId
          : _categoryController.text.trim(),
      classification: _currentResult.classification,
      detectedDate: _selectedDate,
      rawSms: _currentResult.rawSms,
      sender: _currentResult.sender,
      isKnownSender: _currentResult.isKnownSender,
      senderValidationMessage: _currentResult.senderValidationMessage,
    );

    if (widget.onApprove != null) {
      widget.onApprove!(approvedResult);
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop(approvedResult);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dateText = DateFormat('dd MMM yyyy').format(_selectedDate);
    final validationMsg = _currentResult.senderValidationMessage;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.sourceLabel ?? 'Review Shared Expense'),
        actions: [
          VoiceExpenseInputButton(
            onParsed: (result) {
              _applyParsedResult(result, fromVoice: true);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Voice input parsed. Please review and approve.'),
                ),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (validationMsg != null && validationMsg.isNotEmpty) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _currentResult.isKnownSender
                        ? Colors.green.withValues(alpha: 0.12)
                        : Colors.orange.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: _currentResult.isKnownSender
                          ? Colors.green
                          : Colors.orange,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _currentResult.isKnownSender
                            ? Icons.verified_user
                            : Icons.warning_amber_rounded,
                        color: _currentResult.isKnownSender
                            ? Colors.green
                            : Colors.orange,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          validationMsg,
                          style: theme.textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              TextFormField(
                controller: _amountController,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Amount',
                  prefixIcon: Icon(Icons.payments_outlined),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final amount = double.tryParse(value?.trim() ?? '');
                  if (amount == null || amount <= 0) {
                    return 'Enter a valid amount greater than 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _merchantController,
                decoration: const InputDecoration(
                  labelText: 'Merchant / Description',
                  prefixIcon: Icon(Icons.storefront_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _categoryController,
                decoration: const InputDecoration(
                  labelText: 'Category ID',
                  prefixIcon: Icon(Icons.category_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              InkWell(
                onTap: _pickDate,
                borderRadius: BorderRadius.circular(8),
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Date',
                    prefixIcon: Icon(Icons.calendar_today_outlined),
                    border: OutlineInputBorder(),
                  ),
                  child: Text(dateText),
                ),
              ),
              const SizedBox(height: 16),
              if (_currentResult.rawSms.trim().isNotEmpty)
                ExpansionTile(
                  key: ValueKey('raw_text_$_isFromVoice'),
                  initiallyExpanded: _isFromVoice,
                  tilePadding: EdgeInsets.zero,
                  title: Text(
                    _isFromVoice
                        ? 'Voice Note (Transcript)'
                        : 'Original Shared Text',
                  ),
                  subtitle: _isFromVoice
                      ? const Text('Verify the app parsed your voice correctly')
                      : null,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: SelectableText(
                        _currentResult.rawSms,
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _handleReject,
                      icon: const Icon(Icons.close, color: Colors.red),
                      label: const Text(
                        'Reject',
                        style: TextStyle(color: Colors.red),
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: Colors.red),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: _handleApprove,
                      icon: const Icon(Icons.check),
                      label: const Text('Approve & Save'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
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
}

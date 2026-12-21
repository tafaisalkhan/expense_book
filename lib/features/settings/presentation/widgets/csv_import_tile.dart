import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:myexpence/core/theme/app_theme.dart';
import 'package:myexpence/features/categories/presentation/providers/category_providers.dart';
import 'package:myexpence/features/dashboard/presentation/providers/dashboard_providers.dart';
import 'package:myexpence/features/expenses/domain/models/expense.dart';
import 'package:myexpence/features/expenses/domain/models/expense_classification.dart';
import 'package:myexpence/features/expenses/presentation/providers/expense_providers.dart';
import 'package:myexpence/features/people/presentation/providers/people_providers.dart';

class CsvImportTile extends ConsumerWidget {
  const CsvImportTile({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        leading: const Icon(Icons.upload_file, color: AppTheme.primaryColor),
        title: const Text(
          'Import Expenses (CSV)',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: const Text('Upload a CSV file to populate previous expenses'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => const CsvImportScreen(),
          ),
        ),
      ),
    );
  }
}

class CsvImportScreen extends ConsumerWidget {
  const CsvImportScreen({super.key});

  static const String _sampleCsv =
      'Date,Category,Subcategory,FamilyMember,Merchant,Description,Amount,Classification\n'
      '2026-12-01,House,Rent,Self,Landlord,Monthly house rent,35000.00,required\n'
      '2026-12-02,Groceries,Vegetables,Spouse,Metro,Weekly fresh produce,4200.00,required\n'
      '2026-12-03,Food,Dining Out,Self,Pizza Hut,Family dinner,3100.00,optional\n'
      '2026-12-04,Utilities,Electricity,Self,LESCO,Monthly electricity bill,8900.00,urgent\n'
      '2026-12-05,Car,Fuel,Self,PSO,Petrol refill,5500.00,required\n'
      '2026-12-06,Health,Medicine,Parents,Pharmacy,Monthly medicines,2800.00,urgent\n'
      '2026-12-07,Education,Books,Kids,Bookshop,School notebooks,1650.00,required\n'
      '2026-12-08,Clothing,Shoes,Kids,Bata,School shoes,3400.00,optional\n'
      '2026-12-09,Entertainment,Movies,Spouse,Cinema,Weekend movie tickets,2200.00,optional\n'
      '2026-12-10,Other,Misc,Self,Parking,Lost parking receipt,300.00,lost';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(title: const Text('Import Expenses (CSV)')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Required CSV Format',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              'Prepare your .csv file with these 8 columns in order:\n'
              '• Date: YYYY-MM-DD\n'
              '• Classification: urgent, required, optional, or lost',
              style: TextStyle(fontSize: 13, color: Colors.grey[700]),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest
                      .withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Theme.of(context).dividerColor),
                ),
                child: const SingleChildScrollView(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SelectableText(
                      _sampleCsv,
                      style: TextStyle(fontFamily: 'monospace', fontSize: 11.5),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.copy, size: 18),
                    label: const Text('Copy Sample'),
                    onPressed: () {
                      Clipboard.setData(const ClipboardData(text: _sampleCsv));
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Sample CSV copied to clipboard.')),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.folder_open, size: 18),
                    label: const Text('Choose CSV File'),
                    onPressed: () => _pickAndImportCsv(context, ref),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickAndImportCsv(BuildContext context, WidgetRef ref) async {
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv'],
      );
      if (result == null || result.files.single.path == null) return;

      final file = File(result.files.single.path!);
      final lines = await file.readAsLines();
      if (lines.length <= 1) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('CSV file is empty or has no data rows.')),
          );
        }
        return;
      }

      final categories = ref.read(categoriesListProvider).valueOrNull ?? [];
      final catByName = {
        for (final c in categories) c.name.toLowerCase(): c.id,
      };
      final people = ref.read(peopleListProvider).valueOrNull ?? [];
      final personByName = {
        for (final p in people)
          if (p.id != null) p.name.toLowerCase(): p.id.toString(),
      };
      final existingExpenses = ref.read(allExpensesProvider).valueOrNull ?? [];
      final existingKeys = <String>{
        for (final e in existingExpenses)
          '${e.expenseDate}|${e.categoryId}|${e.amount.toStringAsFixed(2)}|${(e.merchant ?? '').toLowerCase()}|${(e.description ?? '').toLowerCase()}',
      };
      final notifier = ref.read(expenseNotifierProvider.notifier);
      const uuid = Uuid();
      final nowIso = DateTime.now().toIso8601String();
      int imported = 0;
      int skipped = 0;
      int duplicates = 0;

      for (int i = 1; i < lines.length; i++) {
        final raw = lines[i].trim();
        if (raw.isEmpty) continue;
        final cols = _parseCsvLine(raw);
        if (cols.length < 7) {
          skipped++;
          continue;
        }
        final dateStr = _normalizeDate(cols[0].trim());
        final catName = cols[1].trim();
        final subcat = cols[2].trim();
        final memberName = cols[3].trim();
        final merchant = cols[4].trim();
        final desc = cols[5].trim();
        final amount = double.tryParse(cols[6].trim());
        final classStr = cols.length > 7 ? cols[7].trim().toLowerCase() : 'optional';

        if (dateStr == null || amount == null || amount <= 0) {
          skipped++;
          continue;
        }

        final catId = catByName[catName.toLowerCase()] ??
            (categories.any((c) => c.id == catName) ? catName : 'other');
        final personId = personByName[memberName.toLowerCase()];
        final classification = ExpenseClassification.values.firstWhere(
          (e) => e.name == classStr,
          orElse: () => ExpenseClassification.optional,
        );

        final combinedDesc = subcat.isNotEmpty && desc.isNotEmpty
            ? '$subcat - $desc'
            : (subcat.isNotEmpty ? subcat : desc);
        final dedupKey =
            '$dateStr|$catId|${amount.toStringAsFixed(2)}|${merchant.toLowerCase()}|${combinedDesc.toLowerCase()}';
        if (existingKeys.contains(dedupKey)) {
          duplicates++;
          continue;
        }
        existingKeys.add(dedupKey);
        final expense = Expense(
          uuid: uuid.v4(),
          amount: amount,
          categoryId: catId,
          personId: personId,
          expenseDate: dateStr,
          merchant: merchant.isEmpty ? null : merchant,
          description: combinedDesc.isEmpty ? null : combinedDesc,
          classification: classification,
          createdAt: nowIso,
          updatedAt: nowIso,
        );
        await notifier.addExpense(expense);
        imported++;
      }

      ref.invalidate(allExpensesProvider);
      ref.invalidate(recentExpensesProvider);
      ref.invalidate(dashboardDataProvider);

      if (context.mounted) {
        final notes = <String>[];
        if (duplicates > 0) notes.add('$duplicates duplicates skipped');
        if (skipped > 0) notes.add('$skipped invalid skipped');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Imported $imported expenses${notes.isNotEmpty ? ' (${notes.join(', ')})' : ''}.',
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('CSV import failed: $e')),
        );
      }
    }
  }

  String? _normalizeDate(String input) {
    final parsed = DateTime.tryParse(input);
    if (parsed == null) return null;
    return DateFormat('yyyy-MM-dd').format(parsed);
  }

  List<String> _parseCsvLine(String line) {
    final result = <String>[];
    final buf = StringBuffer();
    bool inQuotes = false;
    for (int i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        result.add(buf.toString());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    result.add(buf.toString());
    return result;
  }
}

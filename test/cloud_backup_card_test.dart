import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:myexpence/features/backup/backup_scheduler.dart';
import 'package:myexpence/features/backup/cloud_backup_card.dart';
import 'package:myexpence/features/backup/monthly_backup_billing.dart';

void main() {
  testWidgets(
      'preview can review the cloud section without enabling live transfers or purchases',
      (tester) async {
    await tester.pumpWidget(ProviderScope(
        overrides: [
          monthlyBackupBillingProvider
              .overrideWith((ref) => CloudBackupBilling(preview: true)),
        ],
        child: const MaterialApp(
            home: Scaffold(
                body: SingleChildScrollView(child: CloudBackupCard())))));
    await tester.pumpAndSettle();
    expect(find.text('Cloud backup & restore'), findsOneWidget);
    expect(find.text('Back up now'), findsNothing);
    await tester.tap(find.text('Unlock cloud backup (7-Day Free Trial)'));
    await tester.pumpAndSettle();
    expect(find.text('Cloud Backup Plans'), findsOneWidget);
    final monthlyBtn = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, '7-Day Free Trial · then \$0.99 / month (100 MB)'));
    expect(monthlyBtn.onPressed, isNull);
    expect(find.textContaining('Purchases and cloud access are disabled'),
        findsOneWidget);
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('delayUntilNextMidnight targets the next local 12:00 AM', () {
    final daytime = DateTime(2026, 11, 23, 10, 30);
    expect(
        BackupScheduler.delayUntilNextMidnight(daytime),
        const Duration(hours: 13, minutes: 30));

    final lateNight = DateTime(2026, 11, 23, 23, 45);
    expect(
        BackupScheduler.delayUntilNextMidnight(lateNight),
        const Duration(minutes: 15));
  });
}

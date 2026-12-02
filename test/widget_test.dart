import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myexpence/main.dart';
import 'package:myexpence/features/ads/presentation/providers/ad_providers.dart';
import 'package:myexpence/features/auth/presentation/providers/auth_providers.dart';
import 'package:myexpence/features/backup/monthly_backup_billing.dart';
import 'package:myexpence/features/navigation/app_router.dart';
import 'package:myexpence/features/subscription/presentation/providers/subscription_providers.dart';
import 'package:myexpence/features/support/support_actions.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  testWidgets('MyExpense app opens dashboard in local preview without login',
      (WidgetTester tester) async {
    appRouter.go('/dashboard');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith((ref) => AuthNotifier.localPreview()),
          subscriptionProvider
              .overrideWith((ref) => SubscriptionNotifier.localPreview()),
          supportActionsProvider
              .overrideWith((ref) => SupportActions(preview: true)),
          monthlyBackupBillingProvider
              .overrideWith((ref) => CloudBackupBilling(preview: true)),
          adNotifierProvider.overrideWith((ref) => AdNotifier(
                releaseBuild: false,
                enablePurchases: false,
              )),
        ],
        child: const MyExpenseApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(MaterialApp), findsOneWidget);
    expect(find.text('Sign in with Google'), findsNothing);
  });
}

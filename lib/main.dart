import 'dart:async';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:myexpence/core/theme/app_theme.dart';
import 'package:myexpence/core/utils/app_error_logger.dart';
import 'package:myexpence/core/utils/currency_formatters.dart';
import 'package:myexpence/features/navigation/app_router.dart';
import 'package:myexpence/features/security/presentation/screens/app_lock_screen.dart';
import 'package:myexpence/features/ads/presentation/widgets/ad_availability_notice.dart';
import 'package:myexpence/features/backup/backup_scheduler.dart';
import 'package:myexpence/features/legal/legal_consent_gate.dart';
import 'package:myexpence/core/config/production_config_guard.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock orientation strictly to portrait mode
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);

  // Catch unhandled Flutter UI errors safely without crashing app on startup
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    AppErrorLogger.logError(
        'FlutterUIError', details.exceptionAsString(), details.stack);
  };

  // Catch unhandled async errors
  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    AppErrorLogger.logError('PlatformAsyncError', error, stack);
    return true; // Prevents crash
  };

  try {
    await Firebase.initializeApp().timeout(const Duration(seconds: 4));
  } catch (e, stack) {
    AppErrorLogger.logError('FirebaseInitError', e, stack);
  }

  try {
    final prefs = await SharedPreferences.getInstance()
        .timeout(const Duration(seconds: 2));
    final savedSymbol = prefs.getString('app_currency_symbol');
    if (savedSymbol != null && savedSymbol.trim().isNotEmpty) {
      CurrencyFormatters.defaultCurrency = savedSymbol.trim();
    }
  } catch (_) {}

  WidgetsBinding.instance.addPostFrameCallback((_) {
    unawaited(BackupScheduler.initialize()
        .catchError((Object error, StackTrace stack) {
      AppErrorLogger.logError('BackupSchedulerInit', error, stack);
    }));
  });
  runApp(
    const ProviderScope(
      child: MyExpenseApp(),
    ),
  );
}

class MyExpenseApp extends StatelessWidget {
  const MyExpenseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'My Expence Book',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      themeMode: ThemeMode.system,
      routerConfig: appRouter,
      builder: (context, child) {
        return LegalConsentGate(
          child: AdAvailabilityNotice(
            navigatorKey: appNavigatorKey,
            child:
                AppLockOverlayWrapper(child: child ?? const SizedBox.shrink()),
          ),
        );
      },
    );
  }
}

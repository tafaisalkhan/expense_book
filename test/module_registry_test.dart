import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:myexpence/core/modules/app_module.dart';
import 'package:myexpence/core/modules/module_registry.dart';

void main() {
  test('loads dependencies first and initializes each module once', () async {
    final events = <String>[];
    final registry = ModuleRegistry(modules: {
      AppModuleId.authentication: AppModule(
        id: AppModuleId.authentication,
        name: 'auth',
        initialize: () async => events.add('auth'),
      ),
      AppModuleId.dashboard: AppModule(
        id: AppModuleId.dashboard,
        name: 'dashboard',
        dependencies: const {AppModuleId.authentication},
        initialize: () async => events.add('dashboard'),
      ),
    });

    await registry.load(AppModuleId.dashboard);
    await registry.load(AppModuleId.dashboard);

    expect(events, ['auth', 'dashboard']);
    expect(registry.isLoaded(AppModuleId.authentication), isTrue);
    expect(registry.isLoaded(AppModuleId.dashboard), isTrue);
  });

  test('deduplicates concurrent initialization', () async {
    final completer = Completer<void>();
    var calls = 0;
    final registry = ModuleRegistry(modules: {
      AppModuleId.reports: AppModule(
        id: AppModuleId.reports,
        name: 'reports',
        initialize: () {
          calls++;
          return completer.future;
        },
      ),
    });

    final first = registry.load(AppModuleId.reports);
    final second = registry.load(AppModuleId.reports);
    completer.complete();
    await Future.wait([first, second]);

    expect(calls, 1);
  });

  test('failed module can be retried', () async {
    var calls = 0;
    final registry = ModuleRegistry(modules: {
      AppModuleId.receiptOcr: AppModule(
        id: AppModuleId.receiptOcr,
        name: 'ocr',
        initialize: () async {
          calls++;
          if (calls == 1) throw StateError('first failure');
        },
      ),
    });

    await expectLater(registry.load(AppModuleId.receiptOcr), throwsStateError);
    expect(registry.stateOf(AppModuleId.receiptOcr), ModuleLoadState.failed);
    await registry.retry(AppModuleId.receiptOcr);
    expect(registry.isLoaded(AppModuleId.receiptOcr), isTrue);
  });
}

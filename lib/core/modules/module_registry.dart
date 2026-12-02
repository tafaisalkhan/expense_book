import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myexpence/core/modules/app_module.dart';

Future<void> _noOpInitializer() async {}

Map<AppModuleId, AppModule> defaultAppModules() => {
      AppModuleId.authentication: AppModule(
        id: AppModuleId.authentication,
        name: 'Authentication',
        initialize: _noOpInitializer,
      ),
      AppModuleId.dashboard: AppModule(
        id: AppModuleId.dashboard,
        name: 'Dashboard',
        dependencies: const {AppModuleId.authentication},
        initialize: _noOpInitializer,
      ),
      AppModuleId.expenses: AppModule(
        id: AppModuleId.expenses,
        name: 'Expenses',
        dependencies: const {AppModuleId.authentication},
        initialize: _noOpInitializer,
      ),
      AppModuleId.reports: AppModule(
        id: AppModuleId.reports,
        name: 'Reports and predictions',
        dependencies: const {
          AppModuleId.authentication,
          AppModuleId.expenses,
          AppModuleId.categories,
        },
        optional: true,
        premiumCapable: true,
        deferredComponentCandidate: true,
        initialize: _noOpInitializer,
      ),
      AppModuleId.settings: AppModule(
        id: AppModuleId.settings,
        name: 'Settings',
        dependencies: const {AppModuleId.authentication},
        initialize: _noOpInitializer,
      ),
      AppModuleId.people: AppModule(
        id: AppModuleId.people,
        name: 'People',
        dependencies: const {AppModuleId.authentication},
        optional: true,
        initialize: _noOpInitializer,
      ),
      AppModuleId.categories: AppModule(
        id: AppModuleId.categories,
        name: 'Categories',
        dependencies: const {AppModuleId.authentication},
        initialize: _noOpInitializer,
      ),
      AppModuleId.calendar: AppModule(
        id: AppModuleId.calendar,
        name: 'Calendar',
        dependencies: const {AppModuleId.expenses},
        optional: true,
        initialize: _noOpInitializer,
      ),
      AppModuleId.budgets: AppModule(
        id: AppModuleId.budgets,
        name: 'Budgets',
        dependencies: const {
          AppModuleId.authentication,
          AppModuleId.categories,
        },
        optional: true,
        initialize: _noOpInitializer,
      ),
      AppModuleId.receiptOcr: AppModule(
        id: AppModuleId.receiptOcr,
        name: 'Receipt OCR',
        dependencies: const {
          AppModuleId.expenses,
          AppModuleId.categories,
        },
        optional: true,
        premiumCapable: true,
        deferredComponentCandidate: true,
        initialize: _noOpInitializer,
      ),
      AppModuleId.smsImport: AppModule(
        id: AppModuleId.smsImport,
        name: 'SMS import',
        dependencies: const {AppModuleId.expenses},
        optional: true,
        initialize: _noOpInitializer,
      ),
      AppModuleId.subscriptions: AppModule(
        id: AppModuleId.subscriptions,
        name: 'Subscriptions',
        dependencies: const {AppModuleId.authentication},
        optional: true,
        initialize: _noOpInitializer,
      ),
    };

class ModuleRegistry {
  final Map<AppModuleId, AppModule> modules;
  final Map<AppModuleId, ModuleLoadState> _states = {};
  final Map<AppModuleId, Object> _errors = {};
  final Map<AppModuleId, Future<void>> _inFlight = {};

  ModuleRegistry({Map<AppModuleId, AppModule>? modules})
      : modules = modules ?? defaultAppModules();

  ModuleLoadState stateOf(AppModuleId id) =>
      _states[id] ?? ModuleLoadState.notLoaded;

  Object? errorOf(AppModuleId id) => _errors[id];

  bool isLoaded(AppModuleId id) => stateOf(id) == ModuleLoadState.loaded;

  Future<void> load(AppModuleId id) {
    if (isLoaded(id)) return Future.value();
    return _inFlight[id] ??= _load(id, <AppModuleId>{}).whenComplete(() {
      _inFlight.remove(id);
    });
  }

  Future<void> _load(AppModuleId id, Set<AppModuleId> loadingPath) async {
    final module = modules[id];
    if (module == null) throw StateError('Module $id is not registered.');
    if (isLoaded(id)) return;
    if (!loadingPath.add(id)) {
      throw StateError('Circular module dependency detected at $id.');
    }
    _states[id] = ModuleLoadState.loading;
    final stopwatch = Stopwatch()..start();
    try {
      for (final dependency in module.dependencies) {
        await _load(dependency, {...loadingPath});
      }
      await module.initialize();
      _errors.remove(id);
      _states[id] = ModuleLoadState.loaded;
      if (kDebugMode) {
        debugPrint(
            'Module ${module.name} initialized in ${stopwatch.elapsedMilliseconds} ms');
      }
    } catch (error) {
      _errors[id] = error;
      _states[id] = ModuleLoadState.failed;
      rethrow;
    }
  }

  Future<void> retry(AppModuleId id) {
    _states[id] = ModuleLoadState.notLoaded;
    _errors.remove(id);
    return load(id);
  }
}

final moduleRegistryProvider = Provider<ModuleRegistry>((ref) {
  return ModuleRegistry();
});

enum AppModuleId {
  authentication,
  dashboard,
  expenses,
  reports,
  settings,
  people,
  categories,
  calendar,
  budgets,
  receiptOcr,
  smsImport,
  subscriptions,
}

enum ModuleLoadState { notLoaded, loading, loaded, failed }

typedef ModuleInitializer = Future<void> Function();

class AppModule {
  final AppModuleId id;
  final String name;
  final Set<AppModuleId> dependencies;
  final bool optional;
  final bool premiumCapable;
  final bool deferredComponentCandidate;
  final ModuleInitializer initialize;

  const AppModule({
    required this.id,
    required this.name,
    this.dependencies = const {},
    this.optional = false,
    this.premiumCapable = false,
    this.deferredComponentCandidate = false,
    required this.initialize,
  });
}

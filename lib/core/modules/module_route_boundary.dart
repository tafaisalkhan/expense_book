import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:myexpence/core/modules/app_module.dart';
import 'package:myexpence/core/modules/module_registry.dart';

class ModuleRouteBoundary extends ConsumerStatefulWidget {
  final AppModuleId moduleId;
  final Widget child;

  const ModuleRouteBoundary({
    super.key,
    required this.moduleId,
    required this.child,
  });

  @override
  ConsumerState<ModuleRouteBoundary> createState() =>
      _ModuleRouteBoundaryState();
}

class _ModuleRouteBoundaryState extends ConsumerState<ModuleRouteBoundary> {
  late Future<void> _loading;

  @override
  void initState() {
    super.initState();
    _loading = Future.microtask(
        () => ref.read(moduleRegistryProvider).load(widget.moduleId));
  }

  @override
  void didUpdateWidget(covariant ModuleRouteBoundary oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.moduleId != widget.moduleId) {
      _loading = ref.read(moduleRegistryProvider).load(widget.moduleId);
    }
  }

  void _retry() {
    setState(() {
      _loading = ref.read(moduleRegistryProvider).retry(widget.moduleId);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (snapshot.hasError) {
          return Scaffold(
            appBar: AppBar(title: const Text('Feature unavailable')),
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.error_outline,
                        size: 52, color: Colors.red),
                    const SizedBox(height: 12),
                    Text(
                        'This feature could not be initialized.\n${snapshot.error}',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }
        return widget.child;
      },
    );
  }
}

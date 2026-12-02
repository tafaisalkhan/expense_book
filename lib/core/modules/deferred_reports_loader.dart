import 'package:flutter/material.dart';
import 'package:myexpence/features/analytics/presentation/screens/analytics_screen.dart'
    deferred as reports;

class DeferredReportsLoader extends StatefulWidget {
  const DeferredReportsLoader({super.key});

  @override
  State<DeferredReportsLoader> createState() => _DeferredReportsLoaderState();
}

class _DeferredReportsLoaderState extends State<DeferredReportsLoader> {
  late Future<void> _load = reports.loadLibrary();

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _load,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done &&
              !snapshot.hasError) {
            return reports.AnalyticsScreen();
          }
          if (snapshot.hasError) {
            return _DeferredLoadFailure(
              feature: 'Reports',
              onRetry: () => setState(() => _load = reports.loadLibrary()),
            );
          }
          return const _DeferredLoading(feature: 'Reports');
        },
      );
}

class _DeferredLoading extends StatelessWidget {
  final String feature;
  const _DeferredLoading({required this.feature});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(feature)),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text('Downloading $feature…'),
            ],
          ),
        ),
      );
}

class _DeferredLoadFailure extends StatelessWidget {
  final String feature;
  final VoidCallback onRetry;
  const _DeferredLoadFailure({required this.feature, required this.onRetry});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(feature)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_download_outlined, size: 52),
                const SizedBox(height: 12),
                Text('$feature could not be downloaded.'),
                const SizedBox(height: 12),
                FilledButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
}

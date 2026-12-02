import 'package:flutter/material.dart';
import 'package:myexpence/features/document_scanner/presentation/screens/share_document_review_screen.dart'
    deferred as receipt_ocr;

class DeferredReceiptOcrLoader extends StatefulWidget {
  final String? sharedImagePath;
  const DeferredReceiptOcrLoader({super.key, this.sharedImagePath});

  @override
  State<DeferredReceiptOcrLoader> createState() =>
      _DeferredReceiptOcrLoaderState();
}

class _DeferredReceiptOcrLoaderState
    extends State<DeferredReceiptOcrLoader> {
  late Future<void> _load = receipt_ocr.loadLibrary();

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: _load,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done &&
              !snapshot.hasError) {
            return receipt_ocr.ShareDocumentReviewScreen(
              sharedImagePath: widget.sharedImagePath,
            );
          }
          if (snapshot.hasError) {
            return _state(
              context,
              'Receipt scanner could not be downloaded.',
              retry: () => setState(
                () => _load = receipt_ocr.loadLibrary(),
              ),
            );
          }
          return _state(context, 'Downloading receipt scanner…');
        },
      );

  Widget _state(BuildContext context, String message, {VoidCallback? retry}) =>
      Scaffold(
        appBar: AppBar(title: const Text('Receipt scanner')),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (retry == null)
                const CircularProgressIndicator()
              else
                const Icon(Icons.cloud_download_outlined, size: 52),
              const SizedBox(height: 16),
              Text(message),
              if (retry != null) ...[
                const SizedBox(height: 12),
                FilledButton(onPressed: retry, child: const Text('Retry')),
              ],
            ],
          ),
        ),
      );
}

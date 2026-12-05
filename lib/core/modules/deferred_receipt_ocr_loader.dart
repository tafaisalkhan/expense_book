import 'package:flutter/material.dart';
import 'package:myexpence/features/document_scanner/presentation/screens/share_document_review_screen.dart';

class DeferredReceiptOcrLoader extends StatelessWidget {
  final String? sharedImagePath;
  const DeferredReceiptOcrLoader({super.key, this.sharedImagePath});

  @override
  Widget build(BuildContext context) =>
      ShareDocumentReviewScreen(sharedImagePath: sharedImagePath);
}

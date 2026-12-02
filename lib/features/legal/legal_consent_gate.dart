import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:myexpence/features/legal/legal_documents.dart';

class LegalConsentGate extends StatefulWidget {
  final Widget child;
  const LegalConsentGate({super.key, required this.child});

  @override
  State<LegalConsentGate> createState() => _LegalConsentGateState();
}

class _LegalConsentGateState extends State<LegalConsentGate> {
  static const _versionKey = 'legal_acceptance_version';
  bool? _accepted;
  bool _privacyChecked = false;
  bool _termsChecked = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final accepted = prefs.getString(_versionKey) == LegalDocuments.version &&
        prefs.getBool('privacy_policy_accepted') == true &&
        prefs.getBool('terms_of_service_accepted') == true;
    if (mounted) setState(() => _accepted = accepted);
  }

  Future<void> _accept() async {
    if (!_privacyChecked || !_termsChecked || _saving) return;
    setState(() => _saving = true);
    final prefs = await SharedPreferences.getInstance();
    final now = DateTime.now().toUtc().toIso8601String();
    await prefs.setString(_versionKey, LegalDocuments.version);
    await prefs.setBool('privacy_policy_accepted', true);
    await prefs.setBool('terms_of_service_accepted', true);
    await prefs.setString('legal_accepted_at_utc', now);
    await prefs.setString(
      'privacy_policy_hash',
      sha256.convert(utf8.encode(LegalDocuments.privacyPolicy)).toString(),
    );
    await prefs.setString(
      'terms_of_service_hash',
      sha256.convert(utf8.encode(LegalDocuments.termsOfService)).toString(),
    );
    if (mounted) setState(() => _accepted = true);
  }

  Future<void> _showDocument(String title, String text) => showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: SizedBox(
            width: double.maxFinite,
            child: SingleChildScrollView(child: SelectableText(text)),
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    if (_accepted == true) return widget.child;
    if (_accepted == null) {
      return const ColoredBox(
        color: Colors.white,
        child: Center(child: CircularProgressIndicator()),
      );
    }
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Icon(Icons.privacy_tip_outlined,
                    size: 64, color: Colors.teal),
                const SizedBox(height: 16),
                Text(
                  'Privacy & Terms',
                  textAlign: TextAlign.center,
                  style: Theme.of(context)
                      .textTheme
                      .headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Before using My Expence Book, please review how your records are handled and understand the limits of this personal record-keeping tool.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 20),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(children: [
                      const Text(
                        'The app records information you enter, scan, import, speak, or approve. It does not debit accounts, transfer money, or verify real-world transactions. OCR and predictions may be inaccurate and must be reviewed.',
                        style: TextStyle(height: 1.4),
                      ),
                      const Divider(height: 24),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.privacy_tip_outlined),
                        title: const Text('Privacy Policy'),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () => _showDocument(
                            'Privacy Policy', LegalDocuments.privacyPolicy),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.gavel_outlined),
                        title: const Text('Terms of Service'),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () => _showDocument(
                            'Terms of Service', LegalDocuments.termsOfService),
                      ),
                    ]),
                  ),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _privacyChecked,
                  onChanged: (value) =>
                      setState(() => _privacyChecked = value ?? false),
                  title: const Text(
                      'I have read and acknowledge the Privacy Policy.'),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _termsChecked,
                  onChanged: (value) =>
                      setState(() => _termsChecked = value ?? false),
                  title: const Text('I agree to the Terms of Service.'),
                  controlAffinity: ListTileControlAffinity.leading,
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _privacyChecked && _termsChecked && !_saving
                      ? _accept
                      : null,
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52)),
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Accept and Continue'),
                ),
                const SizedBox(height: 12),
                Text(
                  'Document version: ${LegalDocuments.version}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

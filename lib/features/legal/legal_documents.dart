class LegalDocuments {
  static const version = '2026-12-01-v1';

  static const privacyPolicy = '''
PRIVACY POLICY — MY EXPENCE BOOK
Effective: December 1, 2026

My Expence Book is a personal record-management application. It stores information that you enter, import, scan, speak, or approve. It does not debit or credit bank accounts, transfer money, process payments, verify that a real-world transaction occurred, or independently confirm the accuracy of a record.

Data handled by the app may include expense amounts, dates, categories, descriptions, receipts, OCR text, voice notes, family labels, budgets, email address, display name, account identifier, subscription status, device diagnostics, and backup metadata.

Expense data is stored locally by default in a SQLite database inside the application's private device sandbox. The local database is not separately encrypted by the app. Device security and optional app locking help restrict access.

If you deliberately enable subscribed cloud backup, the app creates a compressed ZIP containing backup JSON and supported attachments and uploads it to a private Supabase Storage bucket associated with your authenticated account. The transfer uses HTTPS/TLS and short-lived signed URLs. The ZIP is compressed but is not currently encrypted by the app before upload. Google/Firebase authentication is used for identity and account isolation; Supabase provides the optional backup storage and metadata service.

Camera/photos are used for receipt attachment and OCR. Microphone access is used only when voice entry is activated. Notifications are used for reminders. Biometric/device authentication may be used for optional app locking. Advertising and billing providers may process device, diagnostic, purchase, and advertising information under their own policies.

OCR, voice recognition, categorization, recurring suggestions, imports, comparisons, and predictions can be inaccurate. You must review records before saving or approving them. Predictions are estimates based only on available history and are not financial advice.

You can edit records, delete local data, request account deletion, and remove associated cloud backups through available account controls. Some diagnostic or security records may be retained temporarily where reasonably necessary for fraud prevention, dispute handling, legal compliance, or service integrity, subject to applicable law.

We apply reasonable safeguards, but no device, network, or storage system is guaranteed to be failure-free. Maintain exports or backups appropriate to the importance of your records.

Contact: Muhammad Faisal Khan — muhammadfaysal.khan7@gmail.com
''';

  static const termsOfService = '''
TERMS OF SERVICE — MY EXPENCE BOOK
Effective: December 1, 2026

My Expence Book is a personal expense-recording and analysis tool. It is not a bank, payment processor, accountant, auditor, tax adviser, investment adviser, or official financial-record provider.

All expense information is entered, imported, scanned, spoken, or approved by you. The app does not debit or credit an account, transfer money, verify purchases, or guarantee that records are accurate, complete, synchronized, backed up, or suitable for accounting, tax, legal, or regulatory purposes.

You are responsible for reviewing OCR results, voice entries, recurring expenses, imported records, categories, quantities, prices, dates, and predictions before relying on them. Keep independent exports or backups for important records.

Features may depend on device storage, permissions, connectivity, authentication, subscriptions, third-party services, and compatible software. A save is complete only after the app displays a successful save status. Do not assume an interrupted or failed operation was saved.

You must not misuse the service, attempt unauthorized access, interfere with security controls, upload unlawful content, or use another person's information without authority.

Subscriptions and purchases are handled under the store terms shown at purchase. Premium features may require an active verified entitlement.

To the extent permitted by applicable law, the service is provided without a guarantee of uninterrupted or error-free operation. Nothing in these Terms excludes rights or remedies that cannot legally be excluded.

Contact: Muhammad Faisal Khan — muhammadfaysal.khan7@gmail.com
''';
}

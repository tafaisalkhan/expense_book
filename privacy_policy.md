# Privacy Policy for Expense Book

**Effective Date:** December 1, 2026
**Policy Version:** 2026-12-01-v1
**Application Name:** Expense Book  
**App Name:** `My Expence Book`  
**Package Name:** `com.myexpense.book`  
**Developer:** Muhammad Faisal Khan  
**Contact Email:** muhammadfaysal.khan7@gmail.com  

---

## 1. Overview
**Expense Book** ("we", "our", or "us") is dedicated to protecting your privacy. This Privacy Policy explains how our application handles information, user data, cloud backups, on-device OCR/Voice entry, device permissions, and advertising when you use the Expense Book mobile application (`com.myexpense.book`).

Expense Book is built on an **Offline-First Architecture**. Your records, receipts, categories, budgets, and personal profiles are stored locally on your device by default, with optional compressed ZIP cloud backup in Supabase Storage for signed-in Cloud Backup subscribers.

### Nature of the Service
Expense Book is a personal record-management tool. It records information that you enter, import, scan, speak, or approve. It does not debit or credit an account, transfer money, process a payment, verify that a real-world transaction occurred, or independently confirm the accuracy or completeness of a record.

OCR, voice recognition, automatic categorization, recurring suggestions, imports, reports, and predictions may contain errors. You must review information before saving, approving, or relying on it. Predictions are estimates based only on available historical records and are not financial advice.

---

## 2. Information We Collect & How It Is Used

### A. Local Financial Data & On-Device OCR / Voice Processing
* **What is stored:** Expense amounts, category classifications, transaction dates, merchant names, notes, receipt photos, family profile tags, and monthly budget limits.
* **Default Storage Location:** Stored in a local SQLite database inside the application's private device sandbox. The SQLite database is not separately encrypted by the app. Device security and optional app locking help restrict access.
* **On-Device Receipt OCR & 10-Second Voice Input:** Receipt text recognition (Google ML Kit) and voice-to-expense speech recognition run directly on your device. Raw voice audio is not stored on external servers.

### B. Optional Supabase Cloud ZIP Backup & Restore (Subscribers & Authorized Accounts)
* **How it works:** If you sign in with Google and activate an eligible Cloud Backup plan, you can back up supported local database records and attachments as a compressed ZIP archive (`latest.zip`) in a private Supabase Storage bucket and schedule automatic backups.
* **Cloud contents:** The ZIP contains JSON copies of supported database records and may contain receipt images and voice-note attachments encoded in the backup.
* **Security:** Uploads and downloads use HTTPS/TLS, short-lived signed URLs, Firebase identity verification, and a private Supabase bucket scoped by the authenticated account UID.
* **Important encryption disclosure:** The backup ZIP is compressed but is not currently encrypted by the app before upload. Do not treat ZIP compression as encryption.

### C. Google Authentication
* **What is collected:** Google Account email address, display name, and unique user identifier (UID).
* **Purpose:** Used strictly for secure user authentication, subscription entitlement verification, and scoping your private Cloud ZIP backup.

### D. Device Permissions
* **Microphone (`RECORD_AUDIO`):** Used only when you tap the Voice Expense button to record a 10-second spoken expense entry.
* **Camera / Photos:** Used only when you capture or select a receipt photo for expense attachment or on-device OCR scanning.
* **Notifications & Vibration (`POST_NOTIFICATIONS`, `VIBRATE`):** To deliver scheduled expense logging reminders and notifications.
* **Biometric Security (`USE_BIOMETRIC`, `USE_FINGERPRINT`):** For optional fingerprint/face security app lock.

---

## 3. Advertising & In-App Purchases / Subscriptions

### A. Google Mobile Ads (AdMob)
* Expense Book integrates Google Mobile Ads (`com.google.android.gms.ads`) to serve Banner, Interstitial, and user-initiated Rewarded Video Ads for free-tier users.
* Google AdMob may collect device identifiers (such as Advertising ID) and non-personal diagnostic data in accordance with Google's Privacy Policy.

### B. In-App Purchases & Subscriptions
* **Remove Ads (`remove_ads` - $4.99):** One-time purchase that permanently disables all ads.
* **Cloud Backup Subscriptions (`cloud_backup_monthly_v2` - $0.99/mo for 100 MB, `cloud_backup_yearly` - $5.99/yr for 600 MB):** Includes a 7-day free trial, automatic cloud ZIP backup & restore, 100% ad-free experience, unlimited receipt OCR, and 10 voice entries per day.
* Google Play handles all payment processing; Expense Book never receives your credit card or payment details.

---

## 4. Data Backup, Export, Portability & Deletion (Right to Erasure)
* **Local ZIP Export & Import:** Free and subscribed users can export or import a local ZIP backup file on their device at any time.
* **Account & Cloud Backup Deletion:** You can permanently delete your account, local data, and any stored Cloud ZIP backup archive (`latest.zip` and backup metadata) at any time from **More → Delete Account** inside the app, or by emailing **muhammadfaysal.khan7@gmail.com** / **android.nextlevel@gmail.com**.

---

## 5. Security & Data Retention
* **Encryption in Transit & Isolation:** Cloud backup uploads/downloads use HTTPS/TLS and short-lived signed URLs scoped to the authenticated UID. The app does not currently apply client-side encryption to the ZIP itself.
* **Device Lock Protection:** Optional Fingerprint / Face ID / PIN security lock can be enabled to prevent unauthorized access to your expense records.
* **Service Limitations:** No device, network, or storage system is guaranteed to be failure-free. Users should maintain exports or backups appropriate to the importance of their records.
* **Diagnostics and Disputes:** Limited diagnostic, audit, backup, and security metadata may be retained where reasonably necessary to investigate failures, prevent abuse, resolve disputes, or comply with law, subject to applicable retention and deletion requirements.

---

## 6. Children's Privacy
Expense Book does not knowingly collect or solicit personal information from children under the age of 13.

---

## 7. Changes to This Privacy Policy
We may update our Privacy Policy periodically. Any changes will be posted on this page with an updated Effective Date.

---

## 8. Contact Us
If you have any questions or data deletion requests regarding this Privacy Policy, please contact us at:  
* **Developer:** Muhammad Faisal Khan  
* **Email:** [muhammadfaysal.khan7@gmail.com](mailto:muhammadfaysal.khan7@gmail.com) / [android.nextlevel@gmail.com](mailto:android.nextlevel@gmail.com)  
* **GitHub Repository:** [https://github.com/tafaisalkhan/expense_book.git](https://github.com/tafaisalkhan/expense_book.git)

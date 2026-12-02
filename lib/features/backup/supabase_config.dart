class SupabaseBackupConfig {
  /// Pass via `--dart-define=SUPABASE_URL=https://YOUR_REF.supabase.co`
  /// or replace the defaultValue below.
  static const String supabaseUrl = String.fromEnvironment(
    'SUPABASE_URL',
    defaultValue: '',
  );

  /// Pass via `--dart-define=SUPABASE_ANON_KEY=YOUR_ANON_KEY`
  /// or via `--dart-define-from-file=admob_secrets.json`.
  static const String supabaseAnonKey = String.fromEnvironment(
    'SUPABASE_ANON_KEY',
    defaultValue: '',
  );

  /// Numeric Google Cloud project number linked to Play Integrity in Play Console.
  /// This is an identifier, not a secret, but production builds require it.
  static const String playCloudProjectNumber = String.fromEnvironment(
    'PLAY_CLOUD_PROJECT_NUMBER',
    defaultValue: '',
  );

  static const String edgeFunctionName = 'cloud-backup';
  static const String storageBucket = 'user-backups';

  static bool get isConfigured =>
      supabaseUrl.trim().isNotEmpty && supabaseAnonKey.trim().isNotEmpty;

  static bool get isPlayIntegrityConfigured =>
      int.tryParse(playCloudProjectNumber.trim()) != null;

  static Uri get edgeFunctionUri =>
      Uri.parse('${supabaseUrl.trim()}/functions/v1/$edgeFunctionName');
}

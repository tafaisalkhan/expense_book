import 'package:flutter/foundation.dart';
import 'package:myexpence/features/backup/supabase_config.dart';

class ProductionConfigGuard {
  static const deploymentProfile =
      String.fromEnvironment('DEPLOYMENT_PROFILE', defaultValue: '');

  static void validate() {
    if (!kReleaseMode) return;
    final missing = <String>[
      if (deploymentProfile.trim().isEmpty) 'DEPLOYMENT_PROFILE',
      if (!SupabaseBackupConfig.isConfigured) 'SUPABASE_URL/SUPABASE_ANON_KEY',
      if (!SupabaseBackupConfig.isPlayIntegrityConfigured)
        'PLAY_CLOUD_PROJECT_NUMBER',
    ];
    if (missing.isNotEmpty) {
      throw StateError(
        'Authorized production configuration is missing: ${missing.join(', ')}. '
        'Build with the private CI configuration.',
      );
    }
  }
}

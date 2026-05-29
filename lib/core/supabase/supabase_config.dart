/// Supabase API credentials (not the Postgres connection string).
///
/// Pass at build/run time via `supabase.local.env` + `scripts/run_dev.ps1`:
/// `SUPABASE_URL=https://<ref>.supabase.co`  (no `/rest/v1` suffix)
/// `SUPABASE_ANON_KEY=<anon-or-publishable-key>`
/// `SUPABASE_STORAGE_BUCKET=yepster-media` (optional, default below)
class SupabaseConfig {
  static const url = String.fromEnvironment('SUPABASE_URL');
  static const anonKey = String.fromEnvironment('SUPABASE_ANON_KEY');
  static const storageBucket = String.fromEnvironment(
    'SUPABASE_STORAGE_BUCKET',
    defaultValue: 'yepster-media',
  );

  /// Project API URL only — strips accidental `/rest/v1` from dashboard copy-paste.
  static String get apiUrl {
    var value = url.trim();
    if (value.endsWith('/')) {
      value = value.substring(0, value.length - 1);
    }
    if (value.endsWith('/rest/v1')) {
      value = value.substring(0, value.length - '/rest/v1'.length);
    }
    return value;
  }

  static bool get isConfigured =>
      apiUrl.isNotEmpty &&
      anonKey.isNotEmpty &&
      apiUrl.startsWith('https://') &&
      !apiUrl.contains('postgresql://') &&
      storageBucket.isNotEmpty;
}

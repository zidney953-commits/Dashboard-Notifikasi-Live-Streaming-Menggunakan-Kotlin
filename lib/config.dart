/// Konfigurasi alamat layanan yang dipakai MyStreaming.
library;

/// REST API utama: Supabase (tabel live_sessions & notifications).
///
/// Kunci "publishable" memang aman ditaruh di aplikasi (bukan kunci rahasia);
/// akses data tetap dibatasi aturan Row Level Security di Supabase.
const String supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://rhtcctdwyjqamuhvsezb.supabase.co',
);
const String supabaseKey = String.fromEnvironment(
  'SUPABASE_KEY',
  defaultValue: 'sb_publishable_Z4Ioj5UKPE38X8IpZpB6Gg_rCCxNlLe',
);

/// Backend Node.js (hanya untuk login TikTok, karena butuh Client Secret).
///
/// Di HP Android, "localhost" berarti HP itu sendiri, bukan laptop.
/// Default 10.0.2.2 = laptop jika dijalankan di emulator Android.
/// Untuk HP asli / web, build dengan alamat backend, mis.:
///   flutter build apk --dart-define=BACKEND_URL=http://192.168.1.10:3000
const String backendUrl = String.fromEnvironment(
  'BACKEND_URL',
  defaultValue: 'http://10.0.2.2:3000',
);

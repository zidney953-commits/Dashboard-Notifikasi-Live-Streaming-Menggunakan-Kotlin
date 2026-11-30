/// Konfigurasi alamat layanan yang dipakai MyStreaming.
library;

/// Versi aplikasi: `nomorAplikasi.nomorUpdate.bulan,tahun`
///   2  = aplikasi ke-2 (yang pertama: Sinau)
///   5  = update ke-5 (bertambah setiap revisi/update)
///   11,26 = November 2026
/// Saat update, naikkan angka tengah di sini DAN di pubspec.yaml.
const String appVersion = '2.5.11,26';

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

/// Login TikTok berjalan di Supabase Edge Function `tiktok`
/// (Client Secret disimpan sebagai Secret Supabase, bukan di aplikasi).
const String tiktokFunctionUrl = String.fromEnvironment(
  'TIKTOK_FUNCTION_URL',
  defaultValue: '$supabaseUrl/functions/v1/tiktok',
);

# MyStreaming — Dashboard Notifikasi Live Streaming

![Flutter](https://img.shields.io/badge/Flutter-3.44.6-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3.12.2-0175C2?logo=dart&logoColor=white)
![Supabase](https://img.shields.io/badge/Supabase-PostgreSQL%2017-3ECF8E?logo=supabase&logoColor=white)
![Platform](https://img.shields.io/badge/platform-Android%20%7C%20Web%20%7C%20Windows-7C3AED)
![Versi](https://img.shields.io/badge/versi-2.5.11%2C26-2563EB)

**MyStreaming** adalah aplikasi dashboard notifikasi live streaming yang dibangun dengan **Flutter (Dart)** dari satu
basis kode untuk Android, web, dan Windows. Aplikasi ini menampilkan status live secara realtime, mengelola jadwal
live, mengirim notifikasi, membunyikan alarm pengingat penuh layar, dan terhubung dengan akun TikTok.

Proyek ini juga menjadi objek penelitian paper *"Dashboard Notifikasi Live Streaming dengan Flutter (Dart): Evaluasi
Code Sharing, Quota, dan Latensi Pembaruan"*.

### 🌐 Coba versi web (tanpa instal)

**https://zidney953-commits.github.io/MyStreaming-Apps/** — terhubung ke Supabase yang sama dengan aplikasi Android.
Tampilan ponsel, tablet, dan laptop sekaligus: [device_preview.html](https://zidney953-commits.github.io/MyStreaming-Apps/device_preview.html).

> Di versi web, alarm penuh layar dan tombol *Mulai Live* yang membuka aplikasi TikTok tidak berfungsi seperti di
> Android; gunakan APK untuk mencoba semua fitur.

---

## Tim — Kelompok 3 (B3)

Mata kuliah **Mobile Programming**, Kelas 2 — Program Studi Teknik Informatika, Fakultas Sains dan Teknologi,
UIN Maulana Malik Ibrahim Malang.

| Nama | NIM |
|---|---|
| Mochammad Zidney Mas'ariellah | 240605110011 |
| Muhammad Abdillah Kais Al Akmal | 240605110180 |

---

## Download APK

Semua versi APK Android, diurutkan dari yang **paling lama** sampai **terbaru**:

| Versi | Tanggal rilis | Perubahan utama | Ukuran | Unduh |
|---|---|---|---|---|
| 2.2.11,26 | 22 Nov 2026 | Mulai Live lewat aplikasi TikTok + konfirmasi "Sudah live di TikTok" | 55,4 MB | [⬇️ APK v2.2](Aplikasi_MyStreaming/MyStreaming_v2.2.11%2C26.apk?raw=true) |
| 2.3.11,26 | 22 Nov 2026 | Alarm pengingat lewat sistem Android (muncul walau aplikasi ditutup) | 56,6 MB | [⬇️ APK v2.3](Aplikasi_MyStreaming/MyStreaming_v2.3.11%2C26.apk?raw=true) |
| 2.4.11,26 | 22 Nov 2026 | Pop up alarm penuh layar, termasuk di atas aplikasi lain | 56,6 MB | [⬇️ APK v2.4](Aplikasi_MyStreaming/MyStreaming_v2.4.11%2C26.apk?raw=true) |
| **2.5.11,26 (terbaru)** | 22 Nov 2026 | Alarm native Android: suara berulang 2 menit, penuh layar di mana saja | 55,5 MB | [⬇️ **APK v2.5**](Aplikasi_MyStreaming/MyStreaming_v2.5.11%2C26.apk?raw=true) |

> Versi **1.0.0** dan **2.1.11,26** tidak tersedia untuk diunduh karena file APK-nya tertimpa sebelum setiap versi
> disimpan sebagai file terpisah. Riwayat lengkapnya ada di [Riwayat versi](#riwayat-versi).

**Cara memasang di HP Android (Android 7.0 ke atas):**
1. Unduh APK, lalu buka file tersebut. Jika diminta, izinkan **Instal aplikasi tak dikenal** untuk browser/file manager.
2. Saat pertama dibuka, izinkan **Notifikasi**.
3. Agar alarm pengingat tampil penuh layar, buka **Pengaturan → Izin alarm penuh layar** lalu aktifkan
   **Tampil di atas aplikasi lain**. Di HP Xiaomi/Oppo/Vivo/Realme aktifkan juga *Autostart* dan matikan pembatasan
   baterai untuk MyStreaming.
4. Coba **Pengaturan → Tes alarm**: alarm berbunyi 10 detik kemudian.

### Format nomor versi

`A.B.MM,YY` — contoh **2.5.11,26**:

| Bagian | Arti |
|---|---|
| `2` | Aplikasi ke-2 milik pengembang (aplikasi pertama: *Sinau*) |
| `5` | Nomor update; bertambah setiap revisi |
| `11,26` | Bulan dan tahun rilis (November 2026) |

---

## Fitur

- **Dashboard realtime** — status *Belum memulai live* dengan ringkasan bernilai 0 saat offline; saat live menampilkan
  judul, penonton, puncak penonton, durasi, dan latensi pembaruan (diperbarui setiap 1 detik).
- **Mulai Live lewat TikTok** — tombol *Mulai Live* membuka aplikasi TikTok; live di MyStreaming berjalan setelah
  pengguna mengonfirmasi bahwa siaran di TikTok sudah dimulai. Live hanya bisa dimulai jika akun TikTok terhubung.
- **Jadwal live (CRUD)** — tambah, lihat, ubah, hapus jadwal; validasi form (judul 3–100 karakter, deskripsi maks.
  500 karakter, jadwal tidak boleh di waktu lampau); pencarian dan filter status (Terjadwal/Live/Selesai).
- **Notifikasi** — otomatis saat jadwal dibuat, live dimulai/berakhir, dan saat waktu jadwal tiba; tandai dibaca;
  hapus hanya setelah dibaca, dengan pop up konfirmasi.
- **Alarm pengingat penuh layar** — berbunyi saat waktu jadwal tiba, juga ketika HP sedang membuka aplikasi lain atau
  layar terkunci. Suara MP3 MyStreaming berulang selama 2 menit dan mati saat **Matikan** ditekan atau aplikasi dibuka.
  Notifikasi dan suara dapat diatur per jadwal.
- **Koneksi akun TikTok** — login melalui TikTok Login Kit (OAuth); nama dan foto profil kanal ditampilkan. Client
  secret hanya disimpan di server (Supabase Edge Function).
- **Pengaturan** — tema Sistem/Terang/Gelap, notifikasi, suara, tes alarm, dan izin alarm penuh layar.
- **Tampilan responsif** — navigasi bawah (ponsel), *NavigationRail* (tablet), dan sidebar (laptop), plus halaman
  pratinjau perangkat (`web/device_preview.html`).

---

## Teknologi

| Bagian | Teknologi |
|---|---|
| Aplikasi | Flutter 3.44.6 (stable), Dart 3.12.2 |
| State management & navigasi | GetX 4.7 (`GetxController`, `Obx`, `Bindings`, named routes) |
| Paket Flutter | `http`, `url_launcher`, `shared_preferences`, `audioplayers` |
| Backend & database | Supabase — PostgreSQL 17, REST API (PostgREST), Row Level Security, trigger, `pg_cron` |
| Server OAuth TikTok | Supabase Edge Function `tiktok` (Deno/TypeScript) |
| Alarm Android | Kotlin native: `AlarmManager`, foreground service (`MediaPlayer`), full-screen notification, overlay |
| Integrasi | TikTok Login Kit (OAuth 2.0, scope `user.info.basic`) |
| Pengujian | `flutter_test` (14 widget test + 3 unit test), `flutter analyze` |
| Server lama (opsional) | Node.js 24 + Express 5 di folder `backend/` |
| Halaman legal | GitHub Pages (`site/`: Terms, Privacy, callback) |

---

## Arsitektur

```mermaid
flowchart LR
    subgraph Klien["Perangkat klien"]
        A["Android<br/>ponsel & tablet"]
        W["Web (Chrome)"]
        D["Windows"]
    end
    subgraph App["MyStreaming (Flutter/Dart)"]
        UI["UI responsif"] --> C["Controller GetX"] --> S["Service: REST API"]
        N["Alarm native Android (Kotlin)"]
    end
    Klien --> App
    S -->|"HTTPS / REST"| SB[("Supabase<br/>PostgreSQL 17 · RLS<br/>trigger · pg_cron")]
    S -->|"status, login, logout"| EF["Edge Function tiktok"]
    EF -->|"token OAuth"| TT["TikTok Login Kit"]
    App -->|"deep link Mulai Live"| TA["Aplikasi TikTok"]
```

---

## Struktur Proyek

```
dashboard_MyStreaming_flutter/
├── lib/                              # Kode Dart bersama (Android, web, Windows)
│   ├── main.dart                     # GetMaterialApp, AppBinding, navigasi & named routes
│   ├── config.dart                   # URL Supabase, kunci publishable, versi aplikasi
│   ├── controllers/                  # GetX: live, jadwal, notifikasi, TikTok, alarm, pengaturan
│   ├── models/                       # LiveSession, AppNotification (fromJson / toJson)
│   ├── screens/                      # Dashboard, Jadwal, Form jadwal, Notifikasi, Detail live, Pengaturan
│   ├── services/                     # SupabaseApi (REST), TikTokService, SystemAlarmService
│   ├── theme/                        # Tema terang/gelap (biru-ungu)
│   ├── utils/                        # Responsif (DeviceKind), format waktu
│   └── widgets/                      # Komponen UI bersama
├── android/app/src/main/
│   ├── kotlin/.../MainActivity.kt    # MethodChannel "mystreaming/alarm"
│   ├── kotlin/.../AlarmSystem.kt     # AlarmManager, AlarmService, AlarmActivity
│   ├── kotlin/.../AlarmOverlay.kt    # Tampilan alarm penuh layar di atas aplikasi lain
│   └── res/raw/mystreaming_alarm.mp3 # Suara alarm
├── assets/sounds/                    # Suara alarm untuk web/desktop
├── supabase/
│   ├── migrations/                   # Skema database (tabel, trigger, RPC, RLS, pg_cron)
│   └── functions/tiktok/index.ts     # Edge Function OAuth TikTok
├── test/widget_test.dart             # 17 pengujian otomatis
├── web/                              # index.html, device_preview.html
├── windows/                          # Runner aplikasi desktop
├── backend/                          # Server Node.js lama (opsional)
├── site/                             # Halaman Terms, Privacy, callback (GitHub Pages)
├── tool/make_icon.py                 # Pembuat ikon aplikasi
└── Aplikasi_MyStreaming/             # File APK setiap versi
```

---

## Endpoint REST API

### 1. Supabase REST API (PostgREST)

Base URL: `https://<project-ref>.supabase.co/rest/v1`

Header setiap permintaan:

```http
apikey: <SUPABASE_PUBLISHABLE_KEY>
Content-Type: application/json
Accept: application/json
Prefer: return=representation
```

| Method | Endpoint | Fungsi |
|---|---|---|
| `GET` | `/live_sessions?select=*&order=created_at.desc` | Daftar jadwal dan riwayat live |
| `POST` | `/live_sessions` | Tambah jadwal atau mulai live baru |
| `PATCH` | `/live_sessions?id=eq.{id}` | Ubah jadwal / ubah status (`scheduled` → `live` → `ended`) |
| `DELETE` | `/live_sessions?id=eq.{id}` | Hapus jadwal (live yang sedang berjalan tidak bisa dihapus) |
| `POST` | `/rpc/live_status` | Status live, jumlah penonton aktif, dan waktu server (dipanggil tiap 1 detik) |
| `POST` | `/rpc/send_due_reminders` | Buat notifikasi pengingat untuk jadwal yang waktunya tiba |
| `GET` | `/notifications?select=*&order=created_at.desc&limit=50` | Daftar notifikasi terbaru |
| `PATCH` | `/notifications?id=eq.{id}` | Tandai satu notifikasi dibaca (`{"is_read": true}`) |
| `PATCH` | `/notifications?is_read=eq.false` | Tandai semua notifikasi dibaca |
| `DELETE` | `/notifications?id=eq.{id}` | Hapus notifikasi |

Contoh body `POST /live_sessions`:

```json
{
  "title": "Kajian Teknologi Informasi",
  "description": "Live mingguan",
  "category": "Edukasi",
  "status": "scheduled",
  "scheduled_at": "2026-12-01T12:00:00.000Z",
  "notify_enabled": true,
  "sound_enabled": true
}
```

Contoh `POST /rpc/live_status` dengan body `{"p_client": "<id-perangkat>"}` menghasilkan:

```json
{ "is_live": true, "session": { "id": "…", "title": "…", "status": "live" }, "viewers": 3, "server_time": "…" }
```

### 2. Supabase Edge Function `tiktok`

Base URL: `https://<project-ref>.supabase.co/functions/v1/tiktok`

| Method | Endpoint | Fungsi |
|---|---|---|
| `GET` | `/status?device={id}` | Status koneksi TikTok perangkat ini |
| `GET` | `/login?device={id}` | Membuat URL login TikTok (OAuth) |
| `GET` | `/callback?code=…&state=…` | *Redirect URI* TikTok: menukar kode dengan token |
| `GET` | `/done?tiktok=ok\|error` | Halaman hasil login |
| `GET` | `/avatar?device={id}` | Foto profil TikTok (proxy) |
| `POST` | `/logout?device={id}` | Memutus koneksi TikTok |

### 3. Basis data (Supabase)

| Objek | Keterangan |
|---|---|
| `live_sessions` | Jadwal/riwayat live; hanya boleh ada satu live berstatus `live` |
| `notifications` | Notifikasi `schedule`, `live`, `info`, `reminder` |
| `live_viewers` | Penonton aktif (diakses hanya lewat `live_status()`) |
| `tiktok_connections`, `tiktok_oauth_states` | Token TikTok — hanya bisa diakses Edge Function |
| Trigger `live_sessions_notify` | Membuat notifikasi saat jadwal dibuat, live dimulai/berakhir |
| Cron `mystreaming-reminders` | Menjalankan `send_due_reminders()` setiap menit |

### 4. Server Node.js lama (opsional, folder `backend/`)

`GET /api/live`, `POST /api/live/start`, `POST /api/live/stop`, `GET /api/tiktok/status`,
`GET /api/tiktok/login`, `GET /api/tiktok/callback`, `GET /api/tiktok/avatar`, `POST /api/tiktok/logout`,
`GET /terms`, `GET /privacy`. Aplikasi versi sekarang tidak lagi memakai server ini; login TikTok sudah dipindah ke
Edge Function.

---

## Menjalankan

**Prasyarat:** Flutter 3.44.6 (Dart 3.12.2), Android SDK 36 + JDK 17 (untuk Android), Google Chrome (untuk web),
Visual Studio "Desktop development with C++" (untuk Windows).

```bash
git clone https://github.com/zidney953-commits/Dashboard-Notifikasi-Live-Streaming-Menggunakan-Kotlin.git
cd Dashboard-Notifikasi-Live-Streaming-Menggunakan-Kotlin
flutter pub get

flutter run -d chrome      # web
flutter run -d windows     # desktop Windows
flutter run                # HP Android (USB debugging aktif)
```

Di Windows bisa juga klik dua kali `JALANKAN_FLUTTER_WINDOWS.bat`. Untuk melihat tampilan ponsel, tablet, dan laptop
sekaligus, jalankan `LIHAT_PREVIEW_PERANGKAT.bat` lalu buka `http://localhost:8765/device_preview.html`.

Aplikasi sudah terhubung ke Supabase proyek MyStreaming. Untuk memakai proyek Supabase sendiri:

1. Buat proyek di [supabase.com](https://supabase.com), lalu jalankan semua file `supabase/migrations/*.sql` secara
   berurutan (SQL Editor atau `supabase db push`).
2. Deploy Edge Function: `supabase functions deploy tiktok --no-verify-jwt`.
3. Isi *Secrets* Edge Function: `TIKTOK_CLIENT_KEY` dan `TIKTOK_CLIENT_SECRET` (dari TikTok for Developers).
4. Di TikTok for Developers → Login Kit, isi Redirect URI:
   `https://<project-ref>.supabase.co/functions/v1/tiktok/callback`. Pada mode Sandbox, tambahkan akun di
   **Target Users**.
5. Jalankan aplikasi dengan alamat proyek sendiri:

```bash
flutter run --dart-define=SUPABASE_URL=https://<project-ref>.supabase.co \
            --dart-define=SUPABASE_KEY=<publishable-key>
```

**Pengujian:**

```bash
flutter analyze
flutter test        # 17 pengujian: model JSON, dashboard, CRUD, validasi, notifikasi, alarm, responsif
```

---

## Build

| Target | Perintah | Hasil |
|---|---|---|
| APK Android | `flutter build apk --release` | `build/app/outputs/flutter-apk/app-release.apk` |
| Web | `flutter build web --release` | `build/web/` |
| Windows | `flutter build windows --release` | `build/windows/x64/runner/Release/` |

Aturan rilis APK:

1. Naikkan angka tengah versi di **`pubspec.yaml`** (`version: 2.B.MMYY+build`, contoh `2.5.1126+6`) dan di
   **`lib/config.dart`** (`appVersion = '2.B.MM,YY'`). Android otomatis menampilkan `2.5.1126` sebagai `2.5.11,26`.
2. Jalankan `flutter build apk --release`.
3. Salin hasilnya menjadi file baru `Aplikasi_MyStreaming/MyStreaming_v<versi>.apk`. APK versi lama tidak ditimpa.
4. Tambahkan baris versi baru di tabel [Download APK](#download-apk).

APK saat ini ditandatangani dengan *debug key*: bisa langsung dipasang di HP, tetapi perlu keystore sendiri sebelum
diunggah ke Google Play.

### Deploy versi web ke GitHub Pages

Versi web dipublikasikan dari branch **`gh-pages`** repo MyStreaming-Apps
(*Settings → Pages → Deploy from a branch → `gh-pages` / root*).

```bash
flutter build web --release --base-href /MyStreaming-Apps/
# Git Bash: tambahkan MSYS_NO_PATHCONV=1 di depan perintah di atas agar path tidak diubah
```

Isi folder `build/web/` (ditambah file kosong `.nojekyll`) di-commit ke branch `gh-pages`, lalu di-push. Situs
diperbarui otomatis dalam 1–2 menit.

---

## Izin Android

| Izin | Kegunaan |
|---|---|
| `INTERNET` | Akses Supabase dan TikTok |
| `POST_NOTIFICATIONS` | Menampilkan notifikasi (Android 13+) |
| `USE_EXACT_ALARM` / `SCHEDULE_EXACT_ALARM` | Alarm pengingat tepat waktu |
| `USE_FULL_SCREEN_INTENT` | Alarm penuh layar saat layar terkunci |
| `SYSTEM_ALERT_WINDOW` | Alarm penuh layar di atas aplikasi lain |
| `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK` | Memutar suara alarm selama 2 menit |
| `RECEIVE_BOOT_COMPLETED` | Memasang ulang alarm setelah HP dinyalakan ulang |
| `VIBRATE`, `WAKE_LOCK` | Getar dan menjaga alarm tetap berbunyi |

---

## Keamanan

- **Client secret TikTok** hanya disimpan sebagai *Secret* Supabase; tidak ada di aplikasi maupun repo.
- File `backend/.env` diabaikan oleh Git — jangan pernah meng-commit file `.env`.
- Kunci Supabase di `lib/config.dart` adalah kunci *publishable* yang memang aman berada di aplikasi; akses data
  dibatasi oleh Row Level Security.

---

## Riwayat versi

| Versi | Perubahan |
|---|---|
| 1.0.0 | Rilis awal: tampilan biru-ungu, tampilan responsif, koneksi TikTok, dashboard realtime, CRUD jadwal ke Supabase *(APK tidak diarsipkan)* |
| 2.1.11,26 | Hapus notifikasi setelah dibaca + konfirmasi; pengingat jadwal dengan pengaturan notifikasi/suara; alarm MP3 di dalam aplikasi; format versi baru *(APK tidak diarsipkan)* |
| 2.2.11,26 | Mulai Live lewat aplikasi TikTok; judul mengikuti TikTok; keterangan sumber data statistik |
| 2.3.11,26 | Alarm pengingat dijadwalkan di sistem Android (muncul di luar aplikasi / layar mati); APK disimpan per versi |
| 2.4.11,26 | Alarm penuh layar di atas aplikasi lain (izin *Tampil di atas aplikasi lain*); halaman alarm penuh layar di aplikasi |
| 2.5.11,26 | Alarm native Android (AlarmManager + foreground service): suara berulang 2 menit, mati saat Matikan/aplikasi dibuka, penuh layar di layar kunci dan di atas aplikasi lain, alarm dipasang ulang setelah restart |

---

<p align="center">© 2026 Kelompok 3 (B3) — Mobile Programming, UIN Maulana Malik Ibrahim Malang</p>

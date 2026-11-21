# MyStreaming

Aplikasi **Dashboard Notifikasi Live Streaming** berbasis **Flutter (Dart)** untuk Android.

## Fitur
- Dashboard dengan kartu live (status LIVE berkedip, jumlah penonton, waktu mulai)
- Ringkasan statistik dan notifikasi terbaru
- Halaman notifikasi: badge jumlah belum dibaca, tandai dibaca, geser untuk hapus (bisa diurungkan)
- Halaman detail live streaming
- Pengaturan: tema Sistem/Terang/Gelap, notifikasi & suara, status koneksi backend/TikTok
- Simulasi notifikasi masuk (pengganti FCM untuk sementara)

## Struktur
```
lib/
  main.dart                 # root app + bottom navigation
  theme/app_theme.dart      # warna, tema terang & gelap
  models/                   # LiveStream, AppNotification
  screens/                  # home, notifications, live_detail, settings
  widgets/                  # StatusBadge, StatCard, NotificationTile, dll.
  utils/time_format.dart    # "5 menit lalu", "1,3 rb"
backend/server.js           # API Express (status TikTok, OAuth awal)
```

## Menjalankan
```bash
flutter pub get
flutter run
```
Jangan jalankan dengan `dart lib/main.dart`; gunakan `flutter run` dari folder yang berisi `pubspec.yaml`.

## Backend (opsional)
```bash
cd backend
npm install
node server.js
```
Di HP, `localhost` berarti HP itu sendiri. Default aplikasi memakai `http://10.0.2.2:3000` (laptop dilihat dari emulator).
Untuk HP asli, sambungkan HP & laptop ke Wi-Fi yang sama lalu build dengan IP laptop:
```bash
flutter build apk --release --dart-define=BACKEND_URL=http://192.168.x.x:3000
```

## Membuat APK
```bash
flutter build apk --release
```
Hasil: `build/app/outputs/flutter-apk/app-release.apk`.

Catatan: APK masih ditandatangani dengan debug key — cukup untuk dipasang langsung di HP,
tetapi perlu keystore sendiri sebelum diunggah ke Play Store.

## Tahap berikutnya
- Firebase Cloud Messaging (FCM) untuk push notification nyata
- Ambil data live streaming secara real-time dari backend

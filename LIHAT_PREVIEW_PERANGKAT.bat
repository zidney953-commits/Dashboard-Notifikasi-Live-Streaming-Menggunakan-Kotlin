@echo off
REM ============================================================
REM  MyStreaming - Preview tampilan HP, Tablet, dan Laptop
REM  1. Build versi web
REM  2. Jalankan server lokal di http://localhost:8765
REM  3. Buka halaman pilihan perangkat di browser
REM ============================================================
cd /d "%~dp0"

echo [1/3] Membangun versi web MyStreaming...
call flutter build web --release
if errorlevel 1 (
  echo Gagal build web. Pastikan Flutter terpasang dan jalankan "flutter doctor".
  pause
  exit /b 1
)

echo [2/3] Membuka browser...
start "" "http://localhost:8765/device_preview.html"

echo [3/3] Server berjalan di http://localhost:8765  (tutup jendela ini untuk berhenti)
where python >nul 2>nul
if %errorlevel%==0 (
  python -m http.server 8765 --directory build\web
) else (
  echo Python tidak ditemukan. Memakai server bawaan Dart...
  call dart pub global activate dhttpd
  call dart pub global run dhttpd --path build\web --port 8765
)

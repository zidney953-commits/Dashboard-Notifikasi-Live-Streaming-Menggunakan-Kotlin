import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/live_session.dart';
import '../theme/app_theme.dart';
import 'live_controller.dart';
import 'session_controller.dart';

/// Alur "Mulai Live" lewat TikTok (GetX).
///
/// API TikTok tidak mengizinkan aplikasi lain memulai live atau membaca
/// status live. Karena itu alurnya:
/// 1. Pengguna mengisi judul (sama dengan judul live di TikTok).
/// 2. MyStreaming membuka aplikasi TikTok → pengguna mulai live di sana.
/// 3. Saat kembali ke MyStreaming, aplikasi bertanya "Sudah live di TikTok?".
/// 4. Jika ya, live di MyStreaming berjalan (dashboard realtime aktif).
class TikTokLiveController extends GetxController with WidgetsBindingObserver {
  final bool autoLoad;

  TikTokLiveController({this.autoLoad = true});

  /// Live yang sedang menunggu dimulai di TikTok.
  final pending = Rxn<LiveSession>();
  final busy = false.obs;

  static const _prefKey = 'pending_tiktok_live';

  /// Alamat untuk membuka aplikasi TikTok (dicoba berurutan).
  /// snssdk1180 = TikTok (Asia/Indonesia), snssdk1233 = TikTok global.
  static const _tiktokUris = [
    'snssdk1180://',
    'snssdk1233://',
    'tiktok://',
    'https://www.tiktok.com/',
  ];

  bool _leftApp = false;
  bool _asking = false;

  LiveController get _live => Get.find<LiveController>();

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    if (autoLoad) _restore();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    super.onClose();
  }

  // Kembali dari TikTok → tanyakan apakah live sudah dimulai.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _leftApp) {
      _leftApp = false;
      if (pending.value != null) askConfirm();
    }
  }

  /// Menyiapkan live lalu membuka TikTok. Mengembalikan pesan untuk pengguna.
  Future<String> prepare(LiveSession session) async {
    if (_live.isLive) return 'Masih ada live yang sedang berjalan.';
    if (!_live.tiktokConnected) {
      return 'Hubungkan akun TikTok terlebih dahulu di menu Pengaturan.';
    }
    _setPending(session);
    final opened = await openTikTok();
    return opened
        ? 'Mulai live di TikTok dengan judul "${session.title}", '
              'lalu kembali ke MyStreaming.'
        : 'Aplikasi TikTok tidak terbuka. Buka TikTok secara manual, mulai '
              'live, lalu tekan "Sudah live di TikTok".';
  }

  /// Membuka aplikasi TikTok (atau situsnya jika aplikasi tidak ada).
  Future<bool> openTikTok() async {
    for (final uri in _tiktokUris) {
      try {
        final ok = await launchUrl(
          Uri.parse(uri),
          mode: LaunchMode.externalApplication,
        ).timeout(const Duration(seconds: 3), onTimeout: () => false);
        if (ok) {
          _leftApp = true;
          return true;
        }
      } catch (_) {
        // Skema tidak dikenali / plugin tidak tersedia: coba berikutnya.
      }
    }
    return false;
  }

  /// Pop up "Sudah live di TikTok?".
  Future<void> askConfirm() async {
    final s = pending.value;
    if (_asking || s == null) return;
    _asking = true;
    final answer = await Get.dialog<String>(
      _ConfirmLiveDialog(title: s.title),
      barrierDismissible: false,
    );
    _asking = false;
    if (answer == 'yes') {
      final error = await confirm();
      if (error != null) Get.snackbar('Gagal memulai', error);
    } else if (answer == 'cancel') {
      cancel();
    }
  }

  /// Live di TikTok sudah berjalan → jalankan live di MyStreaming.
  Future<String?> confirm() async {
    final s = pending.value;
    if (s == null) return null;
    busy.value = true;
    try {
      final error = await _live.startLive(s);
      if (error == null) _setPending(null);
      if (Get.isRegistered<SessionController>()) {
        await Get.find<SessionController>().fetch();
      }
      return error;
    } finally {
      busy.value = false;
    }
  }

  void cancel() => _setPending(null);

  // ---- simpan agar tetap ada jika aplikasi ditutup Android saat di TikTok ----
  void _setPending(LiveSession? s) {
    pending.value = s;
    _save(s);
  }

  Future<void> _save(LiveSession? s) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (s == null) {
        await prefs.remove(_prefKey);
      } else {
        await prefs.setString(
          _prefKey,
          jsonEncode({'id': s.id, ...s.toJson()}),
        );
      }
    } catch (_) {}
  }

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw == null) return;
      pending.value = LiveSession.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {}
  }
}

class _ConfirmLiveDialog extends StatelessWidget {
  final String title;
  const _ConfirmLiveDialog({required this.title});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      icon: const Icon(Icons.sensors_rounded, color: AppColors.live, size: 36),
      title: const Text('Sudah live di TikTok?'),
      content: Text(
        'Jika live "$title" sudah berjalan di TikTok, tekan "Ya, sudah live" '
        'agar dashboard MyStreaming ikut berjalan.',
      ),
      actions: [
        TextButton(
          onPressed: () => Get.back(result: 'cancel'),
          child: const Text('Batalkan'),
        ),
        TextButton(
          onPressed: () => Get.back(result: 'later'),
          child: const Text('Belum'),
        ),
        FilledButton(
          onPressed: () => Get.back(result: 'yes'),
          child: const Text('Ya, sudah live'),
        ),
      ],
    );
  }
}

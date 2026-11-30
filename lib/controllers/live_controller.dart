import 'dart:async';
import 'dart:math';

import 'package:get/get.dart';

import '../models/live_session.dart';
import '../models/live_stream.dart';
import '../services/supabase_api.dart';
import 'notification_controller.dart';
import 'tiktok_controller.dart';
import 'session_controller.dart';

/// State live yang sedang berjalan (GetX).
///
/// Memanggil REST API `rpc/live_status` setiap [interval] (polling) untuk
/// membaca live aktif dan jumlah penonton, sekaligus mengukur latensi
/// pembaruan (waktu pulang-pergi tiap permintaan).
class LiveController extends GetxController {
  final SupabaseApi api;
  final Duration interval;
  final bool autoStart;

  LiveController({
    required this.api,
    this.interval = const Duration(seconds: 1),
    this.autoStart = true,
  });

  /// Identitas perangkat ini (dihitung sebagai satu penonton).
  final String clientId = _randomId();

  // ---- state reaktif ----
  final loaded = false.obs;
  final reachable = false.obs;
  final session = Rxn<LiveSession>();
  final viewers = 0.obs;
  final peakViewers = 0.obs;
  final latencyMs = 0.obs;
  final isBusy = false.obs;
  final errorMessage = RxnString();

  DateTime? _startedLocal;
  Timer? _timer;
  bool _fetching = false;

  bool get isLive => session.value != null;

  /// Waktu mulai live menurut jam perangkat (sudah dikoreksi jam server).
  DateTime? get startedAtLocal => _startedLocal;

  /// Durasi live berjalan (dihitung saat dibaca).
  Duration get duration => _startedLocal == null
      ? Duration.zero
      : DateTime.now().difference(_startedLocal!);

  @override
  void onInit() {
    super.onInit();
    if (autoStart) startPolling();
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }

  void startPolling() {
    _timer?.cancel();
    refreshStatus();
    _timer = Timer.periodic(interval, (_) => refreshStatus());
  }

  /// Membaca status live terbaru dari REST API.
  Future<void> refreshStatus() async {
    if (_fetching) return;
    _fetching = true;
    final wasLive = isLive;
    final watch = Stopwatch()..start();
    try {
      final data = await api.liveStatus(clientId);
      watch.stop();
      latencyMs.value = watch.elapsedMilliseconds;
      reachable.value = true;
      errorMessage.value = null;

      if (data['is_live'] == true && data['session'] != null) {
        final s = LiveSession.fromJson(data['session'] as Map<String, dynamic>);
        final serverTime =
            DateTime.tryParse(data['server_time']?.toString() ?? '') ??
            DateTime.now();
        final elapsed = s.startedAt == null
            ? Duration.zero
            : serverTime.difference(s.startedAt!);
        _startedLocal = DateTime.now().subtract(elapsed);

        final old = session.value;
        if (old == null ||
            old.id != s.id ||
            old.title != s.title ||
            old.description != s.description ||
            old.category != s.category) {
          session.value = s;
        }
        viewers.value = (data['viewers'] as num?)?.toInt() ?? 0;
        peakViewers.value = s.peakViewers;
      } else {
        session.value = null;
        _startedLocal = null;
        viewers.value = 0;
        peakViewers.value = 0;
      }
    } on ApiException catch (e) {
      reachable.value = false;
      errorMessage.value = e.message;
    } finally {
      loaded.value = true;
      _fetching = false;
    }

    // Live dimulai/berakhir: muat ulang daftar jadwal & notifikasi.
    if (wasLive != isLive) {
      if (Get.isRegistered<SessionController>()) {
        Get.find<SessionController>().fetch();
      }
      if (Get.isRegistered<NotificationController>()) {
        Get.find<NotificationController>().fetch();
      }
    }
  }

  /// Live hanya boleh dimulai jika akun TikTok sudah terhubung.
  bool get tiktokConnected =>
      Get.isRegistered<TikTokController>() &&
      Get.find<TikTokController>().connected;

  /// Memulai live: sesi baru (id kosong) dibuat, sesi terjadwal diubah statusnya.
  /// Mengembalikan pesan error, atau null jika berhasil.
  Future<String?> startLive(LiveSession s) async {
    if (isLive) return 'Masih ada live yang sedang berjalan.';
    if (!tiktokConnected) {
      return 'Hubungkan akun TikTok terlebih dahulu di menu Pengaturan.';
    }
    isBusy.value = true;
    try {
      final live = s.copyWith(status: LiveStatus.live);
      if (s.id == null) {
        await api.createSession(live);
      } else {
        await api.updateSession(live);
      }
      await refreshStatus();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } finally {
      isBusy.value = false;
    }
  }

  /// Mengakhiri live yang sedang berjalan.
  Future<String?> endLive() async {
    final s = session.value;
    if (s == null) return null;
    isBusy.value = true;
    try {
      await api.updateSession(s.copyWith(status: LiveStatus.ended));
      await refreshStatus();
      return null;
    } on ApiException catch (e) {
      return e.message;
    } finally {
      isBusy.value = false;
    }
  }

  /// Ringkasan untuk tampilan detail & sidebar.
  LiveStream get snapshot {
    final s = session.value;
    return LiveStream(
      id: s?.id?.substring(0, 8).toUpperCase() ?? '-',
      title: s?.title ?? 'Belum memulai live',
      channel: s?.category ?? 'MyStreaming',
      thumbnail: '',
      startedAt: _startedLocal == null ? '-' : _clock(_startedLocal!),
      viewers: viewers.value,
      isLive: s != null,
      description: s == null
          ? 'Mulai live dari dashboard untuk menampilkan informasi siaran.'
          : (s.description.isEmpty ? 'Tidak ada deskripsi.' : s.description),
    );
  }

  static String _clock(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}.${t.minute.toString().padLeft(2, '0')}';

  static String _randomId() {
    final r = Random();
    return List.generate(12, (_) => r.nextInt(36).toRadixString(36)).join();
  }
}

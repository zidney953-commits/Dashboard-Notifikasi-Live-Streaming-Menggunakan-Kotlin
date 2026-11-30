import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/live_session.dart';
import '../utils/time_format.dart';

/// Isi alarm yang sedang berbunyi.
class AlarmPayload {
  final String? sessionId;
  final String title;
  final String body;

  const AlarmPayload({this.sessionId, required this.title, required this.body});

  static AlarmPayload? fromMap(Object? raw) {
    if (raw is! Map) return null;
    return AlarmPayload(
      sessionId: raw['session_id']?.toString(),
      title: (raw['title'] ?? 'Waktunya live!').toString(),
      body: (raw['body'] ?? '').toString(),
    );
  }
}

/// Alarm jadwal live yang dijalankan oleh kode Android sendiri
/// (`android/.../AlarmSystem.kt`), bukan di dalam Flutter:
///
/// - AlarmManager membunyikan alarm tepat waktu walau aplikasi ditutup.
/// - Suara MP3 MyStreaming berulang selama 2 menit, lalu berhenti sendiri.
/// - Tampil PENUH LAYAR di mana saja: di atas WhatsApp/TikTok/YouTube
///   (izin "Tampil di atas aplikasi lain") dan saat layar mati/terkunci.
/// - Mati saat tombol Matikan ditekan atau MyStreaming dibuka.
class SystemAlarmService {
  SystemAlarmService._();
  static final instance = SystemAlarmService._();

  static const _native = MethodChannel('mystreaming/alarm');

  /// ID alarm uji coba dari menu Pengaturan.
  static const testId = 999999;

  bool _ready = false;

  /// Alarm berbunyi saat MyStreaming sedang dibuka → pop up di aplikasi.
  void Function(AlarmPayload payload)? onRing;

  /// Alarm berhenti (Matikan di notifikasi / 2 menit habis).
  VoidCallback? onStopped;

  /// MyStreaming dibuka dari alarm.
  VoidCallback? onOpenedFromAlarm;

  /// Aplikasi baru saja dibuka dari alarm (sebelum controller siap).
  bool launchedFromAlarm = false;

  bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  bool get ready => _ready;

  Future<void> init() async {
    if (!supported || _ready) return;
    try {
      _native.setMethodCallHandler((call) async {
        switch (call.method) {
          case 'ring':
            final p = AlarmPayload.fromMap(call.arguments);
            if (p != null) onRing?.call(p);
          case 'stopped':
            onStopped?.call();
          case 'openedFromAlarm':
            onOpenedFromAlarm?.call();
        }
      });
      launchedFromAlarm =
          await _native.invokeMethod<bool>('takeLaunchFromAlarm') ?? false;
      _ready = true;
    } catch (e) {
      debugPrint('Alarm sistem tidak tersedia: $e');
    }
  }

  /// Meminta izin notifikasi & layar penuh (layar penuh: sekali saja).
  Future<void> requestPermissions() async {
    if (!_ready) return;
    try {
      await _native.invokeMethod('requestNotificationPermission');
      final fsiOk =
          await _native.invokeMethod<bool>('canUseFullScreenIntent') ?? true;
      if (!fsiOk) {
        final prefs = await SharedPreferences.getInstance();
        if (prefs.getBool('fsi_asked') != true) {
          await prefs.setBool('fsi_asked', true);
          await _native.invokeMethod('requestFullScreenIntent');
        }
      }
    } catch (e) {
      debugPrint('Izin alarm gagal: $e');
    }
  }

  /// Izin "Tampil di atas aplikasi lain" sudah diberikan?
  Future<bool> canShowFullScreen() async {
    if (!_ready) return false;
    try {
      return await _native.invokeMethod<bool>('canDrawOverlays') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Membuka halaman izin "Tampil di atas aplikasi lain".
  Future<void> openFullScreenSettings() async {
    try {
      await _native.invokeMethod('requestOverlay');
    } catch (_) {}
  }

  /// ID alarm yang stabil untuk satu jadwal.
  static int idFor(String sessionId) {
    var h = 7;
    for (final c in sessionId.codeUnits) {
      h = (h * 31 + c) & 0x3fffffff;
    }
    return h == testId ? h + 1 : h;
  }

  Map<String, Object?> _alarm({
    required int id,
    required DateTime at,
    required String title,
    required String body,
    required bool sound,
    String? session,
  }) => {
    'id': id,
    'at': at.millisecondsSinceEpoch,
    'title': title,
    'body': body,
    'session': session,
    'sound': sound,
  };

  /// Menyamakan alarm di HP dengan daftar jadwal terbaru.
  Future<void> sync(
    List<LiveSession> sessions, {
    required bool enabled,
    required bool sound,
  }) async {
    if (!_ready) return;
    final now = DateTime.now();
    final alarms = <Map<String, Object?>>[];
    if (enabled) {
      for (final s in sessions) {
        final at = s.scheduledAt;
        if (s.id == null ||
            s.status != LiveStatus.scheduled ||
            !s.notifyEnabled ||
            at == null ||
            !at.isAfter(now)) {
          continue;
        }
        alarms.add(
          _alarm(
            id: idFor(s.id!),
            at: at,
            title: 'Waktunya live!',
            body:
                '"${s.title}" dijadwalkan pukul ${formatClock(at)}. '
                'Ayo mulai live sekarang.',
            sound: sound && s.soundEnabled,
            session: s.id,
          ),
        );
      }
    }
    try {
      await _native.invokeMethod('sync', {'alarms': alarms});
    } catch (e) {
      debugPrint('Sinkron alarm gagal: $e');
    }
  }

  /// Alarm uji coba beberapa detik lagi (menu Pengaturan).
  Future<bool> scheduleTest({
    required bool sound,
    Duration after = const Duration(seconds: 10),
  }) async {
    if (!_ready) return false;
    try {
      await _native.invokeMethod(
        'schedule',
        _alarm(
          id: testId,
          at: DateTime.now().add(after),
          title: 'Tes alarm MyStreaming',
          body: 'Alarm berfungsi! Seperti inilah pengingat jadwal live.',
          sound: sound,
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Tes alarm gagal: $e');
      return false;
    }
  }

  /// Mematikan alarm yang sedang berbunyi.
  Future<void> stop() async {
    if (!_ready) return;
    try {
      await _native.invokeMethod('stop');
    } catch (_) {}
  }
}

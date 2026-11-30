import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/app_notification.dart';
import '../models/live_session.dart';
import '../services/system_alarm_service.dart';
import '../theme/app_theme.dart';
import 'app_controllers.dart';
import 'notification_controller.dart';
import 'session_controller.dart';

/// Satu alarm yang akan ditampilkan sebagai pop up.
class _Alarm {
  final String? sessionId;
  final String title;
  final String message;
  final bool playSound;
  final AppNotification? notification;

  const _Alarm({
    required this.sessionId,
    required this.title,
    required this.message,
    this.playSound = false,
    this.notification,
  });
}

/// Alarm pengingat jadwal live (GetX).
///
/// - Android: alarm dijalankan kode Android sendiri ([SystemAlarmService]):
///   penuh layar & berbunyi di mana saja (aplikasi lain, layar mati),
///   suara berulang 2 menit, mati saat Matikan ditekan / aplikasi dibuka.
///   Jika alarm berbunyi saat MyStreaming sedang dibuka, pop up penuh layar
///   tampil di dalam aplikasi.
/// - Platform lain (web/desktop): pop up + suara MP3 di dalam aplikasi saat
///   notifikasi pengingat dari database masuk.
class AlarmController extends GetxController {
  static const soundAsset = 'sounds/mystreaming.mp3';
  static const _prefKey = 'alarmed_notifications';

  /// Pengingat yang lebih lama dari ini tidak dibunyikan lagi.
  static const maxAge = Duration(minutes: 15);

  /// Suara alarm berhenti sendiri setelah durasi ini.
  static const ringFor = Duration(minutes: 2);

  final _alarmed = <String>{};
  final _handledSessions = <String>{};
  final _queue = <_Alarm>[];
  bool _showing = false;
  bool _loaded = false;
  AudioPlayer? _player;
  Timer? _stopTimer;
  Worker? _worker;

  final _workers = <Worker>[];

  NotificationController get _notifications =>
      Get.find<NotificationController>();
  SettingsController get _settings => Get.find<SettingsController>();
  SystemAlarmService get _system => SystemAlarmService.instance;

  @override
  void onInit() {
    super.onInit();
    _loadAlarmed().then((_) {
      _loaded = true;
      check(_notifications.items);
    });
    _worker = ever<List<AppNotification>>(_notifications.items, check);

    // Alarm sistem Android: ikuti daftar jadwal & pengaturan.
    if (_system.ready) {
      _system.onRing = _ringInApp;
      _system.onStopped = _closeIfOpen;
      _system.onOpenedFromAlarm = () => Get.find<NavController>().go(1);
      if (Get.isRegistered<SessionController>()) {
        final sessions = Get.find<SessionController>().sessions;
        _workers.add(ever<List<LiveSession>>(sessions, (_) => syncSystem()));
      }
      _workers.add(ever(_settings.notificationsEnabled, (_) => syncSystem()));
      _workers.add(ever(_settings.soundEnabled, (_) => syncSystem()));
    }
  }

  @override
  void onReady() {
    super.onReady();
    if (!_system.ready) return;
    _system.requestPermissions().then((_) async {
      await syncSystem();
      await _askFullScreenOnce();
    });
    // Dibuka dari alarm → langsung ke tab Jadwal (alarm sudah mati).
    if (_system.launchedFromAlarm) {
      _system.launchedFromAlarm = false;
      Get.find<NavController>().go(1);
    }
  }

  /// Menjelaskan & meminta izin alarm penuh layar (sekali saja).
  Future<void> _askFullScreenOnce() async {
    if (await _system.canShowFullScreen()) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (prefs.getBool('overlay_asked') == true) return;
      await prefs.setBool('overlay_asked', true);
    } catch (_) {
      return;
    }
    final yes = await Get.dialog<bool>(
      AlertDialog(
        icon: const Icon(Icons.fullscreen_rounded, size: 36),
        title: const Text('Alarm penuh layar'),
        content: const Text(
          'Agar alarm jadwal live tampil PENUH LAYAR walau kamu sedang '
          'membuka WhatsApp, TikTok, YouTube, dan lainnya, izinkan '
          'MyStreaming "Tampil di atas aplikasi lain".',
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(result: false),
            child: const Text('Nanti'),
          ),
          FilledButton(
            onPressed: () => Get.back(result: true),
            child: const Text('Izinkan'),
          ),
        ],
      ),
    );
    if (yes == true) await _system.openFullScreenSettings();
  }

  /// Mendaftarkan ulang alarm sistem sesuai jadwal terbaru.
  Future<void> syncSystem() async {
    if (!_system.ready || !Get.isRegistered<SessionController>()) return;
    await _system.sync(
      Get.find<SessionController>().sessions.toList(),
      enabled: _settings.notificationsEnabled.value,
      sound: _settings.soundEnabled.value,
    );
  }

  /// Alarm Android berbunyi saat MyStreaming sedang dibuka.
  void _ringInApp(AlarmPayload p) {
    final id = p.sessionId;
    if (id != null) _handledSessions.add(id);
    _queue.add(_Alarm(sessionId: id, title: p.title, message: p.body));
    _showNext();
  }

  /// Alarm Android berhenti sendiri (2 menit / Matikan di notifikasi).
  void _closeIfOpen() {
    if (_showing && (Get.isDialogOpen ?? false)) {
      Get.back(result: 'stopped');
    }
  }

  @override
  void onClose() {
    _worker?.dispose();
    for (final w in _workers) {
      w.dispose();
    }
    _stopSound();
    _player?.dispose();
    super.onClose();
  }

  Future<void> _loadAlarmed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      _alarmed.addAll(prefs.getStringList(_prefKey) ?? const []);
    } catch (_) {}
  }

  Future<void> _saveAlarmed() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Simpan 100 terakhir saja.
      final list = _alarmed.toList();
      await prefs.setStringList(
        _prefKey,
        list.length > 100 ? list.sublist(list.length - 100) : list,
      );
    } catch (_) {}
  }

  /// Memeriksa notifikasi pengingat yang baru dan belum dibunyikan.
  void check(List<AppNotification> items) {
    if (!_loaded) return;
    final now = DateTime.now();
    var changed = false;
    for (final n in items.reversed) {
      if (n.type != NotificationType.reminder || n.isRead) continue;
      if (_alarmed.contains(n.id)) continue;
      _alarmed.add(n.id);
      changed = true;
      if (now.difference(n.createdAt) > maxAge) continue;
      // Android: alarm & pop up sudah ditangani sistem alarm Android.
      if (_system.ready) continue;
      // Sudah ditampilkan lewat alarm sistem untuk jadwal yang sama.
      final sid = n.sessionId;
      if (sid != null && _handledSessions.contains(sid)) continue;
      if (sid != null) _handledSessions.add(sid);
      if (_settings.notificationsEnabled.value) {
        _queue.add(
          _Alarm(
            sessionId: sid,
            title: n.title,
            message: n.message,
            playSound: n.playSound,
            notification: n,
          ),
        );
      }
    }
    if (changed) _saveAlarmed();
    _showNext();
  }

  Future<void> _showNext() async {
    if (_showing || _queue.isEmpty) return;
    _showing = true;
    final a = _queue.removeAt(0);
    // Di Android suara berasal dari alarm sistem; di platform lain dari app.
    if (!_system.ready && _settings.soundEnabled.value && a.playSound) {
      _playSound();
    }

    final action = await Get.dialog<String>(
      AlarmDialog(title: a.title, message: a.message),
      barrierDismissible: false,
      useSafeArea: false,
    );
    _stopSound();
    if (action != 'stopped') await _system.stop();
    final n = a.notification ?? _findReminder(a.sessionId);
    if (n != null) await _notifications.markRead(n);
    if (action == 'jadwal') Get.find<NavController>().go(1);
    _showing = false;
    _showNext();
  }

  AppNotification? _findReminder(String? sessionId) {
    if (sessionId == null) return null;
    for (final n in _notifications.items) {
      if (n.type == NotificationType.reminder && n.sessionId == sessionId) {
        return n;
      }
    }
    return null;
  }

  Future<void> _playSound() async {
    try {
      _player ??= AudioPlayer();
      await _player!.setReleaseMode(ReleaseMode.loop);
      await _player!.play(AssetSource(soundAsset));
      _stopTimer?.cancel();
      _stopTimer = Timer(ringFor, _stopSound);
    } catch (_) {
      // Pemutar suara tidak tersedia (mis. saat pengujian).
    }
  }

  void _stopSound() {
    _stopTimer?.cancel();
    _stopTimer = null;
    try {
      _player?.stop();
    } catch (_) {}
  }
}

/// Pop up seperti alarm saat waktu jadwal live tiba.
class AlarmDialog extends StatefulWidget {
  final String title;
  final String message;

  const AlarmDialog({super.key, required this.title, required this.message});

  @override
  State<AlarmDialog> createState() => _AlarmDialogState();
}

class _AlarmDialogState extends State<AlarmDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ring = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 500),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    const white = Colors.white;
    return PopScope(
      canPop: false,
      // Pop up alarm memenuhi seluruh layar HP.
      child: Dialog.fullscreen(
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: const BoxDecoration(gradient: AppColors.heroGradient),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(28, 24, 28, 28),
              child: Column(
                children: [
                  const Spacer(),
                  RotationTransition(
                    turns: Tween(begin: -0.03, end: 0.03).animate(_ring),
                    child: Container(
                      width: 140,
                      height: 140,
                      decoration: BoxDecoration(
                        color: white.withValues(alpha: 0.18),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.alarm_rounded,
                        color: white,
                        size: 76,
                      ),
                    ),
                  ),
                  const SizedBox(height: 28),
                  Text(
                    TimeOfDay.now().format(context),
                    style: theme.textTheme.displayLarge?.copyWith(
                      color: white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    widget.title,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.message,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: white.withValues(alpha: 0.88),
                    ),
                  ),
                  const Spacer(),
                  SizedBox(
                    width: double.infinity,
                    height: 64,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: white,
                        foregroundColor: AppColors.indigo,
                        textStyle: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      onPressed: () => Get.back(result: 'matikan'),
                      icon: const Icon(Icons.alarm_off_rounded),
                      label: const Text('Matikan'),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: white,
                        side: BorderSide(
                          color: white.withValues(alpha: 0.8),
                          width: 2,
                        ),
                      ),
                      onPressed: () => Get.back(result: 'jadwal'),
                      child: const Text('Lihat jadwal'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

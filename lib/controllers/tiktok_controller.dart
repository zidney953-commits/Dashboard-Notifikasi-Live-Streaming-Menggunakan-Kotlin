import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:get/get.dart';

import '../services/tiktok_service.dart';

/// Koneksi akun TikTok (GetX), lewat backend Node.js + TikTok Login Kit.
class TikTokController extends GetxController with WidgetsBindingObserver {
  final TikTokService service;
  final bool autoLoad;

  TikTokController({required this.service, this.autoLoad = true});

  final user = Rxn<TikTokUser>();
  final checking = false.obs;
  final backendReachable = false.obs;
  final waitingLogin = false.obs;
  final busy = false.obs;
  final statusMessage = 'Memeriksa status koneksi...'.obs;

  Timer? _poll;
  DateTime? _waitStarted;

  bool get connected => user.value != null;

  String avatarUrl(TikTokUser u) => service.avatarUrl(u);

  @override
  void onInit() {
    super.onInit();
    WidgetsBinding.instance.addObserver(this);
    if (autoLoad) checkStatus();
  }

  @override
  void onClose() {
    WidgetsBinding.instance.removeObserver(this);
    _poll?.cancel();
    super.onClose();
  }

  // Saat kembali dari browser (Android/desktop), langsung periksa status.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && waitingLogin.value) {
      checkStatus(silent: true);
    }
  }

  /// Mengembalikan true jika baru saja berhasil terhubung.
  Future<bool> checkStatus({bool silent = false}) async {
    if (!silent) {
      checking.value = true;
      statusMessage.value = 'Memeriksa status koneksi...';
    }
    final result = await service.status();
    checking.value = false;
    backendReachable.value = result.backendReachable;
    user.value = result.user;
    statusMessage.value = result.message;
    if (result.connected && waitingLogin.value) {
      stopWaiting();
      return true;
    }
    return false;
  }

  /// Membuka halaman login TikTok. Mengembalikan pesan error atau null.
  Future<String?> connect() async {
    busy.value = true;
    try {
      await service.startLogin();
      waitingLogin.value = true;
      _waitStarted = DateTime.now();
      _poll?.cancel();
      _poll = Timer.periodic(const Duration(seconds: 3), (_) {
        final started = _waitStarted;
        if (started != null &&
            DateTime.now().difference(started) > const Duration(minutes: 5)) {
          stopWaiting();
          return;
        }
        checkStatus(silent: true);
      });
      return null;
    } catch (e) {
      return e.toString().replaceFirst('Exception: ', '');
    } finally {
      busy.value = false;
    }
  }

  void stopWaiting() {
    _poll?.cancel();
    _poll = null;
    waitingLogin.value = false;
  }

  Future<String?> disconnect() async {
    busy.value = true;
    try {
      await service.logout();
      return null;
    } catch (_) {
      return 'Gagal memutus koneksi. Periksa backend.';
    } finally {
      busy.value = false;
      await checkStatus(silent: true);
    }
  }
}

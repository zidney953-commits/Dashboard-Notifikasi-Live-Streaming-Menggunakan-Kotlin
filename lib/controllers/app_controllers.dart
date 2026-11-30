import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Tab yang sedang dibuka (GetX).
class NavController extends GetxController {
  final index = 0.obs;

  void go(int i) => index.value = i;
}

/// Mode tema Sistem / Terang / Gelap (GetX).
class ThemeController extends GetxController {
  final mode = ThemeMode.system.obs;

  void setMode(ThemeMode m) => mode.value = m;
}

/// Pengaturan notifikasi (GetX), disimpan di perangkat.
///
/// - [notificationsEnabled]: pop up alarm saat waktu jadwal live tiba.
/// - [soundEnabled]: alarm berbunyi (file MP3 bawaan aplikasi).
class SettingsController extends GetxController {
  final notificationsEnabled = true.obs;
  final soundEnabled = true.obs;

  static const _kNotif = 'notifications_enabled';
  static const _kSound = 'sound_enabled';

  @override
  void onInit() {
    super.onInit();
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      notificationsEnabled.value = prefs.getBool(_kNotif) ?? true;
      soundEnabled.value = prefs.getBool(_kSound) ?? true;
    } catch (_) {
      // Penyimpanan tidak tersedia: pakai nilai bawaan.
    }
  }

  Future<void> _save(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {}
  }

  void setNotifications(bool v) {
    notificationsEnabled.value = v;
    _save(_kNotif, v);
  }

  void setSound(bool v) {
    soundEnabled.value = v;
    _save(_kSound, v);
  }
}

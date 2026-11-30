import 'dart:async';

import 'package:get/get.dart';

import '../models/app_notification.dart';
import '../services/supabase_api.dart';

/// Notifikasi (GetX) dari tabel `notifications` di Supabase.
///
/// Notifikasi dibuat otomatis oleh database saat jadwal dibuat atau live
/// dimulai/berakhir; aplikasi membaca, menandai dibaca, dan menghapusnya.
class NotificationController extends GetxController {
  final SupabaseApi api;
  final bool autoStart;
  final Duration interval;

  NotificationController({
    required this.api,
    this.autoStart = true,
    this.interval = const Duration(seconds: 5),
  });

  final items = <AppNotification>[].obs;
  final isLoading = false.obs;
  final errorMessage = RxnString();
  Timer? _timer;

  int get unreadCount => items.where((n) => !n.isRead).length;

  @override
  void onInit() {
    super.onInit();
    if (autoStart) {
      fetch(showLoading: true);
      _timer = Timer.periodic(interval, (_) => fetch());
    }
  }

  @override
  void onClose() {
    _timer?.cancel();
    super.onClose();
  }

  Future<void> fetch({bool showLoading = false}) async {
    if (showLoading) isLoading.value = true;
    try {
      // Pengingat jadwal dibuat dulu (abaikan jika gagal), lalu dibaca.
      try {
        await api.sendDueReminders();
      } on ApiException catch (_) {}
      items.assignAll(await api.fetchNotifications());
      errorMessage.value = null;
    } on ApiException catch (e) {
      errorMessage.value = e.message;
    } finally {
      isLoading.value = false;
    }
  }

  Future<String?> markRead(AppNotification n) async {
    if (n.isRead) return null;
    n.isRead = true;
    items.refresh();
    try {
      await api.markNotificationRead(n.id);
      return null;
    } on ApiException catch (e) {
      n.isRead = false;
      items.refresh();
      return e.message;
    }
  }

  Future<String?> markAllRead() async {
    try {
      await api.markAllNotificationsRead();
      for (final n in items) {
        n.isRead = true;
      }
      items.refresh();
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  Future<String?> remove(AppNotification n) async {
    try {
      await api.deleteNotification(n.id);
      items.removeWhere((x) => x.id == n.id);
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }
}

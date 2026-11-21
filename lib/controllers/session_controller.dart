import 'package:get/get.dart';

import '../models/live_session.dart';
import '../services/supabase_api.dart';
import 'live_controller.dart';

/// CRUD jadwal & riwayat live (GetX) melalui REST API Supabase.
class SessionController extends GetxController {
  final SupabaseApi api;
  final bool autoLoad;

  SessionController({required this.api, this.autoLoad = true});

  // ---- state reaktif ----
  final sessions = <LiveSession>[].obs;
  final isLoading = false.obs;
  final isSaving = false.obs;
  final errorMessage = RxnString();

  /// Fitur tambahan: pencarian & filter status.
  final query = ''.obs;
  final filter = Rxn<LiveStatus>();

  @override
  void onInit() {
    super.onInit();
    if (autoLoad) fetch();
  }

  /// Daftar setelah dicari & difilter.
  List<LiveSession> get filtered {
    final q = query.value.trim().toLowerCase();
    return sessions.where((s) {
      final okStatus = filter.value == null || s.status == filter.value;
      final okQuery =
          q.isEmpty ||
          s.title.toLowerCase().contains(q) ||
          s.description.toLowerCase().contains(q) ||
          s.category.toLowerCase().contains(q);
      return okStatus && okQuery;
    }).toList();
  }

  int count(LiveStatus status) =>
      sessions.where((s) => s.status == status).length;

  /// READ
  Future<void> fetch() async {
    isLoading.value = true;
    errorMessage.value = null;
    try {
      sessions.assignAll(await api.fetchSessions());
    } on ApiException catch (e) {
      errorMessage.value = e.message;
    } finally {
      isLoading.value = false;
    }
  }

  /// CREATE / UPDATE. Mengembalikan pesan error, atau null jika berhasil.
  Future<String?> save(LiveSession session) async {
    isSaving.value = true;
    try {
      if (session.id == null) {
        final created = await api.createSession(session);
        sessions.insert(0, created);
      } else {
        final updated = await api.updateSession(session);
        final i = sessions.indexWhere((s) => s.id == updated.id);
        if (i >= 0) sessions[i] = updated;
      }
      return null;
    } on ApiException catch (e) {
      return e.message;
    } finally {
      isSaving.value = false;
    }
  }

  /// DELETE. Mengembalikan pesan error, atau null jika berhasil.
  Future<String?> remove(LiveSession session) async {
    if (session.isLive) return 'Akhiri live terlebih dahulu sebelum menghapus.';
    try {
      await api.deleteSession(session.id!);
      sessions.removeWhere((s) => s.id == session.id);
      return null;
    } on ApiException catch (e) {
      return e.message;
    }
  }

  /// Memulai live dari jadwal yang sudah ada.
  Future<String?> startNow(LiveSession session) async {
    final error = await Get.find<LiveController>().startLive(session);
    await fetch();
    return error;
  }
}

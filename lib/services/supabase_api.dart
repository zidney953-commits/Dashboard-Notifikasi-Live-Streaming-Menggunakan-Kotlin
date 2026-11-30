import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/app_notification.dart';
import '../models/live_session.dart';

/// Kesalahan dari REST API dengan pesan yang ramah pengguna.
class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// Klien REST API Supabase (PostgREST) untuk MyStreaming.
///
/// Semua operasi CRUD memakai HTTP biasa (GET, POST, PATCH, DELETE)
/// ke endpoint `/rest/v1/...`.
class SupabaseApi {
  final String baseUrl;
  final String apiKey;
  final http.Client _client;
  final Duration timeout;

  SupabaseApi({
    required this.baseUrl,
    required this.apiKey,
    http.Client? client,
    this.timeout = const Duration(seconds: 10),
  }) : _client = client ?? http.Client();

  Map<String, String> get _headers => {
    'apikey': apiKey,
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'Prefer': 'return=representation',
  };

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri.parse('$baseUrl/rest/v1/$path').replace(queryParameters: query);

  /// Mengirim permintaan dan mengubah kegagalan jaringan/HTTP menjadi
  /// [ApiException] yang mudah dipahami.
  Future<dynamic> _send(Future<http.Response> Function() request) async {
    final http.Response res;
    try {
      res = await request().timeout(timeout);
    } on TimeoutException {
      throw const ApiException(
        'Server tidak merespons (waktu habis). Periksa koneksi internet.',
      );
    } catch (_) {
      throw const ApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi internet.',
      );
    }

    final body = res.body.isEmpty ? null : jsonDecode(res.body);
    if (res.statusCode >= 200 && res.statusCode < 300) return body;

    final detail = body is Map ? (body['message'] ?? body['hint']) : null;
    throw ApiException(switch (res.statusCode) {
      400 => 'Data tidak valid${detail != null ? ': $detail' : '.'}',
      401 || 403 => 'Akses ke server ditolak.',
      404 => 'Data tidak ditemukan.',
      409 => 'Data bentrok dengan data lain (mis. sudah ada live berjalan).',
      >= 500 => 'Server sedang bermasalah. Coba lagi nanti.',
      _ => 'Permintaan gagal (kode ${res.statusCode}).',
    }, statusCode: res.statusCode);
  }

  // -------------------------------------------------------------------------
  // live_sessions: CRUD
  // -------------------------------------------------------------------------

  /// READ: semua sesi live, terbaru dulu.
  Future<List<LiveSession>> fetchSessions() async {
    final data = await _send(
      () => _client.get(
        _uri('live_sessions', {'select': '*', 'order': 'created_at.desc'}),
        headers: _headers,
      ),
    );
    return (data as List)
        .map((e) => LiveSession.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// CREATE: menambah sesi baru (jadwal, atau langsung live).
  Future<LiveSession> createSession(LiveSession session) async {
    final data = await _send(
      () => _client.post(
        _uri('live_sessions'),
        headers: _headers,
        body: jsonEncode(session.toJson()),
      ),
    );
    return LiveSession.fromJson((data as List).first as Map<String, dynamic>);
  }

  /// UPDATE: mengubah sesi (judul, deskripsi, jadwal, atau status).
  Future<LiveSession> updateSession(LiveSession session) async {
    final data = await _send(
      () => _client.patch(
        _uri('live_sessions', {'id': 'eq.${session.id}'}),
        headers: _headers,
        body: jsonEncode(session.toJson()),
      ),
    );
    final list = data as List;
    if (list.isEmpty) throw const ApiException('Data tidak ditemukan.');
    return LiveSession.fromJson(list.first as Map<String, dynamic>);
  }

  /// DELETE: menghapus sesi. Sesi yang sedang live tidak bisa dihapus.
  Future<void> deleteSession(String id) async {
    final data = await _send(
      () => _client.delete(
        _uri('live_sessions', {'id': 'eq.$id'}),
        headers: _headers,
      ),
    );
    if (data is List && data.isEmpty) {
      throw const ApiException(
        'Sesi tidak bisa dihapus (mungkin sedang live atau sudah terhapus).',
      );
    }
  }

  /// Status live saat ini + jumlah penonton (fungsi `live_status`).
  /// [clientId] dihitung sebagai penonton aktif.
  Future<Map<String, dynamic>> liveStatus(String clientId) async {
    final data = await _send(
      () => _client.post(
        _uri('rpc/live_status'),
        headers: _headers,
        body: jsonEncode({'p_client': clientId}),
      ),
    );
    return data as Map<String, dynamic>;
  }

  /// Meminta database membuat notifikasi pengingat untuk jadwal yang
  /// waktunya sudah tiba (juga dijalankan pg_cron setiap menit).
  Future<void> sendDueReminders() => _send(
    () => _client.post(
      _uri('rpc/send_due_reminders'),
      headers: _headers,
      body: '{}',
    ),
  );

  // -------------------------------------------------------------------------
  // notifications
  // -------------------------------------------------------------------------

  Future<List<AppNotification>> fetchNotifications() async {
    final data = await _send(
      () => _client.get(
        _uri('notifications', {
          'select': '*',
          'order': 'created_at.desc',
          'limit': '50',
        }),
        headers: _headers,
      ),
    );
    return (data as List)
        .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> markNotificationRead(String id) => _send(
    () => _client.patch(
      _uri('notifications', {'id': 'eq.$id'}),
      headers: _headers,
      body: jsonEncode({'is_read': true}),
    ),
  );

  Future<void> markAllNotificationsRead() => _send(
    () => _client.patch(
      _uri('notifications', {'is_read': 'eq.false'}),
      headers: _headers,
      body: jsonEncode({'is_read': true}),
    ),
  );

  Future<void> deleteNotification(String id) => _send(
    () => _client.delete(
      _uri('notifications', {'id': 'eq.$id'}),
      headers: _headers,
    ),
  );
}

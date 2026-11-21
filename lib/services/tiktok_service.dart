import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

/// Profil TikTok yang sudah terhubung.
class TikTokUser {
  final String displayName;
  final String openId;
  final bool hasAvatar;
  final DateTime? connectedAt;

  const TikTokUser({
    required this.displayName,
    required this.openId,
    required this.hasAvatar,
    this.connectedAt,
  });
}

/// Hasil pemeriksaan status koneksi.
class TikTokStatus {
  final bool backendReachable;
  final TikTokUser? user;
  final String message;

  const TikTokStatus({
    required this.backendReachable,
    required this.user,
    required this.message,
  });

  bool get connected => user != null;
}

/// Komunikasi aplikasi dengan backend MyStreaming untuk login TikTok.
class TikTokService {
  final String backendUrl;
  final http.Client _client;

  TikTokService(this.backendUrl, {http.Client? client})
    : _client = client ?? http.Client();

  Uri _api(String path) => Uri.parse('$backendUrl$path');

  /// Alamat foto profil (diteruskan lewat backend agar tampil di semua platform).
  String avatarUrl(TikTokUser user) =>
      '$backendUrl/api/tiktok/avatar'
      '?v=${user.connectedAt?.millisecondsSinceEpoch ?? 0}';

  Future<TikTokStatus> status() async {
    try {
      final res = await _client
          .get(_api('/api/tiktok/status'))
          .timeout(const Duration(seconds: 6));
      if (res.statusCode != 200) {
        return TikTokStatus(
          backendReachable: false,
          user: null,
          message: 'Backend merespons dengan kode ${res.statusCode}.',
        );
      }
      final data = jsonDecode(res.body) as Map<String, dynamic>;
      if (data['connected'] == true) {
        final u = data['user'] as Map<String, dynamic>;
        return TikTokStatus(
          backendReachable: true,
          user: TikTokUser(
            displayName: (u['displayName'] ?? 'Pengguna TikTok').toString(),
            openId: (u['openId'] ?? '').toString(),
            hasAvatar: u['hasAvatar'] == true,
            connectedAt: DateTime.tryParse(
              (data['connectedAt'] ?? '').toString(),
            ),
          ),
          message: 'Akun TikTok terhubung.',
        );
      }
      return const TikTokStatus(
        backendReachable: true,
        user: null,
        message: 'Backend aktif, akun TikTok belum terhubung.',
      );
    } catch (_) {
      return const TikTokStatus(
        backendReachable: false,
        user: null,
        message:
            'Backend tidak dapat dihubungi. Pastikan server berjalan dan '
            'HP satu jaringan dengan laptop.',
      );
    }
  }

  /// Meminta URL login ke backend lalu membukanya.
  ///
  /// Web: halaman berpindah ke TikTok lalu kembali ke aplikasi.
  /// Android / desktop: dibuka di browser; aplikasi menunggu hasilnya.
  Future<void> startLogin() async {
    final query = <String, String>{'backend': backendUrl};
    if (kIsWeb) query['return'] = Uri.base.toString();

    final res = await _client
        .get(_api('/api/tiktok/login').replace(queryParameters: query))
        .timeout(const Duration(seconds: 8));
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode != 200 || data['loginUrl'] == null) {
      throw Exception(data['message'] ?? 'Gagal menyiapkan login TikTok.');
    }

    final ok = await launchUrl(
      Uri.parse(data['loginUrl'] as String),
      mode: LaunchMode.externalApplication,
      webOnlyWindowName: '_self',
    );
    if (!ok) throw Exception('Tidak dapat membuka halaman login TikTok.');
  }

  Future<void> logout() async {
    await _client
        .post(_api('/api/tiktok/logout'))
        .timeout(const Duration(seconds: 8));
  }
}

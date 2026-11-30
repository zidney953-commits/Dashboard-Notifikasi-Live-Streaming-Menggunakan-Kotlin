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

/// Komunikasi aplikasi dengan Supabase Edge Function `tiktok` (login TikTok).
///
/// Client Secret TikTok hanya ada di Secret Supabase, tidak di aplikasi.
/// Setiap perangkat punya [deviceId] acak sebagai penanda koneksinya.
class TikTokService {
  /// Alamat fungsi, mis. `https://PROJECT.supabase.co/functions/v1/tiktok`.
  final String functionUrl;
  final http.Client _client;

  /// Diisi oleh TikTokController saat aplikasi dibuka.
  String deviceId;

  TikTokService(this.functionUrl, {this.deviceId = '', http.Client? client})
    : _client = client ?? http.Client();

  Uri _api(String route, [Map<String, String> extra = const {}]) => Uri.parse(
    '$functionUrl/$route',
  ).replace(queryParameters: {'device': deviceId, ...extra});

  /// Alamat foto profil (diteruskan lewat server agar tampil di semua platform).
  String avatarUrl(TikTokUser user) => _api('avatar', {
    'v': '${user.connectedAt?.millisecondsSinceEpoch ?? 0}',
  }).toString();

  Future<TikTokStatus> status() async {
    try {
      final res = await _client
          .get(_api('status'))
          .timeout(const Duration(seconds: 12));
      if (res.statusCode != 200) {
        return TikTokStatus(
          backendReachable: false,
          user: null,
          message: 'Server TikTok merespons dengan kode ${res.statusCode}.',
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
      return TikTokStatus(
        backendReachable: true,
        user: null,
        message: data['configured'] == false
            ? 'Server aktif, tetapi kunci TikTok belum diisi di Supabase.'
            : 'Server aktif, akun TikTok belum terhubung.',
      );
    } catch (_) {
      return const TikTokStatus(
        backendReachable: false,
        user: null,
        message:
            'Server TikTok tidak dapat dihubungi. Periksa koneksi internet.',
      );
    }
  }

  /// Meminta URL login ke server lalu membukanya.
  ///
  /// Web: halaman berpindah ke TikTok lalu kembali ke aplikasi.
  /// Android / desktop: dibuka di browser; aplikasi menunggu hasilnya.
  Future<void> startLogin() async {
    final extra = <String, String>{};
    if (kIsWeb) extra['return'] = Uri.base.removeFragment().toString();

    final res = await _client
        .get(_api('login', extra))
        .timeout(const Duration(seconds: 15));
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
    await _client.post(_api('logout')).timeout(const Duration(seconds: 12));
  }
}

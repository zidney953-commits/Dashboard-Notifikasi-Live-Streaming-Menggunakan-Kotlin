import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:dashboard_live_streaming_flutter/controllers/tiktok_controller.dart';
import 'package:get/get.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:dashboard_live_streaming_flutter/controllers/alarm_controller.dart';
import 'package:dashboard_live_streaming_flutter/controllers/live_controller.dart';
import 'package:dashboard_live_streaming_flutter/controllers/notification_controller.dart';
import 'package:dashboard_live_streaming_flutter/controllers/session_controller.dart';
import 'package:dashboard_live_streaming_flutter/main.dart';
import 'package:dashboard_live_streaming_flutter/models/app_notification.dart';
import 'package:dashboard_live_streaming_flutter/models/live_session.dart';
import 'package:dashboard_live_streaming_flutter/services/supabase_api.dart';
import 'package:dashboard_live_streaming_flutter/services/tiktok_service.dart';
import 'package:dashboard_live_streaming_flutter/utils/time_format.dart';

/// Supabase tiruan (REST) di memori untuk pengujian.
class FakeSupabase {
  final sessions = <Map<String, dynamic>>[];
  final notifications = <Map<String, dynamic>>[];
  bool failing = false;
  int _id = 0;

  String _now() => DateTime.now().toUtc().toIso8601String();

  Map<String, dynamic> addSession(String title, String status) {
    final row = {
      'id': 'id-${_id++}',
      'title': title,
      'description': 'Deskripsi $title',
      'category': 'Edukasi',
      'status': status,
      'scheduled_at': DateTime.now()
          .add(const Duration(days: 1))
          .toUtc()
          .toIso8601String(),
      'started_at': status == 'live'
          ? DateTime.now()
                .subtract(const Duration(seconds: 65))
                .toUtc()
                .toIso8601String()
          : null,
      'ended_at': null,
      'peak_viewers': status == 'live' ? 7 : 0,
      'created_at': _now(),
      'updated_at': _now(),
    };
    sessions.insert(0, row);
    return row;
  }

  void addNotification(
    String title, {
    bool read = false,
    String type = 'live',
    bool sound = false,
  }) => notifications.insert(0, {
    'id': 'n-${_id++}',
    'title': title,
    'message': 'Pesan $title',
    'type': type,
    'play_sound': sound,
    'is_read': read,
    'session_id': null,
    'created_at': _now(),
  });

  http.Response _json(Object body, [int code = 200]) =>
      http.Response(jsonEncode(body), code);

  late final MockClient client = MockClient((req) async {
    if (failing) return _json({'message': 'down'}, 500);
    final path = req.url.path;
    final idFilter = req.url.queryParameters['id']?.replaceFirst('eq.', '');

    if (path.endsWith('/rpc/send_due_reminders')) return _json(0);

    if (path.endsWith('/rpc/live_status')) {
      final live = sessions.where((s) => s['status'] == 'live');
      if (live.isEmpty) return _json({'is_live': false, 'viewers': 0});
      return _json({
        'is_live': true,
        'session': live.first,
        'viewers': 5,
        'server_time': _now(),
      });
    }

    if (path.endsWith('/live_sessions')) {
      switch (req.method) {
        case 'GET':
          return _json(sessions);
        case 'POST':
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          final row = addSession(
            body['title'] as String,
            body['status'] as String,
          )..addAll(body);
          return _json([row], 201);
        case 'PATCH':
          final row = sessions.firstWhere((s) => s['id'] == idFilter);
          row.addAll(jsonDecode(req.body) as Map<String, dynamic>);
          if (row['status'] == 'live') row['started_at'] ??= _now();
          return _json([row]);
        case 'DELETE':
          final i = sessions.indexWhere(
            (s) => s['id'] == idFilter && s['status'] != 'live',
          );
          if (i < 0) return _json([]);
          return _json([sessions.removeAt(i)]);
      }
    }

    if (path.endsWith('/notifications')) {
      switch (req.method) {
        case 'GET':
          return _json(notifications);
        case 'PATCH':
          for (final n in notifications) {
            if (idFilter == null || n['id'] == idFilter) n['is_read'] = true;
          }
          return _json([]);
        case 'DELETE':
          notifications.removeWhere((n) => n['id'] == idFilter);
          return _json([]);
      }
    }
    return _json({'message': 'not found'}, 404);
  });

  late final SupabaseApi api = SupabaseApi(
    baseUrl: 'https://fake.supabase.co',
    apiKey: 'test',
    client: client,
  );
}

TikTokService fakeTikTok({bool connected = true}) => TikTokService(
  'https://fake.supabase.co/functions/v1/tiktok',
  deviceId: 'test_device_1234567890',
  client: MockClient(
    (_) async => http.Response(
      jsonEncode(
        connected
            ? {
                'connected': true,
                'user': {'displayName': 'tester', 'openId': 'x'},
              }
            : {'connected': false},
      ),
      200,
    ),
  ),
);

/// Menjalankan aplikasi dengan Supabase tiruan, lalu memuat data awal.
Future<FakeSupabase> pumpApp(
  WidgetTester tester, {
  FakeSupabase? fake,
  Size? size,
  bool tiktokConnected = true,
}) async {
  fake ??= FakeSupabase();
  SharedPreferences.setMockInitialValues({});
  if (size != null) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }
  addTearDown(Get.reset);
  await tester.pumpWidget(
    MyStreamingApp(
      binding: AppBinding(
        api: fake.api,
        tiktok: fakeTikTok(connected: tiktokConnected),
        live: false,
      ),
    ),
  );
  await Get.find<TikTokController>().checkStatus();
  await Get.find<LiveController>().refreshStatus();
  await Get.find<SessionController>().fetch();
  await Get.find<NotificationController>().fetch();
  await tester.pump();
  return fake;
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(find.text(label).last);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  testWidgets('Live terkunci sampai TikTok terhubung', (tester) async {
    final fake = FakeSupabase();
    await pumpApp(tester, fake: fake, tiktokConnected: false);
    expect(find.text('Mulai Live'), findsNothing);
    expect(find.text('Hubungkan TikTok dulu'), findsOneWidget);
    final error = await Get.find<LiveController>().startLive(
      const LiveSession(title: 'Coba live'),
    );
    expect(error, contains('Hubungkan akun TikTok'));
    expect(fake.sessions, isEmpty);
    await tester.tap(find.text('Hubungkan TikTok dulu'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Hubungkan TikTok'), findsOneWidget);
  });

  // ---------------------------------------------------------------------------
  // Model & JSON
  // ---------------------------------------------------------------------------
  test('LiveSession: JSON → Model → JSON', () {
    final json = {
      'id': 'abc',
      'title': 'Kajian TI',
      'description': 'Bahas Flutter',
      'category': 'Edukasi',
      'status': 'live',
      'scheduled_at': '2026-12-01T03:00:00+00:00',
      'started_at': '2026-12-01T03:05:00+00:00',
      'ended_at': null,
      'peak_viewers': 12,
    };
    final s = LiveSession.fromJson(json);
    expect(s.title, 'Kajian TI');
    expect(s.status, LiveStatus.live);
    expect(s.peakViewers, 12);
    expect(s.scheduledAt!.toUtc(), DateTime.utc(2026, 12, 1, 3));

    final out = s.toJson();
    expect(out['title'], 'Kajian TI');
    expect(out['status'], 'live');
    expect(out['scheduled_at'], '2026-12-01T03:00:00.000Z');
    expect(out.containsKey('id'), isFalse); // id dibuat oleh database
  });

  test('AppNotification: JSON → Model → JSON', () {
    final n = AppNotification.fromJson({
      'id': 'n1',
      'title': 'Live dimulai',
      'message': 'Pesan',
      'type': 'schedule',
      'is_read': true,
      'created_at': '2026-12-01T03:00:00Z',
    });
    expect(n.type, NotificationType.schedule);
    expect(n.isRead, isTrue);
    expect(n.toJson()['type'], 'schedule');
  });

  test('Format waktu, angka, dan durasi', () {
    final now = DateTime(2026, 1, 1, 12);
    expect(timeAgo(now, now: now), 'Baru saja');
    expect(compactNumber(1284), '1,3 rb');
    expect(formatDuration(const Duration(seconds: 3725)), '01:02:05');
  });

  // ---------------------------------------------------------------------------
  // Dashboard
  // ---------------------------------------------------------------------------
  testWidgets('Dashboard belum live: ringkasan 0 semua', (tester) async {
    await pumpApp(tester);
    expect(find.text('Belum memulai live'), findsOneWidget);
    expect(find.text('Mulai Live'), findsOneWidget);
    expect(find.text('00:00:00'), findsOneWidget);
    expect(find.text('0 ms'), findsOneWidget);
  });

  testWidgets('Dashboard sedang live: judul dan penonton tampil', (
    tester,
  ) async {
    final fake = FakeSupabase()..addSession('Live Uji Coba', 'live');
    await pumpApp(tester, fake: fake);
    expect(find.text('Live Uji Coba'), findsOneWidget);
    expect(find.text('5 menonton'), findsOneWidget);
    expect(find.text('Akhiri'), findsOneWidget);
  });

  // ---------------------------------------------------------------------------
  // CRUD Jadwal Live
  // ---------------------------------------------------------------------------
  testWidgets('READ: daftar jadwal tampil + search & filter', (tester) async {
    final fake = FakeSupabase()
      ..addSession('Kajian Flutter', 'scheduled')
      ..addSession('Turnamen Gaming', 'ended');
    await pumpApp(tester, fake: fake);
    await openTab(tester, 'Jadwal');

    expect(find.text('Kajian Flutter'), findsOneWidget);
    expect(find.text('Turnamen Gaming'), findsOneWidget);

    await tester.enterText(
      find.byKey(const ValueKey('search-field')),
      'flutter',
    );
    await tester.pump();
    expect(find.text('Kajian Flutter'), findsOneWidget);
    expect(find.text('Turnamen Gaming'), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('search-field')), '');
    final chip = find.text('Selesai (1)', skipOffstage: false);
    await tester.ensureVisible(chip);
    await tester.pump();
    await tester.tap(chip);
    await tester.pump();
    expect(find.text('Turnamen Gaming'), findsOneWidget);
    expect(find.text('Kajian Flutter'), findsNothing);
  });

  testWidgets('CREATE: validasi form lalu jadwal tersimpan', (tester) async {
    // Layar HP tinggi agar seluruh form terlihat.
    final fake = await pumpApp(tester, size: const Size(420, 1400));
    await openTab(tester, 'Jadwal');
    await tester.tap(find.text('Tambah jadwal'));
    await tester.pumpAndSettle();

    // Kosong → pesan validasi.
    await tester.ensureVisible(find.text('Simpan jadwal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan jadwal'));
    await tester.pump();
    expect(find.text('Judul live wajib diisi.'), findsOneWidget);
    expect(find.text('Pilih tanggal & jam live.'), findsOneWidget);

    // Terlalu pendek.
    await tester.enterText(find.byKey(const ValueKey('field-title')), 'ab');
    await tester.ensureVisible(find.text('Simpan jadwal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan jadwal'));
    await tester.pump();
    expect(find.text('Judul minimal 3 karakter.'), findsOneWidget);
    expect(fake.sessions, isEmpty);

    // Mulai Live → buka TikTok → konfirmasi "sudah live" → CREATE ke API.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await openTab(tester, 'Dashboard');
    await tester.tap(find.text('Mulai Live'));
    await tester.pumpAndSettle();
    expect(find.text('Judul live di TikTok'), findsOneWidget);
    expect(find.text('Deskripsi (opsional)'), findsNothing);
    await tester.enterText(
      find.byKey(const ValueKey('field-title')),
      'Live Baru dari Form',
    );
    await tester.ensureVisible(find.text('Buka TikTok & mulai live'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buka TikTok & mulai live'));
    // Di pengujian aplikasi TikTok tidak ada → tunggu batas waktu membuka.
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    // Belum ada live sebelum dikonfirmasi.
    expect(fake.sessions, isEmpty);
    expect(find.text('MENUNGGU LIVE DI TIKTOK'), findsOneWidget);

    await tester.tap(find.text('Sudah live di TikTok'));
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    expect(fake.sessions.single['title'], 'Live Baru dari Form');
    expect(fake.sessions.single['status'], 'live');
    expect(find.text('Live Baru dari Form'), findsWidgets);
  });

  testWidgets('UPDATE: edit judul jadwal', (tester) async {
    final fake = FakeSupabase()..addSession('Judul Lama', 'scheduled');
    await pumpApp(tester, fake: fake);
    await openTab(tester, 'Jadwal');
    await tester.tap(find.byTooltip('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const ValueKey('field-title')),
      'Judul Baru',
    );
    await tester.ensureVisible(find.text('Simpan perubahan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan perubahan'));
    await tester.pumpAndSettle();
    expect(fake.sessions.single['title'], 'Judul Baru');
    expect(find.text('Judul Baru'), findsOneWidget);
  });

  testWidgets('DELETE: hapus jadwal dengan konfirmasi', (tester) async {
    final fake = FakeSupabase()..addSession('Akan Dihapus', 'ended');
    await pumpApp(tester, fake: fake);
    await openTab(tester, 'Jadwal');
    await tester.tap(find.byTooltip('Hapus'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(fake.sessions, isEmpty);
    expect(find.text('Akan Dihapus'), findsNothing);
  });

  testWidgets('Error API: pesan gagal + tombol coba lagi', (tester) async {
    final fake = FakeSupabase()..failing = true;
    await pumpApp(tester, fake: fake);
    await openTab(tester, 'Jadwal');
    expect(find.text('Gagal memuat data'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);

    fake.failing = false;
    fake.addSession('Sudah Pulih', 'scheduled');
    await tester.tap(find.text('Coba lagi'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Sudah Pulih'), findsOneWidget);
  });

  // ---------------------------------------------------------------------------
  // Notifikasi
  // ---------------------------------------------------------------------------
  testWidgets('Notifikasi dari API + tandai semua dibaca', (tester) async {
    final fake = FakeSupabase()
      ..addNotification('Live dimulai')
      ..addNotification('Jadwal live baru', read: true);
    await pumpApp(tester, fake: fake);
    await openTab(tester, 'Notifikasi');
    expect(find.text('1 belum dibaca'), findsOneWidget);
    await tester.tap(find.text('Tandai dibaca'));
    await tester.pump();
    expect(find.text('Semua sudah dibaca'), findsOneWidget);
    expect(fake.notifications.every((n) => n['is_read'] == true), isTrue);
  });

  testWidgets('Hapus notifikasi hanya setelah dibaca + pop up konfirmasi', (
    tester,
  ) async {
    final fake = FakeSupabase()
      ..addNotification('Belum dibaca')
      ..addNotification('Sudah dibaca', read: true);
    await pumpApp(tester, fake: fake);
    await openTab(tester, 'Notifikasi');

    // Hanya notifikasi yang sudah dibaca yang punya tombol hapus.
    expect(find.byTooltip('Hapus notifikasi'), findsOneWidget);

    // Batal → tidak terhapus.
    await tester.tap(find.byTooltip('Hapus notifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Hapus notifikasi?'), findsOneWidget);
    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();
    expect(fake.notifications.length, 2);

    // Konfirmasi → terhapus.
    await tester.tap(find.byTooltip('Hapus notifikasi'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
    await tester.pumpAndSettle();
    expect(fake.notifications.single['title'], 'Belum dibaca');

    // Setelah dibaca, notifikasi itu bisa dihapus.
    await tester.tap(find.text('Belum dibaca'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Hapus notifikasi'), findsOneWidget);
  });

  testWidgets('Pengingat jadwal memunculkan pop up alarm', (tester) async {
    final fake = FakeSupabase()
      ..addNotification('Waktunya live!', type: 'reminder', sound: true);
    await pumpApp(tester, fake: fake);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(AlarmDialog), findsOneWidget);
    await tester.tap(find.text('Matikan'));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(AlarmDialog), findsNothing);
    expect(fake.notifications.single['is_read'], isTrue);
  });

  testWidgets('Form jadwal: notifikasi & suara bisa dimatikan', (tester) async {
    final fake = FakeSupabase();
    await pumpApp(tester, fake: fake);
    await openTab(tester, 'Jadwal');
    await tester.tap(find.text('Tambah jadwal'));
    await tester.pumpAndSettle();
    expect(find.text('Notifikasi live'), findsOneWidget);
    expect(find.text('Suara notifikasi'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('switch-sound')));
    await tester.tap(find.byKey(const ValueKey('switch-sound')));
    await tester.pump();
    expect(find.text('Mati: pengingat tanpa suara'), findsOneWidget);
    final s = LiveSession(
      title: 'x',
      notifyEnabled: false,
      soundEnabled: false,
    ).toJson();
    expect(s['notify_enabled'], isFalse);
    expect(s['sound_enabled'], isFalse);
  });

  // ---------------------------------------------------------------------------
  // Responsif
  // ---------------------------------------------------------------------------
  testWidgets('Tablet memakai NavigationRail', (tester) async {
    await pumpApp(tester, size: const Size(820, 1180));
    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('Laptop memakai sidebar', (tester) async {
    await pumpApp(tester, size: const Size(1440, 900));
    expect(find.text('MENU'), findsOneWidget);
    await openTab(tester, 'Pengaturan');
    expect(find.text('Tampilan'), findsOneWidget);
  });
}

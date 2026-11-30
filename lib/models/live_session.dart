import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Status sebuah sesi live.
enum LiveStatus { scheduled, live, ended }

extension LiveStatusX on LiveStatus {
  /// Nilai yang disimpan di database / JSON.
  String get value => name;

  String get label => switch (this) {
    LiveStatus.scheduled => 'Terjadwal',
    LiveStatus.live => 'Sedang live',
    LiveStatus.ended => 'Selesai',
  };

  Color get color => switch (this) {
    LiveStatus.scheduled => AppColors.blue,
    LiveStatus.live => AppColors.live,
    LiveStatus.ended => AppColors.purple,
  };

  IconData get icon => switch (this) {
    LiveStatus.scheduled => Icons.event_rounded,
    LiveStatus.live => Icons.sensors_rounded,
    LiveStatus.ended => Icons.check_circle_rounded,
  };

  static LiveStatus parse(String? value) => LiveStatus.values.firstWhere(
    (s) => s.value == value,
    orElse: () => LiveStatus.scheduled,
  );
}

/// Kategori yang bisa dipilih pada form.
const List<String> liveCategories = [
  'Umum',
  'Edukasi',
  'Hiburan',
  'Gaming',
  'Musik',
  'Olahraga',
];

/// Model satu sesi live (jadwal / sedang live / riwayat).
///
/// Dipetakan dari & ke JSON REST API Supabase tabel `live_sessions`.
class LiveSession {
  final String? id;
  final String title;
  final String description;
  final String category;
  final LiveStatus status;
  final DateTime? scheduledAt;
  final DateTime? startedAt;
  final DateTime? endedAt;
  final int peakViewers;

  /// Kirim notifikasi pengingat saat waktu jadwal tiba.
  final bool notifyEnabled;

  /// Pengingat berbunyi (alarm) saat waktu jadwal tiba.
  final bool soundEnabled;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const LiveSession({
    this.id,
    required this.title,
    this.description = '',
    this.category = 'Umum',
    this.status = LiveStatus.scheduled,
    this.scheduledAt,
    this.startedAt,
    this.endedAt,
    this.peakViewers = 0,
    this.notifyEnabled = true,
    this.soundEnabled = true,
    this.createdAt,
    this.updatedAt,
  });

  /// JSON → Model.
  factory LiveSession.fromJson(Map<String, dynamic> json) {
    DateTime? date(String key) => json[key] == null
        ? null
        : DateTime.tryParse(json[key].toString())?.toLocal();
    return LiveSession(
      id: json['id']?.toString(),
      title: (json['title'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      category: (json['category'] ?? 'Umum').toString(),
      status: LiveStatusX.parse(json['status']?.toString()),
      scheduledAt: date('scheduled_at'),
      startedAt: date('started_at'),
      endedAt: date('ended_at'),
      peakViewers: (json['peak_viewers'] as num?)?.toInt() ?? 0,
      notifyEnabled: json['notify_enabled'] != false,
      soundEnabled: json['sound_enabled'] != false,
      createdAt: date('created_at'),
      updatedAt: date('updated_at'),
    );
  }

  /// Model → JSON (hanya kolom yang boleh diisi dari aplikasi).
  /// Waktu mulai/selesai & updated_at diisi otomatis oleh database.
  Map<String, dynamic> toJson() => {
    'title': title,
    'description': description,
    'category': category,
    'status': status.value,
    'scheduled_at': scheduledAt?.toUtc().toIso8601String(),
    'notify_enabled': notifyEnabled,
    'sound_enabled': soundEnabled,
  };

  LiveSession copyWith({
    String? title,
    String? description,
    String? category,
    LiveStatus? status,
    DateTime? scheduledAt,
    bool clearSchedule = false,
    bool? notifyEnabled,
    bool? soundEnabled,
  }) => LiveSession(
    id: id,
    title: title ?? this.title,
    description: description ?? this.description,
    category: category ?? this.category,
    status: status ?? this.status,
    scheduledAt: clearSchedule ? null : (scheduledAt ?? this.scheduledAt),
    startedAt: startedAt,
    endedAt: endedAt,
    peakViewers: peakViewers,
    notifyEnabled: notifyEnabled ?? this.notifyEnabled,
    soundEnabled: soundEnabled ?? this.soundEnabled,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );

  bool get isLive => status == LiveStatus.live;

  /// Lama siaran (untuk sesi yang sudah selesai).
  Duration? get duration => startedAt != null && endedAt != null
      ? endedAt!.difference(startedAt!)
      : null;
}

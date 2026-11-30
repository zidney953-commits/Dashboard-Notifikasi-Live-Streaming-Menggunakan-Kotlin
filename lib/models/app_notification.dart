import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

enum NotificationType { live, schedule, info, reminder }

/// Gaya ikon tiap jenis notifikasi (semua dalam keluarga biru & ungu).
extension NotificationTypeStyle on NotificationType {
  IconData get icon => switch (this) {
    NotificationType.live => Icons.sensors_rounded,
    NotificationType.schedule => Icons.event_rounded,
    NotificationType.info => Icons.campaign_rounded,
    NotificationType.reminder => Icons.alarm_rounded,
  };

  Color get color => switch (this) {
    NotificationType.live => AppColors.purple,
    NotificationType.schedule => AppColors.blue,
    NotificationType.info => AppColors.indigo,
    NotificationType.reminder => AppColors.purple,
  };

  Color get secondColor => switch (this) {
    NotificationType.live => AppColors.purpleLight,
    NotificationType.schedule => AppColors.blueLight,
    NotificationType.info => AppColors.purple,
    NotificationType.reminder => AppColors.blue,
  };

  static NotificationType parse(String? value) => NotificationType.values
      .firstWhere((t) => t.name == value, orElse: () => NotificationType.info);
}

/// Model notifikasi, dipetakan dari & ke JSON tabel `notifications` (Supabase).
class AppNotification {
  final String id;
  final String title;
  final String message;
  final DateTime createdAt;
  final NotificationType type;
  final String? sessionId;

  /// Pengingat jadwal ini memakai suara alarm (diatur per jadwal).
  final bool playSound;
  bool isRead;

  AppNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.createdAt,
    this.type = NotificationType.info,
    this.sessionId,
    this.playSound = false,
    this.isRead = false,
  });

  /// JSON → Model.
  factory AppNotification.fromJson(Map<String, dynamic> json) =>
      AppNotification(
        id: json['id'].toString(),
        title: (json['title'] ?? '').toString(),
        message: (json['message'] ?? '').toString(),
        createdAt:
            DateTime.tryParse(
              (json['created_at'] ?? '').toString(),
            )?.toLocal() ??
            DateTime.now(),
        type: NotificationTypeStyle.parse(json['type']?.toString()),
        sessionId: json['session_id']?.toString(),
        playSound: json['play_sound'] == true,
        isRead: json['is_read'] == true,
      );

  /// Model → JSON.
  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'message': message,
    'type': type.name,
    'session_id': sessionId,
    'is_read': isRead,
    'play_sound': playSound,
    'created_at': createdAt.toUtc().toIso8601String(),
  };
}

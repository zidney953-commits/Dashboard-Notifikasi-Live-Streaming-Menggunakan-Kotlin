import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/notification_controller.dart';
import '../models/app_notification.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/common.dart';

/// Daftar notifikasi dari REST API (GetX: [NotificationController]).
class NotificationsScreen extends GetView<NotificationController> {
  const NotificationsScreen({super.key});

  void _snack(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _confirmDelete(BuildContext context, AppNotification n) async {
    final error = await controller.remove(n);
    if (context.mounted) _snack(context, error ?? 'Notifikasi dihapus.');
    return error == null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return MaxWidth(
      maxWidth: 860,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
            child: Obx(() {
              final unread = controller.unreadCount;
              return Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Notifikasi',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          unread == 0
                              ? 'Semua sudah dibaca'
                              : '$unread belum dibaca',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: unread == 0
                        ? null
                        : () async {
                            final error = await controller.markAllRead();
                            if (error != null && context.mounted) {
                              _snack(context, error);
                            }
                          },
                    icon: const Icon(Icons.done_all_rounded, size: 18),
                    label: const Text('Tandai dibaca'),
                  ),
                ],
              );
            }),
          ),
          Expanded(
            child: Obx(() {
              final items = controller.items;
              if (controller.isLoading.value && items.isEmpty) {
                return const Center(child: CircularProgressIndicator());
              }
              if (controller.errorMessage.value != null && items.isEmpty) {
                return ErrorState(
                  message: controller.errorMessage.value!,
                  onRetry: () => controller.fetch(showLoading: true),
                );
              }
              if (items.isEmpty) {
                return const EmptyState(
                  icon: Icons.notifications_off_outlined,
                  title: 'Belum ada notifikasi',
                  message:
                      'Notifikasi muncul saat jadwal dibuat atau live dimulai.',
                );
              }
              return RefreshIndicator(
                onRefresh: controller.fetch,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                  itemCount: items.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final item = items[index];
                    return Dismissible(
                      key: ValueKey(item.id),
                      direction: DismissDirection.endToStart,
                      confirmDismiss: (_) => _confirmDelete(context, item),
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 24),
                        decoration: BoxDecoration(
                          color: AppColors.live,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Hapus',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            SizedBox(width: 8),
                            Icon(
                              Icons.delete_outline_rounded,
                              color: Colors.white,
                            ),
                          ],
                        ),
                      ),
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: NotificationTile(
                          notification: item,
                          onTap: () async {
                            final error = await controller.markRead(item);
                            if (error != null && context.mounted) {
                              _snack(context, error);
                            }
                          },
                        ),
                      ),
                    );
                  },
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

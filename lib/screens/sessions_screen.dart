import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/tiktok_live_controller.dart';
import '../controllers/live_controller.dart';
import '../controllers/session_controller.dart';
import '../models/live_session.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../utils/time_format.dart';
import '../widgets/common.dart';
import 'session_form_page.dart';

/// Halaman Jadwal Live: daftar (READ), tambah (CREATE), edit (UPDATE),
/// hapus (DELETE), serta fitur tambahan pencarian & filter.
class SessionsScreen extends GetView<SessionController> {
  const SessionsScreen({super.key});

  Future<void> _openForm(BuildContext context, [LiveSession? s]) async {
    final message = await Get.to<String>(
      () => SessionFormPage(session: s),
      routeName: s == null ? '/jadwal/tambah' : '/jadwal/edit',
    );
    if (message != null && context.mounted) _snack(context, message);
  }

  static void _snack(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wide = Breakpoints.of(context) != DeviceKind.phone;
    final pad = wide ? 28.0 : 20.0;

    return Stack(
      children: [
        MaxWidth(
          maxWidth: 900,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ---- Judul ----
              Padding(
                padding: EdgeInsets.fromLTRB(pad, 16, pad, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Jadwal Live',
                            style: theme.textTheme.headlineSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Obx(
                            () => Text(
                              '${controller.sessions.length} sesi • '
                              '${controller.count(LiveStatus.scheduled)} terjadwal',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Muat ulang',
                      onPressed: controller.fetch,
                      icon: const Icon(Icons.refresh_rounded),
                    ),
                  ],
                ),
              ),
              // ---- Pencarian ----
              Padding(
                padding: EdgeInsets.symmetric(horizontal: pad),
                child: TextField(
                  key: const ValueKey('search-field'),
                  onChanged: (v) => controller.query.value = v,
                  decoration: InputDecoration(
                    hintText: 'Cari judul, deskripsi, atau kategori…',
                    prefixIcon: const Icon(Icons.search_rounded),
                    filled: true,
                    fillColor: theme.cardTheme.color,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: theme.colorScheme.outlineVariant,
                      ),
                    ),
                  ),
                ),
              ),
              // ---- Filter status ----
              SizedBox(
                height: 52,
                child: Obx(
                  () => ListView(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.fromLTRB(pad, 10, pad, 4),
                    children: [
                      _FilterChip(
                        label: 'Semua (${controller.sessions.length})',
                        selected: controller.filter.value == null,
                        onTap: () => controller.filter.value = null,
                      ),
                      for (final s in LiveStatus.values)
                        _FilterChip(
                          label: '${s.label} (${controller.count(s)})',
                          selected: controller.filter.value == s,
                          onTap: () => controller.filter.value = s,
                        ),
                    ],
                  ),
                ),
              ),
              // ---- Daftar ----
              Expanded(
                child: Obx(() {
                  final items = controller.filtered;
                  if (controller.isLoading.value &&
                      controller.sessions.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (controller.errorMessage.value != null &&
                      controller.sessions.isEmpty) {
                    return ErrorState(
                      message: controller.errorMessage.value!,
                      onRetry: controller.fetch,
                    );
                  }
                  if (items.isEmpty) {
                    return EmptyState(
                      icon: Icons.event_busy_rounded,
                      title: controller.sessions.isEmpty
                          ? 'Belum ada jadwal live'
                          : 'Tidak ada yang cocok',
                      message: controller.sessions.isEmpty
                          ? 'Tekan tombol + untuk menambah jadwal live.'
                          : 'Coba kata kunci atau filter lain.',
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: controller.fetch,
                    child: ListView.separated(
                      padding: EdgeInsets.fromLTRB(pad, 8, pad, 96),
                      itemCount: items.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, i) => _SessionCard(
                        session: items[i],
                        onEdit: () => _openForm(context, items[i]),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
        Positioned(
          right: 20,
          bottom: 20,
          child: FloatingActionButton.extended(
            heroTag: 'add-session',
            onPressed: () => _openForm(context),
            backgroundColor: AppColors.indigo,
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Tambah jadwal'),
          ),
        ),
      ],
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ChoiceChip(
        label: Text(label),
        selected: selected,
        onSelected: (_) => onTap(),
        showCheckmark: false,
        selectedColor: Theme.of(context).colorScheme.primaryContainer,
        labelStyle: TextStyle(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
      ),
    );
  }
}

/// Kartu satu sesi live dengan aksi Mulai/Akhiri, Edit, dan Hapus.
class _SessionCard extends StatelessWidget {
  final LiveSession session;
  final VoidCallback onEdit;

  const _SessionCard({required this.session, required this.onEdit});

  void _snack(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _delete(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus jadwal?'),
        content: Text('"${session.title}" akan dihapus permanen.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.live,
              minimumSize: const Size(0, 44),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    final error = await Get.find<SessionController>().remove(session);
    if (context.mounted) _snack(context, error ?? 'Jadwal dihapus.');
  }

  Future<void> _start(BuildContext context) async {
    final message = await Get.find<TikTokLiveController>().prepare(session);
    if (context.mounted) _snack(context, message);
  }

  Future<void> _end(BuildContext context) async {
    final error = await Get.find<LiveController>().endLive();
    await Get.find<SessionController>().fetch();
    if (context.mounted) _snack(context, error ?? 'Live diakhiri.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = session;
    final String when;
    if (s.status == LiveStatus.live && s.startedAt != null) {
      when = 'Mulai ${formatDateTime(s.startedAt!)}';
    } else if (s.status == LiveStatus.ended && s.startedAt != null) {
      final d = s.duration;
      when =
          '${formatDateTime(s.startedAt!)}'
          '${d != null ? ' • durasi ${formatDuration(d)}' : ''}';
    } else if (s.scheduledAt != null) {
      when = 'Dijadwalkan ${formatDateTime(s.scheduledAt!)}';
    } else {
      when = 'Belum dijadwalkan';
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconChip(
                    icon: s.status.icon,
                    color: s.status.color,
                    size: 44,
                    solid: s.isLive,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _Pill(text: s.status.label, color: s.status.color),
                            _Pill(
                              text: s.category,
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            if (s.status == LiveStatus.ended)
                              _Pill(
                                text: 'Puncak ${s.peakViewers} penonton',
                                color: AppColors.indigo,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.schedule_rounded,
                    size: 16,
                    color: theme.colorScheme.outline,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      when,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ],
              ),
              if (s.description.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  s.description,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
              const Divider(height: 24),
              Row(
                children: [
                  if (s.status == LiveStatus.scheduled)
                    Obx(
                      () => FilledButton.icon(
                        onPressed: Get.find<LiveController>().isLive
                            ? null
                            : () => _start(context),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 40),
                          backgroundColor: AppColors.blue,
                        ),
                        icon: const Icon(Icons.play_arrow_rounded, size: 20),
                        label: const Text('Mulai'),
                      ),
                    ),
                  if (s.status == LiveStatus.live)
                    FilledButton.icon(
                      onPressed: () => _end(context),
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 40),
                        backgroundColor: AppColors.live,
                      ),
                      icon: const Icon(Icons.stop_rounded, size: 20),
                      label: const Text('Akhiri'),
                    ),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Edit',
                    onPressed: onEdit,
                    icon: const Icon(Icons.edit_rounded),
                  ),
                  IconButton(
                    tooltip: 'Hapus',
                    onPressed: s.isLive ? null : () => _delete(context),
                    color: AppColors.live,
                    icon: const Icon(Icons.delete_outline_rounded),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final String text;
  final Color color;

  const _Pill({required this.text, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/tiktok_live_controller.dart';
import '../models/live_session.dart';
import '../controllers/tiktok_controller.dart';
import '../controllers/app_controllers.dart';
import '../controllers/live_controller.dart';
import '../controllers/notification_controller.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../utils/time_format.dart';
import '../widgets/common.dart';
import '../widgets/logo_mark.dart';
import '../widgets/status_badge.dart';
import 'session_form_page.dart';

/// Dashboard utama (state dari [LiveController] GetX).
///
/// - Belum live  : kartu "Belum memulai live" + tombol Mulai Live,
///                 semua ringkasan bernilai 0.
/// - Sedang live : kartu berisi judul live kita, ringkasan berjalan realtime.
class HomeScreen extends StatelessWidget {
  final VoidCallback onOpenLive;
  final VoidCallback onNotifications;

  const HomeScreen({
    super.key,
    required this.onOpenLive,
    required this.onNotifications,
  });

  @override
  Widget build(BuildContext context) {
    final live = Get.find<LiveController>();
    final notif = Get.find<NotificationController>();
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= Breakpoints.tablet;
        final padding = wide ? 28.0 : 20.0;
        return RefreshIndicator(
          onRefresh: live.refreshStatus,
          child: ListView(
            padding: EdgeInsets.fromLTRB(padding, 16, padding, 24),
            children: [
              MaxWidth(
                maxWidth: 1100,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Obx(
                      () => _Header(
                        unreadCount: notif.unreadCount,
                        onNotifications: onNotifications,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Obx(
                      () => live.isLive
                          ? _LiveCard(
                              live: live,
                              large: wide,
                              onOpen: onOpenLive,
                            )
                          : _OfflineCard(live: live, large: wide),
                    ),
                    const SizedBox(height: 24),
                    _SummaryHeader(live: live),
                    _StatsGrid(live: live, columns: wide ? 4 : 2),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Header
// ---------------------------------------------------------------------------
class _Header extends StatelessWidget {
  final int unreadCount;
  final VoidCallback onNotifications;

  const _Header({required this.unreadCount, required this.onNotifications});

  static String _greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showLogo = Breakpoints.of(context) == DeviceKind.phone;
    return Row(
      children: [
        if (showLogo) ...[const AppLogo(size: 46), const SizedBox(width: 12)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${_greeting()} 👋',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              GradientText(
                'MyStreaming',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        Material(
          color: theme.cardTheme.color,
          elevation: theme.brightness == Brightness.dark ? 0 : 3,
          shadowColor: AppColors.blue.withValues(alpha: 0.15),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: theme.colorScheme.outlineVariant),
          ),
          child: IconButton(
            onPressed: onNotifications,
            tooltip: 'Notifikasi',
            color: theme.colorScheme.primary,
            icon: Badge(
              isLabelVisible: unreadCount > 0,
              label: Text('$unreadCount'),
              child: const Icon(Icons.notifications_none_rounded),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Kartu saat BELUM live
// ---------------------------------------------------------------------------
class _OfflineCard extends StatelessWidget {
  final LiveController live;
  final bool large;

  const _OfflineCard({required this.live, required this.large});

  Future<void> _openStartForm(BuildContext context) async {
    final message = await Get.to<String>(
      () => const SessionFormPage(startNow: true),
      routeName: '/live/mulai',
    );
    if (message != null && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final reachable = live.reachable.value || !live.loaded.value;
    final waiting = Get.isRegistered<TikTokLiveController>()
        ? Get.find<TikTokLiveController>().pending.value
        : null;
    if (waiting != null) {
      return _WaitingTikTokCard(session: waiting, large: large);
    }
    final tiktok = Get.isRegistered<TikTokController>()
        ? Get.find<TikTokController>()
        : null;
    final tiktokOk = tiktok?.user.value != null;
    final String hint;
    final Color hintColor;
    if (!reachable) {
      hint = 'Server data tidak terhubung. Periksa koneksi internet.';
      hintColor = AppColors.live;
    } else if (!tiktokOk) {
      hint = 'Hubungkan akun TikTok terlebih dahulu agar bisa memulai live.';
      hintColor = AppColors.warning;
    } else {
      hint =
          'Mulai siaran agar penonton mendapat notifikasi dan data '
          'tampil realtime.';
      hintColor = scheme.onSurfaceVariant;
    }

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -50,
            top: -50,
            child: Container(
              width: large ? 220 : 170,
              height: large ? 220 : 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.purple.withValues(alpha: 0.14),
                    AppColors.blue.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(large ? 28 : 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const StatusBadge(isLive: false),
                SizedBox(height: large ? 28 : 20),
                Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: scheme.primaryContainer,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        Icons.videocam_off_rounded,
                        color: scheme.primary,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Belum memulai live',
                            style:
                                (large
                                        ? theme.textTheme.headlineSmall
                                        : theme.textTheme.titleLarge)
                                    ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            hint,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: hintColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: large ? 260 : double.infinity,
                    ),
                    child: tiktokOk
                        ? GradientButton(
                            onPressed: live.reachable.value
                                ? () => _openStartForm(context)
                                : null,
                            icon: Icons.sensors_rounded,
                            label: 'Mulai Live',
                          )
                        : GradientButton(
                            // Ke tab Pengaturan (index 3) untuk login TikTok.
                            onPressed: () => Get.find<NavController>().go(3),
                            icon: Icons.link_rounded,
                            label: 'Hubungkan TikTok dulu',
                          ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Kartu saat SEDANG live
// ---------------------------------------------------------------------------
class _LiveCard extends StatelessWidget {
  final LiveController live;
  final bool large;
  final VoidCallback onOpen;

  const _LiveCard({
    required this.live,
    required this.large,
    required this.onOpen,
  });

  Future<void> _confirmEnd(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Akhiri live?'),
        content: Text(
          'Siaran "${live.session.value?.title ?? ''}" akan diakhiri di '
          'MyStreaming. Jangan lupa akhiri juga live di aplikasi TikTok.',
        ),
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
            child: const Text('Akhiri'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    final error = await live.endLive();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error ?? 'Live diakhiri.')));
    }
  }

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    final started = live.startedAtLocal;
    final startText = started == null
        ? '-'
        : '${started.hour.toString().padLeft(2, '0')}.'
              '${started.minute.toString().padLeft(2, '0')}';

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: AppColors.blue.withValues(alpha: 0.30),
            blurRadius: 30,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: Material(
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: const BoxDecoration(gradient: AppColors.heroGradient),
          child: InkWell(
            onTap: onOpen,
            child: Stack(
              children: [
                Positioned(
                  right: -60,
                  top: -60,
                  child: _Ring(size: large ? 260 : 200),
                ),
                Positioned(
                  right: large ? 120 : 40,
                  bottom: -70,
                  child: _Ring(size: large ? 160 : 120),
                ),
                Padding(
                  padding: EdgeInsets.all(large ? 28 : 20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          const StatusBadge(isLive: true, onDark: true),
                          _GlassChip(
                            icon: Icons.visibility_rounded,
                            label: '${live.viewers.value} menonton',
                          ),
                          _EverySecond(
                            builder: (_) => _GlassChip(
                              icon: Icons.timer_outlined,
                              label: formatDuration(live.duration),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: large ? 40 : 24),
                      Text(
                        live.session.value?.title ?? '',
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style:
                            (large
                                    ? theme.textTheme.headlineSmall
                                    : theme.textTheme.titleLarge)
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${live.session.value?.category ?? 'Umum'} • mulai $startText',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          Expanded(
                            child: FilledButton.icon(
                              onPressed: onOpen,
                              style: FilledButton.styleFrom(
                                backgroundColor: Colors.white,
                                foregroundColor: AppColors.indigo,
                              ),
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('Lihat detail'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          OutlinedButton.icon(
                            onPressed: () => _confirmEnd(context),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 52),
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.6),
                                width: 1.4,
                              ),
                            ),
                            icon: const Icon(Icons.stop_rounded),
                            label: const Text('Akhiri'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Ringkasan realtime
// ---------------------------------------------------------------------------
class _SummaryHeader extends StatelessWidget {
  final LiveController live;
  const _SummaryHeader({required this.live});

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(child: SectionHeader(title: 'Ringkasan')),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: live.isLive
                          ? AppColors.success
                          : theme.colorScheme.outline,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    live.isLive ? 'Realtime' : 'Menunggu live',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            'Data dihitung oleh MyStreaming (penonton = pengguna aplikasi '
            'ini). TikTok tidak membagikan statistik live ke aplikasi lain.',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.outline,
            ),
          ),
        ),
      ],
    );
  }
}

class _StatsGrid extends StatelessWidget {
  final LiveController live;
  final int columns;

  const _StatsGrid({required this.live, required this.columns});

  @override
  Widget build(BuildContext context) => Obx(() => _build(context));

  Widget _build(BuildContext context) {
    final on = live.isLive;
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        mainAxisExtent: 140,
      ),
      children: [
        StatCard(
          label: 'Penonton',
          value: compactNumber(on ? live.viewers.value : 0),
          icon: Icons.visibility_rounded,
          color: AppColors.blue,
          secondColor: AppColors.blueLight,
        ),
        StatCard(
          label: 'Puncak penonton',
          value: compactNumber(on ? live.peakViewers.value : 0),
          icon: Icons.trending_up_rounded,
          color: AppColors.purple,
          secondColor: AppColors.purpleLight,
        ),
        // Durasi diperbarui tiap detik tanpa menggambar ulang seluruh dashboard.
        _EverySecond(
          enabled: on,
          builder: (_) => StatCard(
            label: 'Durasi live',
            value: on ? formatDuration(live.duration) : '00:00:00',
            icon: Icons.timer_outlined,
            color: AppColors.indigo,
            secondColor: AppColors.blue,
          ),
        ),
        // Latensi = waktu pulang-pergi permintaan terakhir ke backend.
        Obx(() {
          // Selalu baca nilai reaktif agar Obx terdaftar sebagai pendengar.
          final ms = live.latencyMs.value;
          return StatCard(
            label: 'Latensi pembaruan',
            value: '${on ? ms : 0} ms',
            icon: Icons.speed_rounded,
            color: AppColors.blue,
            secondColor: AppColors.purple,
          );
        }),
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Penggambar ulang tiap detik (hanya bagian kecil, mis. durasi)
// ---------------------------------------------------------------------------
class _EverySecond extends StatefulWidget {
  final WidgetBuilder builder;
  final bool enabled;

  const _EverySecond({required this.builder, this.enabled = true});

  @override
  State<_EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends State<_EverySecond> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(covariant _EverySecond oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) _sync();
  }

  void _sync() {
    _timer?.cancel();
    _timer = widget.enabled
        ? Timer.periodic(const Duration(seconds: 1), (_) {
            if (mounted) setState(() {});
          })
        : null;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

// ---------------------------------------------------------------------------
// Ornamen
// ---------------------------------------------------------------------------
class _Ring extends StatelessWidget {
  final double size;
  const _Ring({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.12),
          width: size * 0.12,
        ),
      ),
    );
  }
}

class _GlassChip extends StatelessWidget {
  final IconData icon;
  final String label;

  const _GlassChip({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white),
          const SizedBox(width: 5),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Kartu saat MENUNGGU live dimulai di TikTok
// ---------------------------------------------------------------------------
class _WaitingTikTokCard extends StatelessWidget {
  final LiveSession session;
  final bool large;

  const _WaitingTikTokCard({required this.session, required this.large});

  void _snack(BuildContext context, String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final flow = Get.find<TikTokLiveController>();
    return Card(
      child: Padding(
        padding: EdgeInsets.all(large ? 28 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.warning.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(99),
              ),
              child: const Text(
                'MENUNGGU LIVE DI TIKTOK',
                style: TextStyle(
                  color: AppColors.warning,
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                  letterSpacing: 0.8,
                ),
              ),
            ),
            SizedBox(height: large ? 24 : 18),
            Text(
              session.title,
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Mulai live di aplikasi TikTok dengan judul ini. Setelah live '
              'berjalan, tekan "Sudah live di TikTok".',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 20),
            Obx(
              () => GradientButton(
                onPressed: flow.busy.value
                    ? null
                    : () async {
                        final error = await flow.confirm();
                        if (context.mounted) {
                          _snack(
                            context,
                            error ?? 'Live berjalan: ${session.title}',
                          );
                        }
                      },
                icon: Icons.check_circle_rounded,
                label: 'Sudah live di TikTok',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final ok = await flow.openTikTok();
                      if (!ok && context.mounted) {
                        _snack(context, 'Aplikasi TikTok tidak bisa dibuka.');
                      }
                    },
                    icon: const Icon(Icons.open_in_new_rounded),
                    label: const Text('Buka TikTok'),
                  ),
                ),
                const SizedBox(width: 10),
                TextButton(onPressed: flow.cancel, child: const Text('Batal')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../models/live_stream.dart';
import '../controllers/live_controller.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../utils/time_format.dart';
import '../widgets/common.dart';
import '../widgets/status_badge.dart';

/// Detail live; ikut diperbarui realtime dari [LiveController] (GetX).
class LiveDetailScreen extends StatelessWidget {
  const LiveDetailScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final live = Get.find<LiveController>();
    return Obx(() => _LiveDetailView(live: live.snapshot));
  }
}

class _LiveDetailView extends StatelessWidget {
  final LiveStream live;

  const _LiveDetailView({required this.live});

  void _openLive(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Tautan live akan tersedia pada versi berikutnya.'),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return wide ? _buildWide(context) : _buildNarrow(context);
  }

  // ---------- HP & tablet ----------
  Widget _buildNarrow(BuildContext context) {
    final tablet = Breakpoints.of(context) != DeviceKind.phone;
    return Scaffold(
      body: AppBackground(
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: tablet ? 320 : 240,
              pinned: true,
              foregroundColor: Colors.white,
              backgroundColor: AppColors.indigo,
              title: const Text(
                'Detail Live',
                style: TextStyle(color: Colors.white),
              ),
              flexibleSpace: const FlexibleSpaceBar(background: _Player()),
            ),
            SliverToBoxAdapter(
              child: MaxWidth(
                maxWidth: 760,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                  child: _DetailInfo(live: live),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child: MaxWidth(
          maxWidth: 720,
          child: _OpenButton(
            enabled: live.isLive,
            onPressed: () => _openLive(context),
          ),
        ),
      ),
    );
  }

  // ---------- Laptop ----------
  Widget _buildWide(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(title: const Text('Detail Live')),
      body: AppBackground(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(28, 8, 28, 28),
            child: MaxWidth(
              maxWidth: 1200,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(24),
                          child: const AspectRatio(
                            aspectRatio: 16 / 9,
                            child: _Player(),
                          ),
                        ),
                        const SizedBox(height: 24),
                        const SectionHeader(title: 'Deskripsi'),
                        Text(
                          live.description,
                          style: theme.textTheme.bodyLarge?.copyWith(
                            height: 1.6,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 28),
                  SizedBox(
                    width: 360,
                    child: Card(
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _DetailInfo(live: live, showDescription: false),
                            const SizedBox(height: 20),
                            _OpenButton(
                              enabled: live.isLive,
                              onPressed: () => _openLive(context),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Area "pemutar" bergradasi dengan tombol play.
class _Player extends StatelessWidget {
  const _Player();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppColors.heroGradient),
      child: Center(
        child: Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.2),
            shape: BoxShape.circle,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.35),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 24,
              ),
            ],
          ),
          child: const Icon(
            Icons.play_arrow_rounded,
            size: 52,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}

class _OpenButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onPressed;

  const _OpenButton({required this.enabled, required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return GradientButton(
      onPressed: enabled ? onPressed : null,
      icon: Icons.open_in_new_rounded,
      label: 'Buka live streaming',
    );
  }
}

class _DetailInfo extends StatelessWidget {
  final LiveStream live;
  final bool showDescription;

  const _DetailInfo({required this.live, this.showDescription = true});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            StatusBadge(isLive: live.isLive),
            const Spacer(),
            Text(
              live.id,
              style: theme.textTheme.labelMedium?.copyWith(
                color: theme.colorScheme.outline,
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        Text(
          live.title,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: theme.colorScheme.primaryContainer,
              child: Icon(
                Icons.school_rounded,
                size: 18,
                color: theme.colorScheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              live.channel,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: _InfoBox(
                icon: Icons.visibility_rounded,
                color: AppColors.blue,
                label: 'Penonton',
                value: compactNumber(live.viewers),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _InfoBox(
                icon: Icons.schedule_rounded,
                color: AppColors.purple,
                label: 'Mulai',
                value: live.startedAt,
              ),
            ),
          ],
        ),
        if (showDescription) ...[
          const SizedBox(height: 24),
          const SectionHeader(title: 'Deskripsi'),
          Text(
            live.description,
            style: theme.textTheme.bodyLarge?.copyWith(
              height: 1.5,
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}

class _InfoBox extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;

  const _InfoBox({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            IconChip(icon: icon, color: color, size: 38, solid: true),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    label,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

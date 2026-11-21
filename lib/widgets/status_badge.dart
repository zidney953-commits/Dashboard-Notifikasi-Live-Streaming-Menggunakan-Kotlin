import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Badge status LIVE / OFFLINE dengan titik berkedip saat live.
class StatusBadge extends StatefulWidget {
  final bool isLive;

  /// true jika badge diletakkan di atas latar gelap/gradien.
  final bool onDark;

  const StatusBadge({super.key, required this.isLive, this.onDark = false});

  @override
  State<StatusBadge> createState() => _StatusBadgeState();
}

class _StatusBadgeState extends State<StatusBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    // Dibuat langsung (bukan lazy) agar aman saat badge OFFLINE di-dispose.
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.isLive) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant StatusBadge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLive && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.isLive) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final live = widget.isLive;
    final Color background;
    final Color foreground;

    if (live) {
      background = AppColors.live;
      foreground = Colors.white;
    } else if (widget.onDark) {
      background = Colors.white.withValues(alpha: 0.2);
      foreground = Colors.white;
    } else {
      background = Theme.of(context).colorScheme.surfaceContainerHighest;
      foreground = Theme.of(context).colorScheme.onSurfaceVariant;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          FadeTransition(
            opacity: live
                ? Tween(begin: 0.35, end: 1.0).animate(_controller)
                : const AlwaysStoppedAnimation(1),
            child: Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: foreground,
                shape: BoxShape.circle,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            live ? 'LIVE' : 'OFFLINE',
            style: TextStyle(
              color: foreground,
              fontWeight: FontWeight.w800,
              fontSize: 11,
              letterSpacing: 0.8,
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../config.dart' as config;
import '../controllers/app_controllers.dart';
import '../controllers/tiktok_controller.dart';
import '../services/tiktok_service.dart';
import '../theme/app_theme.dart';
import '../utils/responsive.dart';
import '../widgets/common.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  // Preferensi lokal sederhana (setState diperbolehkan untuk kebutuhan kecil).
  bool notificationsEnabled = true;
  bool soundEnabled = true;

  TikTokController get tiktok => Get.find<TikTokController>();
  ThemeController get themeCtrl => Get.find<ThemeController>();

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _connect() async {
    final error = await tiktok.connect();
    if (error != null) _snack(error);
  }

  Future<void> _disconnect() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Putuskan TikTok?'),
        content: const Text(
          'Akun TikTok tidak akan lagi terhubung ke MyStreaming. '
          'Kamu bisa menghubungkannya lagi kapan saja.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Putuskan'),
          ),
        ],
      ),
    );
    if (yes != true) return;
    _snack(await tiktok.disconnect() ?? 'Koneksi TikTok diputus.');
  }

  Widget _tiktokAvatar(TikTokUser user) {
    final initial = user.displayName.isNotEmpty
        ? user.displayName.characters.first.toUpperCase()
        : '?';
    final fallback = Container(
      decoration: const BoxDecoration(gradient: AppColors.heroGradient),
      alignment: Alignment.center,
      child: Text(
        initial,
        style: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w800,
          fontSize: 20,
        ),
      ),
    );
    return Container(
      width: 52,
      height: 52,
      padding: const EdgeInsets.all(2.5),
      decoration: const BoxDecoration(
        gradient: AppColors.primaryGradient,
        shape: BoxShape.circle,
      ),
      child: ClipOval(
        child: user.hasAvatar
            ? Image.network(
                tiktok.avatarUrl(user),
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => fallback,
              )
            : fallback,
      ),
    );
  }

  Widget _tiktokCard(ThemeData theme) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Obx(() {
          final user = tiktok.user.value;
          final waiting = tiktok.waitingLogin.value;
          final checking = tiktok.checking.value;
          final busy = tiktok.busy.value;
          final reachable = tiktok.backendReachable.value;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (user != null)
                    _tiktokAvatar(user)
                  else
                    const IconChip(
                      icon: Icons.music_note_rounded,
                      color: AppColors.blue,
                      secondColor: AppColors.purple,
                      size: 48,
                      solid: true,
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.displayName ?? 'TikTok',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            Icon(
                              user != null
                                  ? Icons.check_circle_rounded
                                  : Icons.link_off_rounded,
                              size: 14,
                              color: user != null
                                  ? AppColors.success
                                  : theme.colorScheme.onSurfaceVariant,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              user != null
                                  ? 'Terhubung dengan TikTok'
                                  : waiting
                                  ? 'Menunggu login…'
                                  : 'Belum terhubung',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: user != null
                                    ? AppColors.success
                                    : theme.colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Periksa ulang',
                    onPressed: checking ? null : () => tiktok.checkStatus(),
                    icon: checking
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (waiting) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: const LinearProgressIndicator(minHeight: 4),
                ),
                const SizedBox(height: 10),
                Text(
                  'Selesaikan login di halaman TikTok yang terbuka, lalu kembali '
                  'ke aplikasi ini. Status akan diperbarui otomatis.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: tiktok.stopWaiting,
                    child: const Text('Batal menunggu'),
                  ),
                ),
              ] else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.5,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        reachable
                            ? Icons.cloud_done_rounded
                            : Icons.cloud_off_rounded,
                        size: 18,
                        color: reachable
                            ? AppColors.success
                            : theme.colorScheme.outline,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          tiktok.statusMessage.value,
                          style: theme.textTheme.bodySmall,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              if (user != null)
                OutlinedButton.icon(
                  onPressed: busy ? null : _disconnect,
                  icon: const Icon(Icons.link_off_rounded),
                  label: const Text('Putuskan koneksi'),
                )
              else
                GradientButton(
                  onPressed: busy || waiting || !reachable ? null : _connect,
                  icon: Icons.link_rounded,
                  label: busy ? 'Membuka TikTok…' : 'Hubungkan TikTok',
                ),
              const SizedBox(height: 10),
              Text(
                'Login dilakukan di halaman resmi TikTok. MyStreaming hanya '
                'membaca nama & foto profil, tidak pernah memposting.',
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.outline,
                ),
              ),
            ],
          );
        }),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final wide = Breakpoints.of(context) != DeviceKind.phone;

    return ListView(
      padding: EdgeInsets.fromLTRB(wide ? 28 : 20, 16, wide ? 28 : 20, 24),
      children: [
        MaxWidth(
          maxWidth: 760,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Pengaturan',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 20),

              // Tampilan (GetX: ThemeController)
              const SectionHeader(title: 'Tampilan'),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Obx(
                    () => SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_rounded),
                            label: Text('Sistem'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_rounded),
                            label: Text('Terang'),
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_rounded),
                            label: Text('Gelap'),
                          ),
                        ],
                        selected: {themeCtrl.mode.value},
                        onSelectionChanged: (v) => themeCtrl.setMode(v.first),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // Notifikasi
              const SectionHeader(title: 'Notifikasi'),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      value: notificationsEnabled,
                      onChanged: (v) =>
                          setState(() => notificationsEnabled = v),
                      secondary: const IconChip(
                        icon: Icons.notifications_active_rounded,
                        color: AppColors.purple,
                        size: 36,
                      ),
                      title: const Text('Notifikasi live'),
                      subtitle: const Text('Beri tahu saat live dimulai'),
                    ),
                    const Divider(indent: 68),
                    SwitchListTile(
                      value: soundEnabled && notificationsEnabled,
                      onChanged: notificationsEnabled
                          ? (v) => setState(() => soundEnabled = v)
                          : null,
                      secondary: const IconChip(
                        icon: Icons.volume_up_rounded,
                        color: AppColors.blue,
                        size: 36,
                      ),
                      title: const Text('Suara'),
                      subtitle: const Text('Putar suara saat notifikasi masuk'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Koneksi akun (GetX: TikTokController)
              const SectionHeader(title: 'Koneksi akun'),
              _tiktokCard(theme),
              const SizedBox(height: 24),

              // Tentang
              const SectionHeader(title: 'Tentang'),
              const Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: IconChip(
                        icon: Icons.live_tv_rounded,
                        color: AppColors.purple,
                        size: 36,
                      ),
                      title: Text('MyStreaming'),
                      subtitle: Text('Versi 1.0.0'),
                    ),
                    Divider(indent: 68),
                    ListTile(
                      leading: IconChip(
                        icon: Icons.storage_rounded,
                        color: AppColors.blue,
                        size: 36,
                      ),
                      title: Text('Database & REST API'),
                      subtitle: Text('Supabase • ${config.supabaseUrl}'),
                    ),
                    Divider(indent: 68),
                    ListTile(
                      leading: IconChip(
                        icon: Icons.dns_rounded,
                        color: AppColors.indigo,
                        size: 36,
                      ),
                      title: Text('Server login TikTok'),
                      subtitle: Text(config.backendUrl),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  'Dashboard Notifikasi Live Streaming',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.outline,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'config.dart';
import 'controllers/tiktok_live_controller.dart';
import 'controllers/alarm_controller.dart';
import 'controllers/app_controllers.dart';
import 'controllers/live_controller.dart';
import 'controllers/notification_controller.dart';
import 'controllers/session_controller.dart';
import 'controllers/tiktok_controller.dart';
import 'models/live_stream.dart';
import 'screens/home_screen.dart';
import 'screens/live_detail_screen.dart';
import 'screens/notifications_screen.dart';
import 'screens/sessions_screen.dart';
import 'screens/settings_screen.dart';
import 'services/system_alarm_service.dart';
import 'services/supabase_api.dart';
import 'services/tiktok_service.dart';
import 'theme/app_theme.dart';
import 'utils/responsive.dart';
import 'widgets/logo_mark.dart';
import 'widgets/status_badge.dart';

const String appName = 'MyStreaming';

/// Indeks tab.
const int _tabDashboard = 0;
const int _tabNotifications = 2;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Alarm pengingat jadwal di sistem Android (bunyi walau di luar aplikasi).
  await SystemAlarmService.instance.init();
  // Tanpa kunci orientasi: tampilan menyesuaikan HP, tablet, dan laptop.
  runApp(const MyStreamingApp());
}

/// Mendaftarkan semua controller GetX.
///
/// [api] dan [tiktok] bisa diganti saat pengujian; [live] = false mematikan
/// pembaruan berkala (polling) agar pengujian tidak menunggu timer.
class AppBinding extends Bindings {
  final SupabaseApi? api;
  final TikTokService? tiktok;
  final bool live;

  AppBinding({this.api, this.tiktok, this.live = true});

  @override
  void dependencies() {
    final supabase =
        api ?? SupabaseApi(baseUrl: supabaseUrl, apiKey: supabaseKey);
    Get.put<SupabaseApi>(supabase, permanent: true);
    Get.put(NavController(), permanent: true);
    Get.put(ThemeController(), permanent: true);
    Get.put(SettingsController(), permanent: true);
    Get.put(LiveController(api: supabase, autoStart: live), permanent: true);
    Get.put(SessionController(api: supabase, autoLoad: live), permanent: true);
    Get.put(
      NotificationController(api: supabase, autoStart: live),
      permanent: true,
    );
    Get.put(AlarmController(), permanent: true);
    Get.put(
      TikTokController(
        service: tiktok ?? TikTokService(tiktokFunctionUrl),
        autoLoad: live,
      ),
      permanent: true,
    );
    Get.put(TikTokLiveController(autoLoad: live), permanent: true);
  }
}

/// Root aplikasi: GetMaterialApp + tema terang/gelap dari [ThemeController].
class MyStreamingApp extends StatefulWidget {
  final AppBinding? binding;

  const MyStreamingApp({super.key, this.binding});

  @override
  State<MyStreamingApp> createState() => _MyStreamingAppState();
}

class _MyStreamingAppState extends State<MyStreamingApp> {
  @override
  void initState() {
    super.initState();
    // Daftarkan controller GetX sekali saat aplikasi dibuka.
    (widget.binding ?? AppBinding()).dependencies();
  }

  @override
  Widget build(BuildContext context) {
    final themeCtrl = Get.find<ThemeController>();
    return Obx(
      () => GetMaterialApp(
        debugShowCheckedModeBanner: false,
        title: appName,
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeCtrl.mode.value,
        home: const DashboardShell(),
      ),
    );
  }
}

/// Kerangka utama dengan navigasi (bawah / rail / sidebar).
class DashboardShell extends StatelessWidget {
  const DashboardShell({super.key});

  NavController get nav => Get.find<NavController>();

  void _openLiveDetail() =>
      Get.to(() => const LiveDetailScreen(), routeName: '/live');

  Widget _buildPage(int index) {
    switch (index) {
      case 1:
        return const SessionsScreen(key: ValueKey('sessions'));
      case _tabNotifications:
        return const NotificationsScreen(key: ValueKey('notifications'));
      case 3:
        return const SettingsScreen(key: ValueKey('settings'));
      default:
        return HomeScreen(
          key: const ValueKey('home'),
          onOpenLive: _openLiveDetail,
          onNotifications: () => nav.go(_tabNotifications),
        );
    }
  }

  Widget _badgeIcon(IconData icon, int index, int unread) => Badge(
    isLabelVisible: index == _tabNotifications && unread > 0,
    label: Text('$unread'),
    child: Icon(icon),
  );

  @override
  Widget build(BuildContext context) {
    final screen = Breakpoints.of(context);
    final notif = Get.find<NotificationController>();
    final live = Get.find<LiveController>();

    return Obx(() {
      final index = nav.index.value;
      final unread = notif.unreadCount;
      final page = AnimatedSwitcher(
        duration: const Duration(milliseconds: 220),
        child: _buildPage(index),
      );

      // HP: navigasi bawah.
      if (screen == DeviceKind.phone) {
        return Scaffold(
          body: AppBackground(child: SafeArea(bottom: false, child: page)),
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: nav.go,
            destinations: [
              for (var i = 0; i < _navItems.length; i++)
                NavigationDestination(
                  icon: _badgeIcon(_navItems[i].icon, i, unread),
                  selectedIcon: _badgeIcon(
                    _navItems[i].selectedIcon,
                    i,
                    unread,
                  ),
                  label: _navItems[i].label,
                ),
            ],
          ),
        );
      }

      final theme = Theme.of(context);
      final cardColor = theme.cardTheme.color;

      // Tablet: rail di kiri. Laptop: sidebar lebar dengan label.
      final Widget sideNav = screen == DeviceKind.tablet
          ? NavigationRail(
              backgroundColor: cardColor,
              selectedIndex: index,
              onDestinationSelected: nav.go,
              labelType: NavigationRailLabelType.all,
              groupAlignment: -0.85,
              leading: const Padding(
                padding: EdgeInsets.only(top: 8, bottom: 16),
                child: AppLogo(size: 44),
              ),
              destinations: [
                for (var i = 0; i < _navItems.length; i++)
                  NavigationRailDestination(
                    icon: _badgeIcon(_navItems[i].icon, i, unread),
                    selectedIcon: _badgeIcon(
                      _navItems[i].selectedIcon,
                      i,
                      unread,
                    ),
                    label: Text(_navItems[i].label),
                  ),
              ],
            )
          : _DesktopSidebar(
              selectedIndex: index,
              unread: unread,
              live: live.snapshot,
              onSelect: nav.go,
              onOpenLive: index == _tabDashboard || live.isLive
                  ? _openLiveDetail
                  : () => nav.go(_tabDashboard),
            );

      return Scaffold(
        body: AppBackground(
          child: SafeArea(
            child: Row(
              children: [
                sideNav,
                VerticalDivider(width: 1, color: theme.dividerTheme.color),
                Expanded(child: page),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _NavItem {
  final IconData icon;
  final IconData selectedIcon;
  final String label;
  const _NavItem(this.icon, this.selectedIcon, this.label);
}

const List<_NavItem> _navItems = [
  _NavItem(
    Icons.space_dashboard_outlined,
    Icons.space_dashboard_rounded,
    'Dashboard',
  ),
  _NavItem(Icons.event_note_outlined, Icons.event_note_rounded, 'Jadwal'),
  _NavItem(
    Icons.notifications_none_rounded,
    Icons.notifications_rounded,
    'Notifikasi',
  ),
  _NavItem(Icons.settings_outlined, Icons.settings_rounded, 'Pengaturan'),
];

/// Item menu sidebar; yang aktif bergradien biru → ungu.
class _SidebarItem extends StatelessWidget {
  final _NavItem item;
  final bool selected;
  final int? badge;
  final VoidCallback onTap;

  const _SidebarItem({
    required this.item,
    required this.selected,
    required this.badge,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fg = selected ? Colors.white : scheme.onSurfaceVariant;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      decoration: BoxDecoration(
        gradient: selected ? AppColors.primaryGradient : null,
        borderRadius: BorderRadius.circular(14),
        boxShadow: selected
            ? [
                BoxShadow(
                  color: AppColors.blue.withValues(alpha: 0.28),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
            child: Row(
              children: [
                Icon(
                  selected ? item.selectedIcon : item.icon,
                  size: 22,
                  color: fg,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    item.label,
                    style: TextStyle(
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? Colors.white : scheme.onSurface,
                    ),
                  ),
                ),
                if (badge != null)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.25)
                          : AppColors.purple,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '$badge',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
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

/// Sidebar untuk laptop / desktop.
class _DesktopSidebar extends StatelessWidget {
  final int selectedIndex;
  final int unread;
  final LiveStream live;
  final ValueChanged<int> onSelect;
  final VoidCallback onOpenLive;

  const _DesktopSidebar({
    required this.selectedIndex,
    required this.unread,
    required this.live,
    required this.onSelect,
    required this.onOpenLive,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      width: 256,
      color: theme.cardTheme.color,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const AppLogo(size: 40),
              const SizedBox(width: 12),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      appName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Live Dashboard',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Padding(
            padding: const EdgeInsets.only(left: 12, bottom: 8),
            child: Text(
              'MENU',
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.outline,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          for (var i = 0; i < _navItems.length; i++)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: _SidebarItem(
                item: _navItems[i],
                selected: i == selectedIndex,
                badge: i == _tabNotifications && unread > 0 ? unread : null,
                onTap: () => onSelect(i),
              ),
            ),
          const Spacer(),
          // Kartu kecil "sedang live" di bawah sidebar.
          Material(
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: Ink(
              decoration: const BoxDecoration(gradient: AppColors.heroGradient),
              child: InkWell(
                onTap: onOpenLive,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      StatusBadge(isLive: live.isLive, onDark: true),
                      const SizedBox(height: 10),
                      Text(
                        live.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        live.channel,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Versi $appVersion',
            textAlign: TextAlign.center,
            style: theme.textTheme.labelSmall?.copyWith(color: scheme.outline),
          ),
        ],
      ),
    );
  }
}

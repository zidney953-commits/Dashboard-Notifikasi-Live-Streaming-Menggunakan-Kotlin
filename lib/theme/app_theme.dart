import 'package:flutter/material.dart';

/// Palet MyStreaming: komposisi dua warna utama, BIRU dan UNGU.
class AppColors {
  AppColors._();

  // Dua warna utama.
  static const Color blue = Color(0xFF2563EB);
  static const Color purple = Color(0xFF7C3AED);

  // Turunan untuk variasi (masih keluarga biru & ungu).
  static const Color blueLight = Color(0xFF3B82F6);
  static const Color purpleLight = Color(0xFF8B5CF6);
  static const Color indigo = Color(0xFF4F46E5);

  // Latar & permukaan mode terang.
  static const Color lightBgTop = Color(0xFFEEF3FF); // biru sangat muda
  static const Color lightBgBottom = Color(0xFFF5F1FF); // ungu sangat muda
  static const Color lightBorder = Color(0xFFE3E8F8);
  static const Color lightIndicator = Color(0xFFE4E8FF);
  static const Color ink = Color(0xFF0F172A); // teks utama
  static const Color inkMuted = Color(0xFF64748B); // teks sekunder

  // Latar & permukaan mode gelap.
  static const Color darkBgTop = Color(0xFF0B1022);
  static const Color darkBgBottom = Color(0xFF130E26);
  static const Color darkCard = Color(0xFF161B2E);

  // Warna status (dipakai seperlunya saja).
  static const Color live = Color(0xFFEF4444);
  static const Color success = Color(0xFF10B981);
  static const Color warning = Color(0xFFF59E0B);

  // Alias lama agar kode lama tetap jalan.
  static const Color seed = blue;

  /// Gradien utama biru → ungu (kartu live, logo, tombol utama).
  static const LinearGradient heroGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [blue, indigo, purple],
  );

  static const LinearGradient primaryGradient = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [blue, purple],
  );

  /// Latar belakang halaman (gradien lembut biru → ungu).
  static LinearGradient background(Brightness b) => LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: b == Brightness.dark
        ? const [darkBgTop, darkBgBottom]
        : const [lightBgTop, Color(0xFFF7F8FF), lightBgBottom],
  );
}

class AppTheme {
  AppTheme._();

  static ThemeData get light => _build(Brightness.light);
  static ThemeData get dark => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;

    final base = ColorScheme.fromSeed(
      seedColor: AppColors.blue,
      brightness: brightness,
    );
    final scheme = base.copyWith(
      primary: isDark ? const Color(0xFF7AA2FF) : AppColors.blue,
      onPrimary: isDark ? const Color(0xFF0B1022) : Colors.white,
      primaryContainer: isDark
          ? const Color(0xFF1E2A55)
          : AppColors.lightIndicator,
      onPrimaryContainer: isDark ? const Color(0xFFDCE4FF) : AppColors.indigo,
      secondary: isDark ? const Color(0xFFB79CFF) : AppColors.purple,
      onSecondary: Colors.white,
      secondaryContainer: isDark
          ? const Color(0xFF2B1F55)
          : const Color(0xFFEDE7FF),
      onSecondaryContainer: isDark
          ? const Color(0xFFE9DDFF)
          : const Color(0xFF4C1D95),
      tertiary: isDark ? const Color(0xFFB79CFF) : AppColors.purple,
      surface: isDark ? AppColors.darkCard : Colors.white,
      onSurface: isDark ? const Color(0xFFE6E9F5) : AppColors.ink,
      onSurfaceVariant: isDark ? const Color(0xFF9AA3BF) : AppColors.inkMuted,
      outline: isDark ? const Color(0xFF5B6380) : const Color(0xFF94A3B8),
      outlineVariant: isDark
          ? Colors.white.withValues(alpha: 0.08)
          : AppColors.lightBorder,
    );

    final cardColor = isDark ? AppColors.darkCard : Colors.white;
    final borderColor = scheme.outlineVariant;
    final radius = BorderRadius.circular(20);

    final textTheme =
        (isDark
                ? Typography.material2021().white
                : Typography.material2021().black)
            .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface)
            .copyWith(
              headlineSmall: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
              titleLarge: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.2,
              ),
            )
            .apply(bodyColor: scheme.onSurface, displayColor: scheme.onSurface);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      textTheme: textTheme,
      // Latar asli digambar oleh AppBackground (gradien).
      scaffoldBackgroundColor: isDark
          ? AppColors.darkBgTop
          : AppColors.lightBgTop,
      splashFactory: InkSparkle.splashFactory,
      cardTheme: CardThemeData(
        color: cardColor,
        elevation: isDark ? 0 : 3,
        shadowColor: AppColors.blue.withValues(alpha: 0.10),
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: borderColor),
        ),
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        foregroundColor: scheme.onSurface,
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 20,
          fontWeight: FontWeight.w700,
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        shadowColor: AppColors.blue.withValues(alpha: 0.12),
        elevation: isDark ? 0 : 8,
        indicatorColor: scheme.primaryContainer,
        height: 70,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            color: states.contains(WidgetState.selected)
                ? scheme.primary
                : scheme.onSurfaceVariant,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w700
                : FontWeight.w500,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: cardColor,
        indicatorColor: scheme.primaryContainer,
        selectedIconTheme: IconThemeData(color: scheme.primary),
        unselectedIconTheme: IconThemeData(color: scheme.onSurfaceVariant),
        selectedLabelTextStyle: TextStyle(
          color: scheme.primary,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
        unselectedLabelTextStyle: TextStyle(
          color: scheme.onSurfaceVariant,
          fontWeight: FontWeight.w500,
          fontSize: 12,
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          foregroundColor: scheme.primary,
          side: BorderSide(
            color: scheme.primary.withValues(alpha: 0.35),
            width: 1.4,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: IconButton.styleFrom(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
          side: WidgetStatePropertyAll(BorderSide(color: borderColor)),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.primaryContainer
                : Colors.transparent,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : scheme.onSurfaceVariant,
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Colors.white : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? scheme.primary : null,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? Colors.transparent : null,
        ),
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: AppColors.purple,
        textColor: Colors.white,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: scheme.primary),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark ? const Color(0xFF232A45) : AppColors.ink,
        contentTextStyle: const TextStyle(color: Colors.white),
        actionTextColor: const Color(0xFFA5B4FC),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),
      dividerTheme: DividerThemeData(color: borderColor, space: 1),
      listTileTheme: ListTileThemeData(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
        titleTextStyle: TextStyle(
          color: scheme.onSurface,
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
        subtitleTextStyle: TextStyle(
          color: scheme.onSurfaceVariant,
          fontSize: 13,
        ),
      ),
    );
  }
}

/// Latar belakang gradien biru–ungu lembut untuk seluruh halaman.
class AppBackground extends StatelessWidget {
  final Widget child;

  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    return DecoratedBox(
      decoration: BoxDecoration(gradient: AppColors.background(brightness)),
      child: Stack(
        children: [
          // Dua "cahaya" dekoratif: biru di kiri atas, ungu di kanan bawah.
          Positioned(
            top: -120,
            left: -80,
            child: _Glow(
              color: AppColors.blue.withValues(alpha: isDark ? 0.18 : 0.10),
              size: 320,
            ),
          ),
          Positioned(
            bottom: -140,
            right: -100,
            child: _Glow(
              color: AppColors.purple.withValues(alpha: isDark ? 0.18 : 0.10),
              size: 360,
            ),
          ),
          Positioned.fill(child: child),
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  final Color color;
  final double size;

  const _Glow({required this.color, required this.size});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(colors: [color, color.withValues(alpha: 0)]),
        ),
      ),
    );
  }
}

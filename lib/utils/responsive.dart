import 'package:flutter/widgets.dart';

/// Tiga ukuran layar yang didukung MyStreaming.
enum DeviceKind { phone, tablet, desktop }

class Breakpoints {
  Breakpoints._();

  /// Lebar < 600 = HP.
  static const double tablet = 600;

  /// Lebar >= 1024 = laptop / desktop.
  static const double desktop = 1024;

  static DeviceKind of(BuildContext context) =>
      fromWidth(MediaQuery.sizeOf(context).width);

  static DeviceKind fromWidth(double width) {
    if (width >= desktop) return DeviceKind.desktop;
    if (width >= tablet) return DeviceKind.tablet;
    return DeviceKind.phone;
  }
}

/// Membatasi lebar konten agar tidak terlalu melebar di layar besar.
class MaxWidth extends StatelessWidget {
  final double maxWidth;
  final Widget child;

  const MaxWidth({super.key, required this.maxWidth, required this.child});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'logo_data.dart';

/// Ikon aplikasi: kotak gradien biru → ungu berisi logo putih.
class AppLogo extends StatelessWidget {
  final double size;
  const AppLogo({super.key, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        gradient: AppColors.heroGradient,
        borderRadius: BorderRadius.circular(size * 0.3),
        boxShadow: [
          BoxShadow(
            color: AppColors.purple.withValues(alpha: 0.35),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Center(child: LogoMark(size: size * 0.6)),
    );
  }
}

/// Logo MyStreaming: tanda "<" bersudut tumpul dengan segitiga play,
/// batang tegak, serta ubin bel & rumah yang berlubang.
/// Digambar sebagai vektor sehingga tajam di semua ukuran.
class LogoMark extends StatelessWidget {
  final double size;
  final Color color;

  const LogoMark({super.key, required this.size, this.color = Colors.white});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _LogoPainter(color)),
    );
  }
}

class _LogoPainter extends CustomPainter {
  final Color color;

  _LogoPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    // Bentuk logo berasal dari logo_data.dart (dibuat oleh tool/make_icon.py).
    final w = logoBounds.width, h = logoBounds.height;
    final scale = (size.width / w < size.height / h)
        ? size.width / w
        : size.height / h;
    final dx = (size.width - w * scale) / 2 - logoBounds.left * scale;
    final dy = (size.height - h * scale) / 2 - logoBounds.top * scale;
    Offset tf(Offset p) => Offset(dx + p.dx * scale, dy + p.dy * scale);

    // Gambar di layer terpisah agar lubang (bel & rumah) benar-benar
    // transparan dan memperlihatkan latar di belakangnya.
    canvas.saveLayer(Offset.zero & size, Paint());
    final fill = Paint()
      ..color = color
      ..isAntiAlias = true;
    for (final shape in logoFills) {
      canvas.drawPath(
        Path()..addPolygon([for (final p in shape) tf(p)], true),
        fill,
      );
    }
    final clear = Paint()
      ..blendMode = BlendMode.clear
      ..isAntiAlias = true;
    for (final group in logoCuts) {
      final path = Path()..fillType = PathFillType.evenOdd;
      for (final shape in group) {
        path.addPolygon([for (final p in shape) tf(p)], true);
      }
      canvas.drawPath(path, clear);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _LogoPainter old) => old.color != color;
}

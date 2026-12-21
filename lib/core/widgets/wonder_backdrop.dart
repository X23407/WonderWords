import 'package:flutter/material.dart';
import 'package:wow_clone/core/theme/wonder_palette.dart';

/// Travel-inspired gradient backdrop with subtle landmark silhouettes painted
/// in code. Swap this widget's background layer with `Image.asset(...)` when
/// you add real Wonder photography later.
class WonderBackdrop extends StatelessWidget {
  const WonderBackdrop({
    super.key,
    required this.palette,
    required this.child,
  });

  final WonderPalette palette;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                palette.bgTop,
                Color.lerp(palette.bgTop, palette.bgBottom, 0.55)!,
                palette.bgBottom,
              ],
            ),
          ),
        ),
        Positioned(
          top: 40,
          right: -30,
          child: Container(
            width: 170,
            height: 170,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: 0.22),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: 220,
          child: IgnorePointer(
            child: CustomPaint(
              painter: _LandmarkSilhouettePainter(
                silhouette: palette.silhouette,
                color: palette.accent.withValues(alpha: 0.16),
                highlight: Colors.white.withValues(alpha: 0.10),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

class _LandmarkSilhouettePainter extends CustomPainter {
  const _LandmarkSilhouettePainter({
    required this.silhouette,
    required this.color,
    required this.highlight,
  });

  final String silhouette;
  final Color color;
  final Color highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final fill = Paint()..color = color;
    final light = Paint()..color = highlight;

    switch (silhouette) {
      case 'pyramids':
        final p1 = Path()
          ..moveTo(-20, h)
          ..lineTo(w * 0.28, h * 0.28)
          ..lineTo(w * 0.62, h)
          ..close();
        final p2 = Path()
          ..moveTo(w * 0.42, h)
          ..lineTo(w * 0.72, h * 0.42)
          ..lineTo(w * 1.05, h)
          ..close();
        final dune = Path()
          ..moveTo(0, h * 0.80)
          ..quadraticBezierTo(w * 0.35, h * 0.66, w * 0.72, h * 0.82)
          ..quadraticBezierTo(w * 0.90, h * 0.90, w, h * 0.76)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(p1, fill);
        canvas.drawPath(p2, fill);
        canvas.drawPath(dune, light);
        break;
      case 'domes':
        final hill = Path()
          ..moveTo(0, h)
          ..lineTo(0, h * 0.62)
          ..quadraticBezierTo(w * 0.5, h * 0.35, w, h * 0.65)
          ..lineTo(w, h)
          ..close();
        canvas.drawPath(hill, fill);
        canvas.drawCircle(Offset(w * 0.26, h * 0.55), 34, fill);
        canvas.drawCircle(Offset(w * 0.68, h * 0.50), 42, fill);
        canvas.drawRect(Rect.fromLTWH(w * 0.16, h * 0.55, w * 0.20, h * 0.45), fill);
        canvas.drawRect(Rect.fromLTWH(w * 0.56, h * 0.50, w * 0.24, h * 0.50), fill);
        final wave = Path()
          ..moveTo(0, h * 0.85)
          ..quadraticBezierTo(w * 0.25, h * 0.78, w * 0.5, h * 0.86)
          ..quadraticBezierTo(w * 0.75, h * 0.93, w, h * 0.84)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(wave, light);
        break;
      case 'pagoda':
        final base = Path()
          ..moveTo(0, h)
          ..lineTo(0, h * 0.72)
          ..quadraticBezierTo(w * 0.48, h * 0.55, w, h * 0.75)
          ..lineTo(w, h)
          ..close();
        canvas.drawPath(base, light);
        final cx = w * 0.74;
        for (var i = 0; i < 3; i++) {
          final y = h * (0.28 + i * 0.16);
          final rw = 42.0 + i * 24.0;
          final roof = Path()
            ..moveTo(cx - rw * 0.62, y + 14)
            ..quadraticBezierTo(cx, y - 6, cx + rw * 0.62, y + 14)
            ..lineTo(cx + rw * 0.42, y + 20)
            ..lineTo(cx - rw * 0.42, y + 20)
            ..close();
          canvas.drawPath(roof, fill);
          canvas.drawRect(Rect.fromLTWH(cx - rw * 0.26, y + 20, rw * 0.52, 22), fill);
        }
        canvas.drawCircle(Offset(w * 0.2, h * 0.35), 22, light);
        canvas.drawCircle(Offset(w * 0.32, h * 0.25), 14, light);
        break;
      default:
        final m1 = Path()
          ..moveTo(-20, h)
          ..lineTo(w * 0.22, h * 0.34)
          ..lineTo(w * 0.54, h)
          ..close();
        final m2 = Path()
          ..moveTo(w * 0.32, h)
          ..lineTo(w * 0.68, h * 0.22)
          ..lineTo(w * 1.08, h)
          ..close();
        final ridge = Path()
          ..moveTo(0, h * 0.76)
          ..lineTo(w * 0.35, h * 0.58)
          ..lineTo(w * 0.62, h * 0.74)
          ..lineTo(w, h * 0.55)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close();
        canvas.drawPath(m1, fill);
        canvas.drawPath(m2, fill);
        canvas.drawPath(ridge, light);
    }
  }

  @override
  bool shouldRepaint(covariant _LandmarkSilhouettePainter oldDelegate) {
    return oldDelegate.silhouette != silhouette || oldDelegate.color != color;
  }
}

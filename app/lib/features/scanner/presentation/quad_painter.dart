import 'package:material_ui/material_ui.dart';

import '../../../core/vision/geometry.dart';

/// Draws a document outline in normalized coordinates over a box.
class QuadPainter extends CustomPainter {
  QuadPainter({
    required this.quad,
    required this.color,
    this.progress = 0,
    this.handles = false,
    this.activeIndex,
    this.outlined = false,
  });

  final Quad? quad;
  final Color color;

  /// 0..1 auto-capture progress, drawn as fill intensity.
  final double progress;
  final bool handles;
  final int? activeIndex;

  /// Draws a wide dark line under the coloured one, so the outline reads on
  /// any background (light paper, dark desk, camera noise).
  final bool outlined;

  @override
  void paint(Canvas canvas, Size size) {
    final q = quad;
    if (q == null) return;
    final pts = q.points.map((p) => Offset(p.x * size.width, p.y * size.height)).toList();
    final path = Path()..addPolygon(pts, true);
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.12 + 0.25 * progress));
    if (outlined) {
      canvas.drawPath(
        path,
        Paint()
          ..color = Colors.black.withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7
          ..strokeJoin = StrokeJoin.round,
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round,
    );
    if (handles) {
      for (var i = 0; i < 4; i++) {
        if (outlined) canvas.drawCircle(pts[i], (i == activeIndex ? 16 : 12) + 2.5, Paint()..color = Colors.black.withValues(alpha: 0.7));
        canvas.drawCircle(pts[i], i == activeIndex ? 16 : 12, Paint()..color = Colors.white);
        canvas.drawCircle(pts[i], i == activeIndex ? 16 : 12,
            Paint()
              ..color = color
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3);
      }
    }
  }

  @override
  bool shouldRepaint(QuadPainter old) =>
      old.quad != quad || old.progress != progress || old.color != color || old.activeIndex != activeIndex ||
      old.handles != handles ||
      old.outlined != outlined;
}

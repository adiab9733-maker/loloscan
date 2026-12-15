import 'package:material_ui/material_ui.dart';

import '../../../core/vision/geometry.dart';

/// Draws a document outline in normalized coordinates over a box.
class QuadPainter extends CustomPainter {
  QuadPainter({required this.quad, required this.color, this.progress = 0, this.handles = false, this.activeIndex});

  final Quad? quad;
  final Color color;

  /// 0..1 auto-capture progress, drawn as fill intensity.
  final double progress;
  final bool handles;
  final int? activeIndex;

  @override
  void paint(Canvas canvas, Size size) {
    final q = quad;
    if (q == null) return;
    final pts = q.points.map((p) => Offset(p.x * size.width, p.y * size.height)).toList();
    final path = Path()..addPolygon(pts, true);
    canvas.drawPath(path, Paint()..color = color.withValues(alpha: 0.12 + 0.25 * progress));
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
      old.quad != quad || old.progress != progress || old.color != color || old.activeIndex != activeIndex;
}

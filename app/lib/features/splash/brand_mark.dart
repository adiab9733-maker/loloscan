import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../core/theme/brand.dart';

/// Vector LoloScan mark, drawn from the same 1024-unit geometry as
/// tools/brand/generate.py, so the splash matches the app icon exactly.
class BrandMarkPainter extends CustomPainter {
  BrandMarkPainter({this.beam = 0.58, this.glow = 0, this.reveal = 1});

  /// Beam position 0..1 from the top to the bottom of the document.
  final double beam;

  /// 0..1 extra glow on the corner brackets.
  final double glow;

  /// 0..1 how much of the document is revealed (scanned) so far.
  final double reveal;

  static const _docTop = 262.0, _docBottom = 762.0;

  @override
  void paint(Canvas canvas, Size size) {
    final k = size.shortestSide / 1024;
    canvas.save();
    canvas.translate((size.width - 1024 * k) / 2, (size.height - 1024 * k) / 2);
    canvas.scale(k);

    final doc = Path()
      ..moveTo(368, 262)
      ..lineTo(602, 262)
      ..lineTo(692, 352)
      ..lineTo(692, 726)
      ..arcToPoint(const Offset(656, 762), radius: const Radius.circular(36))
      ..lineTo(368, 762)
      ..arcToPoint(const Offset(332, 726), radius: const Radius.circular(36))
      ..lineTo(332, 298)
      ..arcToPoint(const Offset(368, 262), radius: const Radius.circular(36))
      ..close();
    final beamY = _docTop + (_docBottom - _docTop) * beam;

    // Paper: white ahead of the beam, mint-tinted where already scanned.
    canvas.save();
    canvas.clipPath(doc);
    canvas.drawRect(const Rect.fromLTRB(332, 262, 692, 762), Paint()..color = Colors.white);
    canvas.drawRect(Rect.fromLTRB(332, 262, 692, beamY), Paint()..color = const Color(0xFFE3FAF3).withValues(alpha: reveal));
    canvas.restore();
    final fold = Path()
      ..moveTo(602, 262)
      ..lineTo(602, 322)
      ..arcToPoint(const Offset(632, 352), radius: const Radius.circular(30), clockwise: false)
      ..lineTo(692, 352)
      ..close();
    canvas.drawPath(fold, Paint()..color = const Color(0xFFC9EDE3));

    // "l o l o" text lines.
    final ink = Paint()..color = Brand.darkTeal;
    final ring = Paint()
      ..color = Brand.darkTeal
      ..style = PaintingStyle.stroke
      ..strokeWidth = 26;
    canvas.drawRRect(RRect.fromLTRBR(367, 372, 401, 468, const Radius.circular(17)), ink);
    canvas.drawCircle(const Offset(461, 436), 32, ring);
    canvas.drawRRect(RRect.fromLTRBR(519, 372, 553, 468, const Radius.circular(17)), ink);
    canvas.drawCircle(const Offset(613, 436), 32, ring);
    final faint = Paint()..color = Brand.darkTeal.withValues(alpha: 0.35);
    canvas.drawRRect(RRect.fromLTRBR(380, 612, 616, 636, const Radius.circular(12)), faint);
    canvas.drawRRect(RRect.fromLTRBR(380, 672, 550, 696, const Radius.circular(12)), faint);

    // Scanning beam with soft glow.
    final beamShader = const LinearGradient(
      colors: [Color(0x0056E4C1), Brand.mint, Color(0x0056E4C1)],
    ).createShader(const Rect.fromLTRB(286, 0, 738, 1));
    canvas.drawRRect(RRect.fromLTRBR(286, beamY - 32, 738, beamY + 32, const Radius.circular(32)),
        Paint()
          ..shader = beamShader
          ..color = Colors.white.withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 18));
    canvas.drawRRect(RRect.fromLTRBR(286, beamY - 9, 738, beamY + 9, const Radius.circular(9)), Paint()..shader = beamShader);

    // Corner brackets, with an optional glow pass.
    final corners = [
      _bracket(const Offset(262, 322), const Offset(262, 242), const Offset(312, 192), const Offset(392, 192)),
      _bracket(const Offset(632, 192), const Offset(712, 192), const Offset(762, 242), const Offset(762, 322)),
      _bracket(const Offset(762, 702), const Offset(762, 782), const Offset(712, 832), const Offset(632, 832)),
      _bracket(const Offset(392, 832), const Offset(312, 832), const Offset(262, 782), const Offset(262, 702)),
    ];
    final stroke = Paint()
      ..color = Brand.mint
      ..style = PaintingStyle.stroke
      ..strokeWidth = 34
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    if (glow > 0) {
      final g = Paint()
        ..color = Brand.mint.withValues(alpha: 0.55 * glow)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 34 + 30 * glow
        ..strokeCap = StrokeCap.round
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 8 + 14 * glow);
      for (final c in corners) {
        canvas.drawPath(c, g);
      }
    }
    for (final c in corners) {
      canvas.drawPath(c, stroke);
    }
    canvas.restore();
  }

  /// A corner: straight arm, 50-unit rounded turn, straight arm.
  static Path _bracket(Offset a, Offset b, Offset c, Offset d) {
    // The bend's control point is the bracket's sharp corner.
    final corner = a.dx == b.dx ? Offset(b.dx, c.dy) : Offset(c.dx, b.dy);
    return Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy)
      ..quadraticBezierTo(corner.dx, corner.dy, c.dx, c.dy)
      ..lineTo(d.dx, d.dy);
  }

  @override
  bool shouldRepaint(BrandMarkPainter old) => old.beam != beam || old.glow != glow || old.reveal != reveal;
}

/// Wordmark: "Lolo" + "Scan" in Manrope ExtraBold.
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, this.size = 40, this.onDark = true});
  final double size;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr, // the Latin wordmark never mirrors
        child: Text.rich(
          TextSpan(children: [
            TextSpan(text: 'Lolo', style: TextStyle(color: onDark ? Colors.white : Brand.darkTeal)),
            TextSpan(text: 'Scan', style: TextStyle(color: onDark ? Brand.mint : Brand.emerald)),
          ]),
          style: TextStyle(fontFamily: Brand.fontLatin, fontWeight: FontWeight.w800, fontSize: size, height: 1, letterSpacing: -0.5),
        ),
      );
}

double easeOut(double t) => 1 - math.pow(1 - t.clamp(0.0, 1.0), 3).toDouble();

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:loloscan/core/vision/document_detector.dart';
import 'package:loloscan/core/vision/enhancement.dart';
import 'package:loloscan/core/vision/geometry.dart';
import 'package:loloscan/core/vision/image_ops.dart';

/// Dark desk with a bright, slightly rotated sheet of paper and "text".
img.Image syntheticScan({int w = 640, int h = 480}) {
  final im = img.Image(width: w, height: h);
  img.fill(im, color: img.ColorRgb8(40, 38, 35));
  final quad = [const Pt(150, 70), const Pt(520, 100), const Pt(490, 420), const Pt(120, 390)];
  img.fillPolygon(im,
      vertices: quad.map((p) => img.Point(p.x, p.y)).toList(), color: img.ColorRgb8(235, 232, 225));
  for (var y = 140; y < 360; y += 24) {
    img.drawLine(im, x1: 190, y1: y, x2: 440, y2: y + 6, color: img.ColorRgb8(20, 20, 20), thickness: 3);
  }
  return im;
}

void main() {
  group('geometry', () {
    test('homography maps corners exactly', () {
      final src = [const Pt(0, 0), const Pt(100, 0), const Pt(100, 50), const Pt(0, 50)];
      final dst = [const Pt(10, 5), const Pt(90, 12), const Pt(95, 70), const Pt(3, 60)];
      final h = Homography.solve(src, dst);
      for (var i = 0; i < 4; i++) {
        final p = h.apply(src[i].x, src[i].y);
        expect(p.x, closeTo(dst[i].x, 1e-6));
        expect(p.y, closeTo(dst[i].y, 1e-6));
      }
    });

    test('fromUnordered orders corners clockwise from top-left', () {
      final q = Quad.fromUnordered([const Pt(1, 1), const Pt(0, 0), const Pt(0, 1), const Pt(1, 0)]);
      expect(q, const Quad(Pt(0, 0), Pt(1, 0), Pt(1, 1), Pt(0, 1)));
      expect(q.isConvex, isTrue);
      expect(q.area, closeTo(1, 1e-9));
    });

    test('recipe round-trips through JSON', () {
      const r = EditRecipe(
        crop: Quad(Pt(.1, .1), Pt(.9, .1), Pt(.9, .9), Pt(.1, .9)),
        quarterTurns: 1,
        filter: ScanFilter.magicColor,
        adjustments: Adjustments(brightness: .2, gamma: 1.3),
      );
      final back = EditRecipe.fromJson(r.toJson());
      expect(back.crop, r.crop);
      expect(back.filter, ScanFilter.magicColor);
      expect(back.adjustments.gamma, 1.3);
    });
  });

  group('detector', () {
    test('finds the paper corners on a synthetic scan', () {
      final im = syntheticScan();
      final luma = ImageOps.luma(im);
      final a = const DocumentDetector().analyzeLuma(luma, im.width, im.height);
      expect(a.quad, isNotNull);
      final q = a.quad!.scale(im.width.toDouble(), im.height.toDouble());
      const tol = 14.0;
      expect(q.tl.distanceTo(const Pt(150, 70)), lessThan(tol));
      expect(q.tr.distanceTo(const Pt(520, 100)), lessThan(tol));
      expect(q.br.distanceTo(const Pt(490, 420)), lessThan(tol));
      expect(q.bl.distanceTo(const Pt(120, 390)), lessThan(tol));
      expect(a.confidence, greaterThan(0.8));
    });

    test('declines a page that fills the frame instead of cropping it', () {
      // Bright paper over the whole frame with a thin dark rim: the quad would
      // sit on the frame edges, so the detector must not return a crop.
      const w = 400, h = 300;
      final luma = Uint8List(w * h)..fillRange(0, w * h, 230);
      for (var x = 0; x < w; x++) {
        luma[x] = 20;
        luma[(h - 1) * w + x] = 20;
      }
      final a = const DocumentDetector().analyzeLuma(luma, w, h);
      expect(a.quad, isNull);
      expect(a.coversFrame, isTrue);
    });

    test('coversFrame: full or edge-hugging quads, not a page inside the frame', () {
      expect(DocumentDetector.coversFrame(Quad.full), isTrue);
      expect(
          DocumentDetector.coversFrame(const Quad(Pt(0.005, 0.005), Pt(0.995, 0.01), Pt(0.99, 0.6), Pt(0.004, 0.62))),
          isTrue);
      expect(DocumentDetector.coversFrame(const Quad(Pt(0.1, 0.1), Pt(0.9, 0.1), Pt(0.9, 0.9), Pt(0.1, 0.9))), isFalse);
    });

    test('finds a small page now that the area floor is lower', () {
      const w = 400, h = 300;
      final luma = Uint8List(w * h)..fillRange(0, w * h, 40);
      // 90x70 page = 5.25% of the frame (below the old 12% floor).
      for (var y = 110; y < 180; y++) {
        for (var x = 150; x < 240; x++) {
          luma[y * w + x] = 235;
        }
      }
      final a = const DocumentDetector().analyzeLuma(luma, w, h);
      expect(a.quad, isNotNull);
    });

    test('dilation joins a page cut into strips by dark text lines', () {
      const w = 400, h = 300;
      final luma = Uint8List(w * h)..fillRange(0, w * h, 40);
      for (var y = 40; y < 260; y++) {
        for (var x = 80; x < 320; x++) {
          // Full-width 1px text lines every 6 rows split the paper.
          luma[y * w + x] = (y % 6 == 0) ? 60 : 235;
        }
      }
      final a = const DocumentDetector().analyzeLuma(luma, w, h, rowStride: w);
      expect(a.quad, isNotNull);
      final q = a.quad!;
      expect(q.tl.distanceTo(const Pt(0.2, 0.1333)), lessThan(0.03));
      expect(q.br.distanceTo(const Pt(0.8, 0.8667)), lessThan(0.03));
    });

    test('reports no document on an empty frame', () {
      final luma = Uint8List(320 * 240)..fillRange(0, 320 * 240, 30);
      final a = const DocumentDetector().analyzeLuma(luma, 320, 240);
      expect(a.quad, isNull);
      expect(a.isLowLight, isTrue);
    });

    test('blur lowers sharpness', () {
      final im = syntheticScan();
      final sharp = const DocumentDetector().analyzeLuma(ImageOps.luma(im), im.width, im.height).sharpness;
      final blurred = img.gaussianBlur(im, radius: 6);
      final soft =
          const DocumentDetector().analyzeLuma(ImageOps.luma(blurred), im.width, im.height).sharpness;
      expect(soft, lessThan(sharp));
    });

    test('stability tracker fires after steady frames', () {
      final t = StabilityTracker(requiredFrames: 3);
      const a = FrameAnalysis(quad: Quad.full, confidence: 1, sharpness: 500, meanLuma: 150);
      expect(t.push(a), 0);
      t.push(a);
      t.push(a);
      expect(t.push(a), 1);
    });
  });

  group('enhancement', () {
    test('perspective warp keeps physical proportions', () {
      final im = syntheticScan();
      const q = Quad(Pt(150, 70), Pt(520, 100), Pt(490, 420), Pt(120, 390));
      final out = ImageOps.warpPerspective(im, q);
      final (w, h) = q.naturalSize;
      expect(out.width, w.round());
      expect(out.height, h.round());
      // Centre of the warped page is paper or ink, never desk.
      final c = out.getPixel(out.width ~/ 2, 10);
      expect(c.r, greaterThan(150));
    });

    test('every filter renders without changing dimensions', () {
      final im = img.copyResize(syntheticScan(), width: 160);
      for (final f in ScanFilter.values) {
        final out = EnhancementEngine.applyFilter(im, f);
        expect((out.width, out.height), (im.width, im.height), reason: f.name);
      }
    });

    test('magic B&W produces only black and white', () {
      final im = img.copyResize(syntheticScan(), width: 200);
      final out = EnhancementEngine.applyFilter(im, ScanFilter.magicBlackWhite);
      final values = <num>{for (final p in out) p.r};
      expect(values.difference({0, 255}), isEmpty);
    });

    test('illumination normalisation flattens a shadow gradient', () {
      final im = img.Image(width: 200, height: 100);
      for (final p in im) {
        final v = 120 + (p.x / 200 * 120).round(); // left half in shadow
        p
          ..r = v
          ..g = v
          ..b = v;
      }
      final out = ImageOps.normalizeIllumination(im);
      final left = out.getPixel(10, 50).r, right = out.getPixel(190, 50).r;
      expect((left - right).abs(), lessThan(25));
      expect(math.min(left, right), greaterThan(200));
    });

    test('full render with crop and rotation in isolate entry point', () {
      final bytes = img.encodeJpg(syntheticScan());
      const recipe = EditRecipe(
        crop: Quad(Pt(150 / 640, 70 / 480), Pt(520 / 640, 100 / 480), Pt(490 / 640, 420 / 480), Pt(120 / 640, 390 / 480)),
        quarterTurns: 1,
        filter: ScanFilter.professionalDocument,
      );
      final out = img.decodeJpg(renderInIsolate(RenderRequest(Uint8List.fromList(bytes), recipe.toJson())))!;
      expect(out.height, greaterThan(out.width)); // rotated landscape crop
    });
  });
}

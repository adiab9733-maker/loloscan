import 'dart:math' as math;
import 'dart:typed_data';

import 'geometry.dart';

/// Result of analysing one preview frame.
class FrameAnalysis {
  const FrameAnalysis({
    required this.quad,
    required this.confidence,
    required this.sharpness,
    required this.meanLuma,
    this.coversFrame = false,
  });

  /// The page fills the frame or is clipped by it, so it must not be cropped.
  final bool coversFrame;

  /// Detected document corners in normalized (0..1) coordinates, or null.
  final Quad? quad;

  /// 0..1 — how sure the detector is that [quad] is a document.
  final double confidence;

  /// Variance of the Laplacian on the downscaled frame. Higher is sharper.
  final double sharpness;

  /// Mean luminance 0..255.
  final double meanLuma;

  bool get isBlurry => sharpness < QualityThresholds.minSharpness;
  bool get isLowLight => meanLuma < QualityThresholds.minLuma;
}

class QualityThresholds {
  static const double minSharpness = 60;
  static const double minLuma = 55;
  static const double minAreaRatio = 0.04;
}

/// Pure-Dart document boundary detector.
///
/// Works on a grayscale (luma) plane — exactly the Y plane that the camera
/// plugin delivers on Android (YUV420) — so it can run in a background isolate
/// on every few preview frames with no native dependency.
///
/// Pipeline: downscale -> box blur -> Otsu threshold -> largest bright
/// connected component (flood fill) -> extreme-point corner fit -> validate.
/// Paper is assumed to be brighter than its surroundings, which holds for the
/// vast majority of scans. An OpenCV contour backend (opencv_dart) can be
/// swapped in behind [DocumentDetector] for harder scenes; see docs/FEATURES.md.
class DocumentDetector {
  const DocumentDetector({this.workingSize = 256});

  /// Longest side of the internal working image.
  final int workingSize;

  FrameAnalysis analyzeLuma(Uint8List luma, int width, int height, {int rowStride = 0}) {
    final stride = rowStride == 0 ? width : rowStride;
    final scale = math.max(width, height) / workingSize;
    final w = math.max(8, (width / scale).floor());
    final h = math.max(8, (height / scale).floor());

    // Nearest-neighbour downscale (fast; blur afterwards hides aliasing).
    final small = Uint8List(w * h);
    var sum = 0;
    for (var y = 0; y < h; y++) {
      final sy = math.min(height - 1, (y * scale).floor());
      for (var x = 0; x < w; x++) {
        final sx = math.min(width - 1, (x * scale).floor());
        final v = luma[sy * stride + sx];
        small[y * w + x] = v;
        sum += v;
      }
    }
    final mean = sum / (w * h);
    final sharp = _laplacianVariance(small, w, h);
    final blurred = _boxBlur(small, w, h, 2);
    final t = _otsu(blurred);

    // Text is darker than paper and cuts the page into strips that the flood
    // fill cannot join; one dilation pass reconnects them. _dilate writes
    // 255/0, so the component search runs with a threshold of 0.
    final (component, area) = _largestComponent(_dilate(blurred, w, h, t), w, h, 0);
    if (component == null || area / (w * h) < QualityThresholds.minAreaRatio) {
      return FrameAnalysis(quad: null, confidence: 0, sharpness: sharp, meanLuma: mean);
    }

    final quad = _fitCorners(component, w, h);
    if (quad == null || !quad.isConvex) {
      return FrameAnalysis(quad: null, confidence: 0, sharpness: sharp, meanLuma: mean);
    }

    // A quad sitting on the frame edges, or filling the frame, means the page
    // is clipped or the background merged with the paper. Cropping it would
    // cut content or crop the wrong region, so report no document and let the
    // caller keep the full frame.
    if (coversFrame(quad)) {
      return FrameAnalysis(quad: null, confidence: 0, sharpness: sharp, meanLuma: mean, coversFrame: true);
    }

    // Confidence: how much of the quad the component fills (a rectangle-like
    // blob fills ~100%), and how large the quad is in frame.
    final quadAreaPx = quad.area * w * h;
    final fill = (area / quadAreaPx).clamp(0.0, 1.0);
    final size = (quad.area / 0.5).clamp(0.0, 1.0);
    final confidence = (0.75 * fill + 0.25 * size).clamp(0.0, 1.0);
    return FrameAnalysis(
      quad: confidence > 0.6 ? quad : null,
      confidence: confidence,
      sharpness: sharp,
      meanLuma: mean,
    );
  }

  /// 3x3 max filter over the bright mask: 255 where any neighbour is above
  /// [t]. Reconnects the paper across dark text lines before the flood fill.
  static Uint8List _dilate(Uint8List p, int w, int h, int t) {
    final out = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var bright = false;
        for (var dy = -1; dy <= 1 && !bright; dy++) {
          final yy = y + dy;
          if (yy < 0 || yy >= h) continue;
          for (var dx = -1; dx <= 1; dx++) {
            final xx = x + dx;
            if (xx < 0 || xx >= w) continue;
            if (p[yy * w + xx] > t) {
              bright = true;
              break;
            }
          }
        }
        if (bright) out[y * w + x] = 255;
      }
    }
    return out;
  }

  /// True when the quad fills the frame or three or more of its corners sit on
  /// the frame edge: the page is clipped, so a crop would cut content.
  static bool coversFrame(Quad q) {
    if (q.area > 0.95) return true;
    const tol = 0.015;
    var touching = 0;
    for (final p in q.points) {
      if (p.x <= tol || p.x >= 1 - tol || p.y <= tol || p.y >= 1 - tol) touching++;
    }
    return touching >= 3;
  }

  static double _laplacianVariance(Uint8List p, int w, int h) {
    var s = 0.0, s2 = 0.0;
    var n = 0;
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final i = y * w + x;
        final l = 4 * p[i] - p[i - 1] - p[i + 1] - p[i - w] - p[i + w];
        s += l;
        s2 += l * l;
        n++;
      }
    }
    if (n == 0) return 0;
    final m = s / n;
    return s2 / n - m * m;
  }

  static Uint8List _boxBlur(Uint8List src, int w, int h, int r) {
    final tmp = Uint8List(w * h);
    final out = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var acc = 0, cnt = 0;
        for (var k = -r; k <= r; k++) {
          final xx = x + k;
          if (xx < 0 || xx >= w) continue;
          acc += src[y * w + xx];
          cnt++;
        }
        tmp[y * w + x] = acc ~/ cnt;
      }
    }
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        var acc = 0, cnt = 0;
        for (var k = -r; k <= r; k++) {
          final yy = y + k;
          if (yy < 0 || yy >= h) continue;
          acc += tmp[yy * w + x];
          cnt++;
        }
        out[y * w + x] = acc ~/ cnt;
      }
    }
    return out;
  }

  static int _otsu(Uint8List p) {
    final hist = List<int>.filled(256, 0);
    for (final v in p) {
      hist[v]++;
    }
    final total = p.length;
    var sumAll = 0.0;
    for (var i = 0; i < 256; i++) {
      sumAll += i * hist[i];
    }
    var sumB = 0.0, wB = 0, best = 0.0, t = 127;
    for (var i = 0; i < 256; i++) {
      wB += hist[i];
      if (wB == 0) continue;
      final wF = total - wB;
      if (wF == 0) break;
      sumB += i * hist[i];
      final mB = sumB / wB;
      final mF = (sumAll - sumB) / wF;
      final between = wB * wF * (mB - mF) * (mB - mF);
      if (between > best) {
        best = between;
        t = i;
      }
    }
    return t;
  }

  /// Returns a mask (1 = in component) of the largest bright component.
  static (Uint8List?, int) _largestComponent(Uint8List p, int w, int h, int t) {
    final labels = Int32List(w * h);
    final stack = Int32List(w * h);
    var bestLabel = 0, bestArea = 0, next = 1;
    for (var i = 0; i < p.length; i++) {
      if (labels[i] != 0 || p[i] <= t) continue;
      var sp = 0, area = 0;
      stack[sp++] = i;
      labels[i] = next;
      while (sp > 0) {
        final c = stack[--sp];
        area++;
        final cx = c % w, cy = c ~/ w;
        void visit(int n) {
          if (labels[n] == 0 && p[n] > t) {
            labels[n] = next;
            stack[sp++] = n;
          }
        }

        if (cx > 0) visit(c - 1);
        if (cx < w - 1) visit(c + 1);
        if (cy > 0) visit(c - w);
        if (cy < h - 1) visit(c + w);
      }
      if (area > bestArea) {
        bestArea = area;
        bestLabel = next;
      }
      next++;
    }
    if (bestLabel == 0) return (null, 0);
    final mask = Uint8List(w * h);
    for (var i = 0; i < labels.length; i++) {
      if (labels[i] == bestLabel) mask[i] = 1;
    }
    return (mask, bestArea);
  }

  /// Extreme-point corner fit: TL minimises x+y, BR maximises it, TR maximises
  /// x-y, BL minimises it. Robust for rotations up to ~40 degrees.
  static Quad? _fitCorners(Uint8List mask, int w, int h) {
    var tl = const Pt(0, 0), tr = tl, br = tl, bl = tl;
    var minS = double.infinity, maxS = -double.infinity;
    var minD = double.infinity, maxD = -double.infinity;
    var any = false;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (mask[y * w + x] == 0) continue;
        any = true;
        final s = (x + y).toDouble(), d = (x - y).toDouble();
        if (s < minS) {
          minS = s;
          tl = Pt(x.toDouble(), y.toDouble());
        }
        if (s > maxS) {
          maxS = s;
          br = Pt(x + 1.0, y + 1.0);
        }
        if (d > maxD) {
          maxD = d;
          tr = Pt(x + 1.0, y.toDouble());
        }
        if (d < minD) {
          minD = d;
          bl = Pt(x.toDouble(), y + 1.0);
        }
      }
    }
    if (!any) return null;
    return Quad(tl, tr, br, bl).scale(1 / w, 1 / h);
  }
}

/// Decides when to auto-capture: the quad must stay put for [requiredFrames]
/// consecutive analyses, with acceptable sharpness and light.
class StabilityTracker {
  StabilityTracker({this.requiredFrames = 6, this.maxDelta = 0.02});

  final int requiredFrames;
  final double maxDelta;
  Quad? _last;
  int _stable = 0;

  /// 0..1 progress toward auto-capture; 1 means "capture now".
  double push(FrameAnalysis a) {
    final q = a.quad;
    if (q == null || a.isBlurry || a.isLowLight) {
      _last = q;
      _stable = 0;
      return 0;
    }
    if (_last != null && _last!.maxCornerDelta(q) <= maxDelta) {
      _stable++;
    } else {
      _stable = 0;
    }
    _last = q;
    return (_stable / requiredFrames).clamp(0.0, 1.0);
  }

  void reset() {
    _last = null;
    _stable = 0;
  }
}

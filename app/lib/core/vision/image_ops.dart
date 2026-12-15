import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'geometry.dart';

/// Low-level, allocation-conscious image operations used by the enhancement
/// engine. All functions are pure and safe to call from a background isolate.
abstract final class ImageOps {
  /// Warps the region inside [quadPx] (pixel coordinates in [src]) to a
  /// rectangle. Output size follows the document's physical proportions and
  /// is never downscaled unless [maxSide] is given explicitly.
  static img.Image warpPerspective(img.Image src, Quad quadPx, {int? maxSide}) {
    var (w, h) = quadPx.naturalSize;
    if (maxSide != null && math.max(w, h) > maxSide) {
      final s = maxSide / math.max(w, h);
      w *= s;
      h *= s;
    }
    final ow = math.max(1, w.round());
    final oh = math.max(1, h.round());
    final hm = Homography.solve(
      [Pt(0, 0), Pt(ow.toDouble(), 0), Pt(ow.toDouble(), oh.toDouble()), Pt(0, oh.toDouble())],
      quadPx.points,
    );
    final out = img.Image(width: ow, height: oh, numChannels: src.numChannels);
    final sw = src.width - 1, sh = src.height - 1;
    for (var y = 0; y < oh; y++) {
      for (var x = 0; x < ow; x++) {
        final p = hm.apply(x + 0.5, y + 0.5);
        final sx = (p.x - 0.5).clamp(0.0, sw.toDouble());
        final sy = (p.y - 0.5).clamp(0.0, sh.toDouble());
        final x0 = sx.floor(), y0 = sy.floor();
        final x1 = math.min(x0 + 1, sw), y1 = math.min(y0 + 1, sh);
        final fx = sx - x0, fy = sy - y0;
        final a = src.getPixel(x0, y0), b = src.getPixel(x1, y0);
        final c = src.getPixel(x0, y1), d = src.getPixel(x1, y1);
        num lerp(num pa, num pb, num pc, num pd) =>
            (pa * (1 - fx) + pb * fx) * (1 - fy) + (pc * (1 - fx) + pd * fx) * fy;
        out.setPixelRgb(
          x,
          y,
          lerp(a.r, b.r, c.r, d.r).round(),
          lerp(a.g, b.g, c.g, d.g).round(),
          lerp(a.b, b.b, c.b, d.b).round(),
        );
      }
    }
    return out;
  }

  /// Luma plane (BT.601) of an RGB image.
  static Uint8List luma(img.Image src) {
    final out = Uint8List(src.width * src.height);
    var i = 0;
    for (final p in src) {
      out[i++] = (0.299 * p.r + 0.587 * p.g + 0.114 * p.b).round().clamp(0, 255);
    }
    return out;
  }

  /// Estimates the paper/background illumination by blurring a downscaled
  /// copy with a large kernel, then upsampling. Text strokes vanish at this
  /// scale, leaving the lighting field (shadows, vignetting, colour cast).
  static img.Image backgroundField(img.Image src, {int workSide = 96}) {
    final s = workSide / math.max(src.width, src.height);
    final small = img.copyResize(
      src,
      width: math.max(4, (src.width * s).round()),
      height: math.max(4, (src.height * s).round()),
      interpolation: img.Interpolation.average,
    );
    // A max-filter first removes dark text so it does not darken the field.
    final dilated = _maxFilter(small, 2);
    final blurred = img.gaussianBlur(dilated, radius: 4);
    return img.copyResize(blurred,
        width: src.width, height: src.height, interpolation: img.Interpolation.linear);
  }

  static img.Image _maxFilter(img.Image src, int r) {
    final out = img.Image(width: src.width, height: src.height);
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        num mr = 0, mg = 0, mb = 0;
        for (var dy = -r; dy <= r; dy++) {
          final yy = (y + dy).clamp(0, src.height - 1);
          for (var dx = -r; dx <= r; dx++) {
            final p = src.getPixel((x + dx).clamp(0, src.width - 1), yy);
            if (p.r > mr) mr = p.r;
            if (p.g > mg) mg = p.g;
            if (p.b > mb) mb = p.b;
          }
        }
        out.setPixelRgb(x, y, mr, mg, mb);
      }
    }
    return out;
  }

  /// Divides each pixel by the background field: removes shadows, uneven
  /// lighting and colour casts while keeping ink colour. Result is in place.
  static img.Image normalizeIllumination(img.Image src, {double strength = 1}) {
    final bg = backgroundField(src);
    final out = src.clone();
    final it = bg.iterator;
    for (final p in out) {
      it.moveNext();
      final q = it.current;
      int ch(num v, num b) {
        final n = v * 255 / math.max(1, b);
        return (v + (n - v) * strength).round().clamp(0, 255);
      }

      p
        ..r = ch(p.r, q.r)
        ..g = ch(p.g, q.g)
        ..b = ch(p.b, q.b);
    }
    return out;
  }

  /// Per-channel percentile stretch (auto levels).
  static img.Image autoLevels(img.Image src, {double lowPct = 0.01, double highPct = 0.99}) {
    final hist = List.generate(3, (_) => List<int>.filled(256, 0));
    for (final p in src) {
      hist[0][p.r.toInt()]++;
      hist[1][p.g.toInt()]++;
      hist[2][p.b.toInt()]++;
    }
    final n = src.width * src.height;
    final lo = <int>[], hi = <int>[];
    for (final h in hist) {
      var acc = 0, l = 0, u = 255;
      for (var i = 0; i < 256; i++) {
        acc += h[i];
        if (acc >= n * lowPct) {
          l = i;
          break;
        }
      }
      acc = 0;
      for (var i = 255; i >= 0; i--) {
        acc += h[i];
        if (acc >= n * (1 - highPct)) {
          u = i;
          break;
        }
      }
      lo.add(l);
      hi.add(math.max(l + 1, u));
    }
    final out = src.clone();
    for (final p in out) {
      p
        ..r = ((p.r - lo[0]) * 255 / (hi[0] - lo[0])).round().clamp(0, 255)
        ..g = ((p.g - lo[1]) * 255 / (hi[1] - lo[1])).round().clamp(0, 255)
        ..b = ((p.b - lo[2]) * 255 / (hi[2] - lo[2])).round().clamp(0, 255);
    }
    return out;
  }

  /// Bradley-Roth adaptive threshold using an integral image. [t] is the
  /// percentage below the local mean that counts as ink.
  static img.Image adaptiveThreshold(img.Image src, {int? window, double t = 0.15}) {
    final w = src.width, h = src.height;
    final l = luma(src);
    final s = window ?? math.max(15, (math.max(w, h) / 16).round()) | 1;
    final integral = Uint32List((w + 1) * (h + 1));
    for (var y = 0; y < h; y++) {
      var row = 0;
      for (var x = 0; x < w; x++) {
        row += l[y * w + x];
        integral[(y + 1) * (w + 1) + x + 1] = integral[y * (w + 1) + x + 1] + row;
      }
    }
    final out = img.Image(width: w, height: h);
    final half = s ~/ 2;
    for (var y = 0; y < h; y++) {
      final y0 = math.max(0, y - half), y1 = math.min(h - 1, y + half);
      for (var x = 0; x < w; x++) {
        final x0 = math.max(0, x - half), x1 = math.min(w - 1, x + half);
        final count = (x1 - x0 + 1) * (y1 - y0 + 1);
        final sum = integral[(y1 + 1) * (w + 1) + x1 + 1] -
            integral[y0 * (w + 1) + x1 + 1] -
            integral[(y1 + 1) * (w + 1) + x0] +
            integral[y0 * (w + 1) + x0];
        final v = l[y * w + x] * count <= sum * (1 - t) ? 0 : 255;
        out.setPixelRgb(x, y, v, v, v);
      }
    }
    return out;
  }

  /// Brightness/contrast/saturation/exposure/gamma in one pass.
  /// brightness, contrast, saturation in -1..1; exposure in stops; gamma > 0.
  static img.Image adjust(
    img.Image src, {
    double brightness = 0,
    double contrast = 0,
    double saturation = 0,
    double exposure = 0,
    double gamma = 1,
  }) {
    if (brightness == 0 && contrast == 0 && saturation == 0 && exposure == 0 && gamma == 1) {
      return src;
    }
    final lut = Uint8List(256);
    final expMul = math.pow(2, exposure);
    final cf = (1 + contrast) / (1 - math.min(contrast, 0.99));
    for (var i = 0; i < 256; i++) {
      var v = i / 255.0;
      v = v * expMul;
      v = (v - 0.5) * cf + 0.5 + brightness * 0.5;
      v = math.pow(v.clamp(0.0, 1.0), 1 / gamma).toDouble();
      lut[i] = (v * 255).round().clamp(0, 255);
    }
    final out = src.clone();
    final sat = 1 + saturation;
    for (final p in out) {
      var r = lut[p.r.toInt()].toDouble();
      var g = lut[p.g.toInt()].toDouble();
      var b = lut[p.b.toInt()].toDouble();
      if (saturation != 0) {
        final y = 0.299 * r + 0.587 * g + 0.114 * b;
        r = y + (r - y) * sat;
        g = y + (g - y) * sat;
        b = y + (b - y) * sat;
      }
      p
        ..r = r.round().clamp(0, 255)
        ..g = g.round().clamp(0, 255)
        ..b = b.round().clamp(0, 255);
    }
    return out;
  }

  /// Unsharp mask for crisper text.
  static img.Image sharpen(img.Image src, {double amount = 0.8, int radius = 1}) {
    final blur = img.gaussianBlur(src, radius: radius);
    final out = src.clone();
    final it = blur.iterator;
    for (final p in out) {
      it.moveNext();
      final q = it.current;
      p
        ..r = (p.r + (p.r - q.r) * amount).round().clamp(0, 255)
        ..g = (p.g + (p.g - q.g) * amount).round().clamp(0, 255)
        ..b = (p.b + (p.b - q.b) * amount).round().clamp(0, 255);
    }
    return out;
  }

  /// Pushes near-white pixels to pure white (cleans paper texture / grain).
  static img.Image whitenBackground(img.Image src, {int threshold = 215}) {
    final out = src.clone();
    for (final p in out) {
      final y = 0.299 * p.r + 0.587 * p.g + 0.114 * p.b;
      if (y >= threshold) {
        p
          ..r = 255
          ..g = 255
          ..b = 255;
      }
    }
    return out;
  }

  static img.Image rotate(img.Image src, int quarterTurns) {
    final q = quarterTurns % 4;
    return q == 0 ? src : img.copyRotate(src, angle: q * 90);
  }
}

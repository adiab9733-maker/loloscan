import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'geometry.dart';
import 'image_ops.dart';

/// Built-in scan filters. Names are stable keys stored in the database.
enum ScanFilter {
  original,
  autoEnhance,
  magicColor,
  magicBlackWhite,
  grayscale,
  highContrast,
  bright,
  soft,
  clearText,
  professionalDocument,
  receipt,
  whiteboard,
  photo,
  night,
}

/// Manual adjustments layered on top of a filter.
class Adjustments {
  const Adjustments({
    this.brightness = 0,
    this.contrast = 0,
    this.saturation = 0,
    this.exposure = 0,
    this.gamma = 1,
  });

  final double brightness;
  final double contrast;
  final double saturation;
  final double exposure;
  final double gamma;

  bool get isIdentity =>
      brightness == 0 && contrast == 0 && saturation == 0 && exposure == 0 && gamma == 1;

  Adjustments copyWith({
    double? brightness,
    double? contrast,
    double? saturation,
    double? exposure,
    double? gamma,
  }) =>
      Adjustments(
        brightness: brightness ?? this.brightness,
        contrast: contrast ?? this.contrast,
        saturation: saturation ?? this.saturation,
        exposure: exposure ?? this.exposure,
        gamma: gamma ?? this.gamma,
      );

  Map<String, double> toJson() => {
        'brightness': brightness,
        'contrast': contrast,
        'saturation': saturation,
        'exposure': exposure,
        'gamma': gamma,
      };

  factory Adjustments.fromJson(Map<String, dynamic> j) => Adjustments(
        brightness: (j['brightness'] as num?)?.toDouble() ?? 0,
        contrast: (j['contrast'] as num?)?.toDouble() ?? 0,
        saturation: (j['saturation'] as num?)?.toDouble() ?? 0,
        exposure: (j['exposure'] as num?)?.toDouble() ?? 0,
        gamma: (j['gamma'] as num?)?.toDouble() ?? 1,
      );
}

/// Non-destructive edit recipe for one page. The original capture is never
/// modified; the rendered page is always `render(original, recipe)`.
class EditRecipe {
  const EditRecipe({
    this.crop = Quad.full,
    this.quarterTurns = 0,
    this.filter = ScanFilter.autoEnhance,
    this.adjustments = const Adjustments(),
  });

  /// Crop corners in normalized coordinates of the (unrotated) original.
  final Quad crop;
  final int quarterTurns;
  final ScanFilter filter;
  final Adjustments adjustments;

  EditRecipe copyWith({Quad? crop, int? quarterTurns, ScanFilter? filter, Adjustments? adjustments}) =>
      EditRecipe(
        crop: crop ?? this.crop,
        quarterTurns: quarterTurns ?? this.quarterTurns,
        filter: filter ?? this.filter,
        adjustments: adjustments ?? this.adjustments,
      );

  Map<String, dynamic> toJson() => {
        'crop': crop.toJson(),
        'quarterTurns': quarterTurns,
        'filter': filter.name,
        'adjustments': adjustments.toJson(),
      };

  factory EditRecipe.fromJson(Map<String, dynamic> j) => EditRecipe(
        crop: Quad.fromJson(j['crop'] as List<dynamic>),
        quarterTurns: j['quarterTurns'] as int? ?? 0,
        filter: ScanFilter.values.asNameMap()[j['filter']] ?? ScanFilter.autoEnhance,
        adjustments: Adjustments.fromJson((j['adjustments'] as Map?)?.cast<String, dynamic>() ?? {}),
      );
}

/// Applies scan filters. Every filter only redistributes tone and colour of
/// pixels that exist; nothing synthesises content, so text is never invented.
abstract final class EnhancementEngine {
  static img.Image applyFilter(img.Image src, ScanFilter f) {
    switch (f) {
      case ScanFilter.original:
        return src;
      case ScanFilter.autoEnhance:
        return ImageOps.autoLevels(ImageOps.normalizeIllumination(src, strength: 0.6));
      case ScanFilter.magicColor:
        final n = ImageOps.normalizeIllumination(src);
        return ImageOps.sharpen(
          ImageOps.adjust(ImageOps.whitenBackground(ImageOps.autoLevels(n), threshold: 225),
              contrast: 0.15, saturation: 0.35),
          amount: 0.5,
        );
      case ScanFilter.magicBlackWhite:
        return ImageOps.adaptiveThreshold(ImageOps.normalizeIllumination(src), t: 0.12);
      case ScanFilter.grayscale:
        return img.grayscale(src.clone());
      case ScanFilter.highContrast:
        return ImageOps.adjust(img.grayscale(ImageOps.autoLevels(src)), contrast: 0.45);
      case ScanFilter.bright:
        return ImageOps.adjust(src, brightness: 0.18, gamma: 1.15);
      case ScanFilter.soft:
        return ImageOps.adjust(img.gaussianBlur(src, radius: 1), contrast: -0.12, brightness: 0.05);
      case ScanFilter.clearText:
        return ImageOps.sharpen(
            ImageOps.whitenBackground(img.grayscale(ImageOps.normalizeIllumination(src))),
            amount: 1.1);
      case ScanFilter.professionalDocument:
        return ImageOps.sharpen(
            ImageOps.whitenBackground(ImageOps.autoLevels(ImageOps.normalizeIllumination(src)),
                threshold: 230),
            amount: 0.6);
      case ScanFilter.receipt:
        // Thermal paper: low contrast, grey ink. Stronger local threshold.
        return ImageOps.adaptiveThreshold(
            ImageOps.adjust(ImageOps.normalizeIllumination(src), contrast: 0.3), t: 0.08);
      case ScanFilter.whiteboard:
        return ImageOps.adjust(
            ImageOps.whitenBackground(ImageOps.normalizeIllumination(src), threshold: 200),
            saturation: 0.6, contrast: 0.2);
      case ScanFilter.photo:
        return ImageOps.adjust(ImageOps.autoLevels(src, lowPct: 0.005, highPct: 0.995),
            saturation: 0.15);
      case ScanFilter.night:
        final denoised = img.gaussianBlur(src, radius: 1);
        return ImageOps.autoLevels(ImageOps.adjust(denoised, exposure: 0.8, gamma: 1.4));
    }
  }

  /// Full render: rotate, crop/dewarp, filter, adjust.
  ///
  /// With [maxSide] the page is produced at most that large: the dewarp
  /// samples the original directly into the capped size, so no full-size
  /// intermediate copy is made.
  static img.Image render(img.Image original, EditRecipe r, {int? maxSide}) {
    var work = original;
    if (r.crop != Quad.full) {
      final q = r.crop.scale(original.width.toDouble(), original.height.toDouble());
      work = ImageOps.warpPerspective(original, q, maxSide: maxSide);
    } else if (maxSide != null && (original.width > maxSide || original.height > maxSide)) {
      work = fitWithin(original, maxSide);
    }
    work = ImageOps.rotate(work, r.quarterTurns);
    work = applyFilter(work, r.filter);
    final a = r.adjustments;
    if (!a.isIdentity) {
      work = ImageOps.adjust(work,
          brightness: a.brightness,
          contrast: a.contrast,
          saturation: a.saturation,
          exposure: a.exposure,
          gamma: a.gamma);
    }
    return work;
  }
}

/// Isolate-friendly entry point: bytes in, JPEG bytes out.
class RenderRequest {
  const RenderRequest(this.originalBytes, this.recipeJson, {this.jpegQuality = 92, this.maxSide});
  final Uint8List originalBytes;
  final Map<String, dynamic> recipeJson;
  final int jpegQuality;

  /// Longest side of the output. Previews pass a small value; page saves
  /// default to [kPageMaxSide].
  final int? maxSide;
}

/// Longest side of a saved page render, in pixels. The untouched original is
/// always kept, so a later re-render can still use the full capture.
const kPageMaxSide = 3000;

/// Longest side of a library thumbnail, in pixels.
const kThumbMaxSide = 360;

/// Scales [im] down so its longest side is [maxSide] (bakes EXIF orientation).
img.Image fitWithin(img.Image im, int maxSide) => im.width >= im.height
    ? img.copyResize(im, width: maxSide, interpolation: img.Interpolation.average)
    : img.copyResize(im, height: maxSide, interpolation: img.Interpolation.average);

/// Decodes and applies EXIF orientation, copying pixels only when the image
/// is actually rotated.
img.Image decodeOriented(Uint8List bytes) {
  final im = img.decodeImage(bytes);
  if (im == null) throw const FormatException('Unsupported image');
  final ifd = im.exif.imageIfd;
  return ifd.hasOrientation && ifd.orientation != 1 ? img.bakeOrientation(im) : im;
}

/// A page render and its thumbnail, made from one decode of the original.
class PageRender {
  const PageRender(this.full, this.thumb, this.width, this.height);
  final Uint8List full;
  final Uint8List thumb;
  final int width;
  final int height;
}

/// Isolate entry point for saving a page: one decode, one capped render, and
/// the thumbnail is scaled from that render instead of rendering again.
PageRender renderPageInIsolate(RenderRequest req) {
  final out = EnhancementEngine.render(
      decodeOriented(req.originalBytes), EditRecipe.fromJson(req.recipeJson),
      maxSide: req.maxSide ?? kPageMaxSide);
  final full = img.encodeJpg(out, quality: req.jpegQuality);
  final thumb = img.encodeJpg(fitWithin(out, kThumbMaxSide), quality: 75);
  return PageRender(full, thumb, out.width, out.height);
}

Uint8List renderInIsolate(RenderRequest req) {
  var original = decodeOriented(req.originalBytes);
  if (req.maxSide != null && (original.width > req.maxSide! || original.height > req.maxSide!)) {
    original = original.width >= original.height
        ? img.copyResize(original, width: req.maxSide)
        : img.copyResize(original, height: req.maxSide);
  }
  final out = EnhancementEngine.render(original, EditRecipe.fromJson(req.recipeJson));
  return img.encodeJpg(out, quality: req.jpegQuality);
}

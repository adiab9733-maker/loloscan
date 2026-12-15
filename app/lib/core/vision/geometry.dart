import 'dart:math' as math;

/// A point in normalized image space (0..1 on both axes) or pixel space,
/// depending on context. Immutable value type.
class Pt {
  const Pt(this.x, this.y);
  final double x;
  final double y;

  Pt operator +(Pt o) => Pt(x + o.x, y + o.y);
  Pt operator -(Pt o) => Pt(x - o.x, y - o.y);
  Pt scale(double sx, [double? sy]) => Pt(x * sx, y * (sy ?? sx));
  double distanceTo(Pt o) => math.sqrt(math.pow(x - o.x, 2) + math.pow(y - o.y, 2));

  Map<String, double> toJson() => {'x': x, 'y': y};
  factory Pt.fromJson(Map<String, dynamic> j) =>
      Pt((j['x'] as num).toDouble(), (j['y'] as num).toDouble());

  @override
  bool operator ==(Object other) => other is Pt && other.x == x && other.y == y;
  @override
  int get hashCode => Object.hash(x, y);
  @override
  String toString() => 'Pt(${x.toStringAsFixed(3)}, ${y.toStringAsFixed(3)})';
}

/// Four document corners in clockwise order starting at top-left.
class Quad {
  const Quad(this.tl, this.tr, this.br, this.bl);

  /// The whole frame, in normalized coordinates.
  static const full = Quad(Pt(0, 0), Pt(1, 0), Pt(1, 1), Pt(0, 1));

  final Pt tl;
  final Pt tr;
  final Pt br;
  final Pt bl;

  List<Pt> get points => [tl, tr, br, bl];

  Quad scale(double sx, [double? sy]) =>
      Quad(tl.scale(sx, sy), tr.scale(sx, sy), br.scale(sx, sy), bl.scale(sx, sy));

  Quad copyWithIndex(int i, Pt p) {
    final ps = points..[i] = p;
    return Quad(ps[0], ps[1], ps[2], ps[3]);
  }

  /// Shoelace area. Positive for clockwise order in screen coordinates.
  double get area {
    final ps = points;
    var s = 0.0;
    for (var i = 0; i < 4; i++) {
      final a = ps[i];
      final b = ps[(i + 1) % 4];
      s += a.x * b.y - b.x * a.y;
    }
    return s.abs() / 2;
  }

  /// True when every interior turn has the same sign (no self-intersection).
  bool get isConvex {
    final ps = points;
    int? sign;
    for (var i = 0; i < 4; i++) {
      final a = ps[i];
      final b = ps[(i + 1) % 4];
      final c = ps[(i + 2) % 4];
      final cross = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
      if (cross.abs() < 1e-12) continue;
      final s = cross > 0 ? 1 : -1;
      sign ??= s;
      if (s != sign) return false;
    }
    return true;
  }

  /// Output size (width, height) that preserves the physical aspect of the
  /// quad: uses the longer of each pair of opposite edges.
  (double, double) get naturalSize {
    final w = math.max(tl.distanceTo(tr), bl.distanceTo(br));
    final h = math.max(tl.distanceTo(bl), tr.distanceTo(br));
    return (w, h);
  }

  /// Largest corner displacement between two quads; used for stability.
  double maxCornerDelta(Quad o) {
    var m = 0.0;
    for (var i = 0; i < 4; i++) {
      m = math.max(m, points[i].distanceTo(o.points[i]));
    }
    return m;
  }

  /// Orders four arbitrary points into TL, TR, BR, BL.
  static Quad fromUnordered(List<Pt> ps) {
    assert(ps.length == 4);
    Pt pick(double Function(Pt) key, {required bool max}) {
      var best = ps.first;
      for (final p in ps) {
        if (max ? key(p) > key(best) : key(p) < key(best)) best = p;
      }
      return best;
    }

    return Quad(
      pick((p) => p.x + p.y, max: false),
      pick((p) => p.x - p.y, max: true),
      pick((p) => p.x + p.y, max: true),
      pick((p) => p.x - p.y, max: false),
    );
  }

  List<Map<String, double>> toJson() => points.map((p) => p.toJson()).toList();
  factory Quad.fromJson(List<dynamic> j) {
    final ps = j.map((e) => Pt.fromJson(e as Map<String, dynamic>)).toList();
    return Quad(ps[0], ps[1], ps[2], ps[3]);
  }

  @override
  bool operator ==(Object other) =>
      other is Quad && other.tl == tl && other.tr == tr && other.br == br && other.bl == bl;
  @override
  int get hashCode => Object.hash(tl, tr, br, bl);
  @override
  String toString() => 'Quad($tl, $tr, $br, $bl)';
}

/// 3x3 projective transform, row-major.
class Homography {
  Homography(this.m) : assert(m.length == 9);
  final List<double> m;

  Pt apply(double x, double y) {
    final w = m[6] * x + m[7] * y + m[8];
    return Pt((m[0] * x + m[1] * y + m[2]) / w, (m[3] * x + m[4] * y + m[5]) / w);
  }

  /// Solves the homography mapping [src] points onto [dst] points
  /// (4 correspondences) with Gaussian elimination.
  static Homography solve(List<Pt> src, List<Pt> dst) {
    final a = List.generate(8, (_) => List<double>.filled(9, 0));
    for (var i = 0; i < 4; i++) {
      final s = src[i];
      final d = dst[i];
      a[2 * i] = [s.x, s.y, 1, 0, 0, 0, -d.x * s.x, -d.x * s.y, d.x];
      a[2 * i + 1] = [0, 0, 0, s.x, s.y, 1, -d.y * s.x, -d.y * s.y, d.y];
    }
    for (var col = 0; col < 8; col++) {
      var pivot = col;
      for (var r = col + 1; r < 8; r++) {
        if (a[r][col].abs() > a[pivot][col].abs()) pivot = r;
      }
      final tmp = a[col];
      a[col] = a[pivot];
      a[pivot] = tmp;
      final pv = a[col][col];
      if (pv.abs() < 1e-12) {
        throw StateError('Degenerate quadrilateral; cannot solve homography');
      }
      for (var c = col; c < 9; c++) {
        a[col][c] /= pv;
      }
      for (var r = 0; r < 8; r++) {
        if (r == col) continue;
        final f = a[r][col];
        if (f == 0) continue;
        for (var c = col; c < 9; c++) {
          a[r][c] -= f * a[col][c];
        }
      }
    }
    return Homography([for (var r = 0; r < 8; r++) a[r][8], 1]);
  }
}

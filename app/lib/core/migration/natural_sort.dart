/// Compares strings the way people number pages: "page 2" < "page 10".
int naturalCompare(String a, String b) {
  final ra = RegExp(r'(\d+)|(\D+)');
  final ta = ra.allMatches(a.toLowerCase()).map((m) => m[0]!).toList();
  final tb = ra.allMatches(b.toLowerCase()).map((m) => m[0]!).toList();
  for (var i = 0; i < ta.length && i < tb.length; i++) {
    final x = ta[i], y = tb[i];
    final nx = int.tryParse(x), ny = int.tryParse(y);
    final c = (nx != null && ny != null) ? (nx != ny ? nx.compareTo(ny) : x.length.compareTo(y.length)) : x.compareTo(y);
    if (c != 0) return c;
  }
  return ta.length.compareTo(tb.length);
}

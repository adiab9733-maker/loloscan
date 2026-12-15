/// Normalises Arabic text for search so that users find words regardless of
/// diacritics (tashkeel), tatweel and common letter variants. Applied to both
/// the indexed text and the query. SQLite's `remove_diacritics` only covers
/// Latin scripts, so this is required for Arabic.
abstract final class ArabicNormalizer {
  static final _harakat = RegExp('[ؐ-ًؚ-ٰٟۖ-ۭـ]');

  static String normalize(String s) => s
      .replaceAll(_harakat, '')
      .replaceAll(RegExp('[آأإٱ]'), 'ا') // آ أ إ ٱ -> ا
      .replaceAll('ى', 'ي') // ى -> ي
      .replaceAll('ة', 'ه') // ة -> ه
      .replaceAll('ؤ', 'و') // ؤ -> و
      .replaceAll('ئ', 'ي') // ئ -> ي
      .replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x0660}') // ٠-٩
      .replaceAllMapped(RegExp('[۰-۹]'), (m) => '${m[0]!.codeUnitAt(0) - 0x06F0}');
}

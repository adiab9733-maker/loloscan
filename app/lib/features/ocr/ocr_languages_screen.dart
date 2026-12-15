import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/app_localizations.dart';
import '../migration/presentation/migration_wizard_screen.dart' show formatBytes;
import 'ocr_model_manager.dart';

/// OCR languages: choose which languages are recognised, download extra
/// language models on demand (verified by SHA-256), and remove them again.
class OcrLanguagesScreen extends ConsumerStatefulWidget {
  const OcrLanguagesScreen({super.key});
  @override
  ConsumerState<OcrLanguagesScreen> createState() => _OcrLanguagesScreenState();
}

class _OcrLanguagesScreenState extends ConsumerState<OcrLanguagesScreen> {
  Set<String> _installed = {};
  int _downloaded = 0;
  final _progress = <String, double>{};
  final _cancel = <String>{};

  OcrModelManager get _mgr => ref.read(ocrModelManagerProvider);

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final i = await _mgr.installedLanguages();
    final b = await _mgr.downloadedBytes();
    if (mounted) setState(() => (_installed = i, _downloaded = b));
  }

  String _name(AppLocalizations t, String lang) =>
      LocaleNames.of(t.localeName, lang) ?? lang.toUpperCase();

  Future<void> _download(OcrModel m) async {
    final t = AppLocalizations.of(context);
    setState(() => _progress[m.lang] = 0);
    try {
      await _mgr.download(
        m,
        onProgress: (v) => mounted ? setState(() => _progress[m.lang] = v) : null,
        cancelled: () => _cancel.contains(m.lang),
      );
    } on OcrModelIntegrityError {
      if (mounted) _snack(t.modelIntegrityFailed);
    } catch (e) {
      if (mounted) _snack(t.downloadFailed('$e'));
    } finally {
      _cancel.remove(m.lang);
      _progress.remove(m.lang);
      await _reload();
    }
  }

  Future<void> _remove(OcrModel m) async {
    await _mgr.remove(m);
    final langs = ref.read(ocrLanguagesProvider).where((l) => l != m.lang).toList();
    await ref.read(ocrLanguagesProvider.notifier).set(langs);
    await _reload();
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final selected = ref.watch(ocrLanguagesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(t.ocrLanguages)),
      body: ListView(children: [
        Padding(padding: const EdgeInsets.all(16), child: Text(t.ocrLanguagesBody)),
        ListTile(
          leading: const Icon(Icons.sd_storage_outlined),
          title: Text(t.downloadedModels),
          trailing: Text(formatBytes(_downloaded)),
        ),
        const Divider(),
        for (final m in ocrModelCatalog)
          Builder(builder: (context) {
            final installed = _installed.contains(m.lang);
            final prog = _progress[m.lang];
            return Column(children: [
              CheckboxListTile(
                value: selected.contains(m.lang),
                onChanged: !installed
                    ? null
                    : (v) => ref
                        .read(ocrLanguagesProvider.notifier)
                        .set(v == true ? [...selected, m.lang] : selected.where((l) => l != m.lang).toList()),
                title: Text(_name(t, m.lang)),
                subtitle: Text(m.bundled
                    ? t.modelBundled
                    : installed
                        ? t.modelInstalled(formatBytes(m.bytes))
                        : t.modelAvailable(formatBytes(m.bytes))),
                secondary: m.bundled
                    ? const Icon(Icons.offline_pin_outlined)
                    : prog != null
                        ? IconButton(
                            tooltip: t.cancel,
                            icon: const Icon(Icons.close),
                            onPressed: () => _cancel.add(m.lang),
                          )
                        : installed
                            ? IconButton(tooltip: t.delete, icon: const Icon(Icons.delete_outline), onPressed: () => _remove(m))
                            : IconButton(tooltip: t.download, icon: const Icon(Icons.download_outlined), onPressed: () => _download(m)),
              ),
              if (prog != null) LinearProgressIndicator(value: prog == 0 ? null : prog),
            ]);
          }),
        const SizedBox(height: 24),
      ]),
    );
  }
}

/// Language names in Arabic and English for the OCR catalogue.
abstract final class LocaleNames {
  static const _en = {
    'ar': 'Arabic', 'en': 'English', 'fr': 'French', 'de': 'German', 'es': 'Spanish', 'it': 'Italian',
    'pt': 'Portuguese', 'tr': 'Turkish', 'fa': 'Persian', 'ur': 'Urdu', 'ru': 'Russian', 'hi': 'Hindi',
  };
  static const _ar = {
    'ar': 'العربية', 'en': 'الإنجليزية', 'fr': 'الفرنسية', 'de': 'الألمانية', 'es': 'الإسبانية', 'it': 'الإيطالية',
    'pt': 'البرتغالية', 'tr': 'التركية', 'fa': 'الفارسية', 'ur': 'الأردية', 'ru': 'الروسية', 'hi': 'الهندية',
  };
  static String? of(String locale, String lang) => (locale.startsWith('ar') ? _ar : _en)[lang];
}

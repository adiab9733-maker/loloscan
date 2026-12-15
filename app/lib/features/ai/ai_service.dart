import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/config/app_config.dart';
import '../../core/providers.dart';
import '../../l10n/app_localizations.dart';
import '../../shared/widgets/common.dart';
import '../documents/domain/models.dart';
import '../settings/settings_controller.dart';
import '../tools/tools_screen.dart';

class AiAnswer {
  const AiAnswer(this.text, this.citedPages);
  final String text;

  /// 1-based page numbers the answer relies on.
  final List<int> citedPages;
}

class CloudUnavailable implements Exception {
  const CloudUnavailable(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Client for the LoloScan processing API. Never holds provider API keys: the
/// app authenticates with the user's Supabase session and the server calls
/// the model. Only OCR text is sent, never images, and only after consent.
class CloudApi {
  CloudApi(this._ref);
  final Ref _ref;

  Future<Map<String, String>> _headers() async {
    if (!AppConfig.apiConfigured) throw const CloudUnavailable('Processing API is not configured (LOLOSCAN_API_URL).');
    final session = AppConfig.cloudConfigured ? Supabase.instance.client.auth.currentSession : null;
    if (session == null) throw const CloudUnavailable('Sign in to use online features.');
    return {'Authorization': 'Bearer ${session.accessToken}'};
  }

  Future<AiAnswer> askDocument(String documentId, String question) async {
    final repo = _ref.read(documentRepositoryProvider);
    final pages = repo.pages(documentId);
    final res = await http.post(
      Uri.parse('${AppConfig.apiBaseUrl}/v1/ai/ask'),
      headers: {...await _headers(), 'Content-Type': 'application/json'},
      body: jsonEncode({
        'question': question,
        'pages': [for (final pg in pages) pg.ocr?.text ?? ''],
        'language': _ref.read(settingsProvider).locale?.languageCode,
      }),
    );
    if (res.statusCode != 200) throw CloudUnavailable('AI request failed (${res.statusCode})');
    final j = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    return AiAnswer(j['answer'] as String, (j['cited_pages'] as List).cast<int>());
  }

  /// Office conversion through LibreOffice on the server.
  Future<List<int>> convert(String filePath, String target) async {
    final req = http.MultipartRequest('POST', Uri.parse('${AppConfig.apiBaseUrl}/v1/convert?target=$target'))
      ..headers.addAll(await _headers())
      ..files.add(await http.MultipartFile.fromPath('file', filePath));
    final res = await http.Response.fromStream(await req.send());
    if (res.statusCode != 200) throw CloudUnavailable('Conversion failed (${res.statusCode})');
    return res.bodyBytes;
  }
}

final cloudApiProvider = Provider<CloudApi>(CloudApi.new);

/// Two-step consent: the global switch in Settings, then a per-use dialog.
Future<bool> confirmCloudUse(BuildContext context, WidgetRef ref, {required bool ai}) async {
  final t = AppLocalizations.of(context);
  if (ai && !ref.read(settingsProvider).aiConsent) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.aiConsentBody)));
    return false;
  }
  return await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          icon: const Icon(Icons.cloud_upload_outlined),
          title: Text(t.needsCloud),
          content: Text(t.featureNeedsCloud),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(t.cancel)),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(t.ok)),
          ],
        ),
      ) ??
      false;
}

Future<void> openCloudTool(BuildContext context, WidgetRef ref, ToolId id) async {
  final t = AppLocalizations.of(context);
  final api = ref.read(cloudApiProvider);
  switch (id) {
    case ToolId.pdfToWord || ToolId.wordToPdf:
      final toWord = id == ToolId.pdfToWord;
      final picked = await FilePicker.pickFile(
          type: FileType.custom, allowedExtensions: toWord ? ['pdf'] : ['doc', 'docx', 'odt', 'rtf']);
      final path = picked?.path;
      if (path == null || !context.mounted || !await confirmCloudUse(context, ref, ai: false) || !context.mounted) return;
      await runWithProgress(context, t.processing, () async {
        final bytes = await api.convert(path, toWord ? 'docx' : 'pdf');
        final out = p.join(ref.read(appStorageProvider).exports.path, '${p.basenameWithoutExtension(path)}.${toWord ? 'docx' : 'pdf'}');
        await File(out).writeAsBytes(bytes);
        await SharePlus.instance.share(ShareParams(files: [XFile(out)]));
      });
    case ToolId.aiChat:
      final docs = ref.read(documentRepositoryProvider).recent(limit: 30);
      final doc = await showModalBottomSheet<Document>(
        context: context,
        builder: (ctx) => ListView(shrinkWrap: true, children: [
          for (final d in docs) ListTile(title: Text(d.title), onTap: () => Navigator.pop(ctx, d)),
        ]),
      );
      if (doc == null || !context.mounted) return;
      if (!await confirmCloudUse(context, ref, ai: true) || !context.mounted) return;
      final q = await promptText(context, title: t.toolAiChat);
      if (q == null || q.trim().isEmpty || !context.mounted) return;
      final answer = await runWithProgress(context, t.processing, () => api.askDocument(doc.id, q));
      if (answer == null || !context.mounted) return;
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (_) => Padding(
          padding: const EdgeInsets.all(20),
          child: SingleChildScrollView(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SelectableText(answer.text),
              if (answer.citedPages.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(spacing: 6, children: [for (final p in answer.citedPages) Chip(label: Text('p. $p'))]),
              ],
            ]),
          ),
        ),
      );
    default:
      break;
  }
}

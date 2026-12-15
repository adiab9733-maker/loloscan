import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/providers.dart';
import '../../l10n/app_localizations.dart';

/// QR/barcode scanning with history, and QR generation (text, URL, Wi-Fi,
/// e-mail, contact). Decoded links are never opened automatically.
class QrScreen extends ConsumerStatefulWidget {
  const QrScreen({super.key});
  @override
  ConsumerState<QrScreen> createState() => _QrScreenState();
}

class _QrScreenState extends ConsumerState<QrScreen> {
  final _controller = MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  String? _last;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture c) {
    final b = c.barcodes.firstOrNull;
    final v = b?.rawValue;
    if (v == null || v == _last) return;
    HapticFeedback.mediumImpact();
    _last = v;
    ref.read(documentRepositoryProvider).logQr(b!.format.name, v);
    _showResult(v);
  }

  void _showResult(String v) {
    final t = AppLocalizations.of(context);
    final isUrl = Uri.tryParse(v)?.hasScheme == true && v.startsWith(RegExp('https?://'));
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SelectableText(v, style: Theme.of(ctx).textTheme.titleMedium),
          if (isUrl) ...[
            const SizedBox(height: 8),
            Text(t.openLinkBody, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
          ],
          const SizedBox(height: 16),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                icon: const Icon(Icons.copy),
                label: Text(t.copy),
                onPressed: () {
                  Clipboard.setData(ClipboardData(text: v));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(t.copied)));
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.share),
                label: Text(t.share),
                onPressed: () => SharePlus.instance.share(ShareParams(text: v)),
              ),
            ),
          ]),
        ]),
      ),
    ).whenComplete(() => _last = null);
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text(t.toolQr),
          bottom: const TabBar(tabs: [
            Tab(icon: Icon(Icons.qr_code_scanner)),
            Tab(icon: Icon(Icons.add_box_outlined)),
            Tab(icon: Icon(Icons.history)),
          ]),
        ),
        body: TabBarView(children: [
          Stack(children: [
            MobileScanner(controller: _controller, onDetect: _onDetect),
            Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: IconButton.filledTonal(icon: const Icon(Icons.flashlight_on_outlined), onPressed: _controller.toggleTorch),
              ),
            ),
          ]),
          const _QrGenerator(),
          Builder(builder: (context) {
            final items = ref.watch(documentRepositoryProvider).qrHistory();
            return ListView(children: [
              for (final (format, value, at) in items)
                ListTile(
                  leading: const Icon(Icons.qr_code),
                  title: Text(value, maxLines: 2, overflow: TextOverflow.ellipsis),
                  subtitle: Text('$format · ${at.toLocal()}'),
                  onTap: () => _showResult(value),
                ),
            ]);
          }),
        ]),
      ),
    );
  }
}

enum _QrKind { text, url, wifi, email, contact }

class _QrGenerator extends StatefulWidget {
  const _QrGenerator();
  @override
  State<_QrGenerator> createState() => _QrGeneratorState();
}

class _QrGeneratorState extends State<_QrGenerator> {
  _QrKind _kind = _QrKind.text;
  final _a = TextEditingController();
  final _b = TextEditingController();
  final _qrKey = GlobalKey();

  static String _esc(String s) => s.replaceAllMapped(RegExp(r'([\;,:"])'), (m) => '\\${m[1]}');

  String get _payload => switch (_kind) {
        _QrKind.text || _QrKind.url => _a.text,
        _QrKind.wifi => 'WIFI:T:WPA;S:${_esc(_a.text)};P:${_esc(_b.text)};;',
        _QrKind.email => 'mailto:${_a.text}${_b.text.isEmpty ? '' : '?subject=${Uri.encodeComponent(_b.text)}'}',
        _QrKind.contact => 'BEGIN:VCARD\nVERSION:3.0\nFN:${_a.text}\nTEL:${_b.text}\nEND:VCARD',
      };

  @override
  Widget build(BuildContext context) {
    final (la, lb) = switch (_kind) {
      _QrKind.text => ('Text', null),
      _QrKind.url => ('https://', null),
      _QrKind.wifi => ('Network name (SSID)', 'Password'),
      _QrKind.email => ('Email address', 'Subject'),
      _QrKind.contact => ('Name', 'Phone'),
    };
    return ListView(padding: const EdgeInsets.all(16), children: [
      SegmentedButton<_QrKind>(
        segments: const [
          ButtonSegment(value: _QrKind.text, icon: Icon(Icons.text_fields)),
          ButtonSegment(value: _QrKind.url, icon: Icon(Icons.link)),
          ButtonSegment(value: _QrKind.wifi, icon: Icon(Icons.wifi)),
          ButtonSegment(value: _QrKind.email, icon: Icon(Icons.email_outlined)),
          ButtonSegment(value: _QrKind.contact, icon: Icon(Icons.contact_page_outlined)),
        ],
        selected: {_kind},
        onSelectionChanged: (s) => setState(() => _kind = s.first),
      ),
      const SizedBox(height: 16),
      TextField(controller: _a, decoration: InputDecoration(labelText: la), onChanged: (_) => setState(() {})),
      if (lb != null) ...[
        const SizedBox(height: 12),
        TextField(controller: _b, decoration: InputDecoration(labelText: lb), onChanged: (_) => setState(() {})),
      ],
      const SizedBox(height: 24),
      if (_a.text.isNotEmpty)
        Center(
          child: RepaintBoundary(
            key: _qrKey,
            child: Container(
              color: Colors.white,
              padding: const EdgeInsets.all(16),
              child: QrImageView(data: _payload, size: 240),
            ),
          ),
        ),
    ]);
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/pdf/page_layout.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../scanner/application/scan_service.dart';

enum ExportTarget { share, print }

/// Export settings with a size estimate shown before anything is written.
Future<(ExportOptions, ExportTarget)?> showExportSheet(BuildContext context, WidgetRef ref, String documentId) {
  return showModalBottomSheet<(ExportOptions, ExportTarget)>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ExportSheet(documentId: documentId),
  );
}

class _ExportSheet extends ConsumerStatefulWidget {
  const _ExportSheet({required this.documentId});
  final String documentId;

  @override
  ConsumerState<_ExportSheet> createState() => _ExportSheetState();
}

class _ExportSheetState extends ConsumerState<_ExportSheet> {
  PaperSize _paper = PaperSize.a4;
  bool _landscape = false;
  int _perPage = 1;
  bool _gray = false;
  double _margin = 0;
  bool _protect = false;
  final _pw = TextEditingController();
  final _pw2 = TextEditingController();
  int? _estimate;

  @override
  void initState() {
    super.initState();
    ref.read(scanServiceProvider).estimatePdfSize(widget.documentId).then((v) {
      if (mounted) setState(() => _estimate = v);
    });
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final mismatch = _protect && _pw.text != _pw2.text;
    ExportOptions opts() => ExportOptions(
          paper: _paper,
          landscape: _landscape,
          imagesPerPage: _perPage,
          grayscale: _gray,
          marginMm: _margin,
          userPassword: _protect && _pw.text.isNotEmpty ? _pw.text : null,
        );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(t.export, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 12),
          DropdownMenu<PaperSize>(
            initialSelection: _paper,
            expandedInsets: EdgeInsets.zero,
            label: const Text('Paper'),
            onSelected: (v) => setState(() => _paper = v ?? PaperSize.a4),
            dropdownMenuEntries: [
              for (final p in PaperSize.values.where((p) => p != PaperSize.custom)) DropdownMenuEntry(value: p, label: p.label),
            ],
          ),
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, icon: Icon(Icons.crop_portrait), label: Text('Portrait')),
              ButtonSegment(value: true, icon: Icon(Icons.crop_landscape), label: Text('Landscape')),
            ],
            selected: {_landscape},
            onSelectionChanged: (s) => setState(() => _landscape = s.first),
          ),
          const SizedBox(height: 12),
          SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 1, label: Text('1')),
              ButtonSegment(value: 2, label: Text('2')),
              ButtonSegment(value: 4, label: Text('4')),
              ButtonSegment(value: 6, label: Text('6')),
            ],
            selected: {_perPage},
            onSelectionChanged: (s) => setState(() => _perPage = s.first),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Margin'),
            subtitle: Slider(value: _margin, max: 25, divisions: 5, label: '${_margin.round()} mm', onChanged: (v) => setState(() => _margin = v)),
          ),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(t.filter_grayscale), value: _gray, onChanged: (v) => setState(() => _gray = v)),
          SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(t.toolProtect), value: _protect, onChanged: (v) => setState(() => _protect = v)),
          if (_protect) ...[
            TextField(controller: _pw, obscureText: true, decoration: InputDecoration(labelText: t.password), onChanged: (_) => setState(() {})),
            const SizedBox(height: 8),
            TextField(
              controller: _pw2,
              obscureText: true,
              decoration: InputDecoration(labelText: t.confirmPassword, errorText: mismatch ? t.passwordsDontMatch : null),
              onChanged: (_) => setState(() {}),
            ),
          ],
          const SizedBox(height: 12),
          if (_estimate != null) Text(t.estimatedSize(formatBytes(_estimate!)), textAlign: TextAlign.center),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: mismatch ? null : () => Navigator.pop(context, (opts(), ExportTarget.print)),
                icon: const Icon(Icons.print_outlined),
                label: const Text('Print'),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: FilledButton.icon(
                onPressed: mismatch || (_protect && _pw.text.isEmpty) ? null : () => Navigator.pop(context, (opts(), ExportTarget.share)),
                icon: const Icon(Icons.picture_as_pdf_outlined),
                label: Text(t.share),
              ),
            ),
          ]),
        ]),
      ),
    );
  }
}

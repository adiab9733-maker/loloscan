import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../../../l10n/app_localizations.dart';
import '../application/scan_service.dart';

/// Shows the captures of the current scan that are not saved yet. The user
/// can reorder or delete them; the new list is returned on close. Files are
/// not touched here: the scanner deletes the ones that were removed.
class CaptureReviewScreen extends StatefulWidget {
  const CaptureReviewScreen({super.key, required this.captures});
  final List<Capture> captures;

  @override
  State<CaptureReviewScreen> createState() => _CaptureReviewScreenState();
}

class _CaptureReviewScreenState extends State<CaptureReviewScreen> {
  late final List<Capture> _items = List.of(widget.captures);

  void _open(Capture c) => Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white),
          body: InteractiveViewer(maxScale: 6, child: Center(child: Image.file(File(c.path)))),
        ),
      ));

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(_items);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text('${t.reviewCaptures} (${_items.length})'),
          actions: [TextButton(onPressed: () => Navigator.of(context).pop(_items), child: Text(t.done))],
        ),
        body: Column(children: [
          Padding(padding: const EdgeInsets.all(16), child: Text(t.reviewCapturesHint)),
          Expanded(
            child: ReorderableListView.builder(
              itemCount: _items.length,
              onReorderItem: (from, to) => setState(() => _items.insert(to, _items.removeAt(from))),
              itemBuilder: (context, i) {
                final c = _items[i];
                return ListTile(
                  key: ObjectKey(c),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  leading: SizedBox(
                    width: 56,
                    height: 72,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: Image.file(File(c.path), fit: BoxFit.cover, cacheWidth: 160),
                    ),
                  ),
                  title: Text('${i + 1}'),
                  onTap: () => _open(c),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: t.delete,
                    onPressed: () => setState(() => _items.removeAt(i)),
                  ),
                );
              },
            ),
          ),
        ]),
      ),
    );
  }
}

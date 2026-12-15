import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/providers.dart';
import '../../../core/router/app_router.dart';
import '../../../l10n/app_localizations.dart';
import '../../../shared/widgets/common.dart';
import '../../scanner/application/scan_service.dart';
import '../../security/app_lock_gate.dart';
import '../../settings/settings_controller.dart';
import '../domain/models.dart';
import 'library_providers.dart';

class DocumentsScreen extends ConsumerStatefulWidget {
  const DocumentsScreen({super.key});

  @override
  ConsumerState<DocumentsScreen> createState() => _DocumentsScreenState();
}

class _DocumentsScreenState extends ConsumerState<DocumentsScreen> {
  String? _folderId;
  bool _trash = false;
  SortBy _sort = SortBy.updated;
  String _query = '';
  final _selected = <String>{};

  bool get _selecting => _selected.isNotEmpty;

  void _bump() => ref.read(libraryRevisionProvider.notifier).bump();

  Future<void> _openFolder(Folder f) async {
    if (f.locked && !await ref.read(appLockServiceProvider).authenticate(reason: f.name)) return;
    setState(() => _folderId = f.id);
  }

  Future<void> _bulk(String action) async {
    final repo = ref.read(documentRepositoryProvider);
    final ids = _selected.toList();
    switch (action) {
      case 'trash':
        repo.trash(ids);
      case 'restore':
        repo.restore(ids);
      case 'purge':
        await ref.read(scanServiceProvider).deleteFiles(repo.deletePermanently(ids));
      case 'favorite':
        for (final id in ids) {
          repo.setFavorite(id, true);
        }
      case 'move':
        final target = await _pickFolder();
        if (target == null) return;
        for (final id in ids) {
          repo.move(id, target.isEmpty ? null : target);
        }
    }
    setState(_selected.clear);
    _bump();
  }

  Future<String?> _pickFolder() {
    final folders = ref.read(documentRepositoryProvider).folders();
    return showModalBottomSheet<String>(
      context: context,
      builder: (ctx) => ListView(shrinkWrap: true, children: [
        ListTile(leading: const Icon(Icons.home_outlined), title: Text(AppLocalizations.of(ctx).allDocuments), onTap: () => Navigator.pop(ctx, '')),
        for (final f in folders) ListTile(leading: const Icon(Icons.folder_outlined), title: Text(f.name), onTap: () => Navigator.pop(ctx, f.id)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final grid = ref.watch(settingsProvider).gridView;
    final query = LibraryQuery(folderId: _folderId, inFolder: _folderId != null, trash: _trash, sort: _sort);
    final docs = ref.watch(documentListProvider(query));
    final folders = _trash || _folderId != null ? const <Folder>[] : ref.watch(folderListProvider(null));
    final hits = _query.trim().isEmpty ? null : ref.read(documentRepositoryProvider).search(_query);

    return Scaffold(
      appBar: AppBar(
        leading: _selecting
            ? IconButton(icon: const Icon(Icons.close), onPressed: () => setState(_selected.clear))
            : (_folderId != null || _trash)
                ? BackButton(onPressed: () => setState(() {
                      _folderId = null;
                      _trash = false;
                    }))
                : null,
        title: Text(_selecting ? '${_selected.length}' : _trash ? t.trash : t.navDocuments),
        actions: _selecting
            ? [
                if (_trash) ...[
                  IconButton(tooltip: t.restore, icon: const Icon(Icons.restore), onPressed: () => _bulk('restore')),
                  IconButton(tooltip: t.deleteForever, icon: const Icon(Icons.delete_forever), onPressed: () => _bulk('purge')),
                ] else ...[
                  IconButton(tooltip: t.favorite, icon: const Icon(Icons.star_outline), onPressed: () => _bulk('favorite')),
                  IconButton(tooltip: t.move, icon: const Icon(Icons.drive_file_move_outline), onPressed: () => _bulk('move')),
                  IconButton(tooltip: t.delete, icon: const Icon(Icons.delete_outline), onPressed: () => _bulk('trash')),
                ],
              ]
            : [
                IconButton(
                  icon: Icon(grid ? Icons.view_list_outlined : Icons.grid_view_outlined),
                  onPressed: () => ref.read(settingsProvider.notifier).setGridView(!grid),
                ),
                PopupMenuButton<SortBy>(
                  icon: const Icon(Icons.sort),
                  tooltip: t.sortBy,
                  onSelected: (s) => setState(() => _sort = s),
                  itemBuilder: (_) => [
                    CheckedPopupMenuItem(value: SortBy.updated, checked: _sort == SortBy.updated, child: Text(t.sortUpdated)),
                    CheckedPopupMenuItem(value: SortBy.created, checked: _sort == SortBy.created, child: Text(t.sortCreated)),
                    CheckedPopupMenuItem(value: SortBy.name, checked: _sort == SortBy.name, child: Text(t.sortName)),
                    CheckedPopupMenuItem(value: SortBy.size, checked: _sort == SortBy.size, child: Text(t.sortSize)),
                  ],
                ),
                if (!_trash)
                  IconButton(tooltip: t.trash, icon: const Icon(Icons.delete_sweep_outlined), onPressed: () => setState(() => _trash = true)),
              ],
      ),
      body: Column(children: [
        if (!_trash)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SearchBar(
              hintText: t.search,
              leading: const Icon(Icons.search),
              elevation: const WidgetStatePropertyAll(0),
              onChanged: (v) => setState(() => _query = v),
            ),
          ),
        if (folders.isNotEmpty && hits == null)
          SizedBox(
            height: 48,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                for (final f in folders)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 8),
                    child: ActionChip(
                      avatar: Icon(f.locked ? Icons.lock_outline : Icons.folder_outlined, size: 18),
                      label: Text(f.name),
                      onPressed: () => _openFolder(f),
                    ),
                  ),
              ],
            ),
          ),
        Expanded(
          child: hits != null
              ? ListView(children: [
                  for (final h in hits)
                    ListTile(
                      leading: const Icon(Icons.find_in_page_outlined),
                      title: Text(h.title),
                      subtitle: Text(h.snippet, maxLines: 2, overflow: TextOverflow.ellipsis),
                      onTap: () => context.push(Routes.document(h.documentId)),
                    ),
                ])
              : docs.isEmpty
                  ? EmptyState(icon: Icons.folder_open, title: t.emptyDocumentsTitle, body: t.emptyDocumentsBody)
                  : grid
                      ? GridView.builder(
                          padding: const EdgeInsets.all(16),
                          gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                              maxCrossAxisExtent: 180, childAspectRatio: 0.66, mainAxisSpacing: 16, crossAxisSpacing: 12),
                          itemCount: docs.length,
                          itemBuilder: (_, i) => _DocCard(
                            doc: docs[i],
                            selected: _selected.contains(docs[i].id),
                            onTap: () => _tap(docs[i]),
                            onLongPress: () => setState(() => _selected.add(docs[i].id)),
                          ),
                        )
                      : ListView.builder(
                          itemCount: docs.length,
                          itemBuilder: (_, i) {
                            final d = docs[i];
                            return ListTile(
                              selected: _selected.contains(d.id),
                              leading: SizedBox(width: 44, height: 56, child: FileThumb(d.coverThumb, radius: 6)),
                              title: Text(d.title, maxLines: 1, overflow: TextOverflow.ellipsis),
                              subtitle: Text('${t.pagesCount(d.pageCount)} · ${formatBytes(d.sizeBytes)} · ${formatDate(context, d.updatedAt)}'),
                              trailing: d.favorite ? const Icon(Icons.star, size: 18) : null,
                              onTap: () => _tap(d),
                              onLongPress: () => setState(() => _selected.add(d.id)),
                            );
                          },
                        ),
        ),
      ]),
    );
  }

  void _tap(Document d) {
    if (_selecting) {
      setState(() => _selected.contains(d.id) ? _selected.remove(d.id) : _selected.add(d.id));
    } else if (!_trash) {
      context.push(Routes.document(d.id));
    }
  }
}

class _DocCard extends StatelessWidget {
  const _DocCard({required this.doc, required this.selected, required this.onTap, required this.onLongPress});
  final Document doc;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(12),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          child: Stack(fit: StackFit.expand, children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              padding: EdgeInsets.all(selected ? 6 : 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: selected ? scheme.primary : scheme.outlineVariant, width: selected ? 2 : 1),
              ),
              child: FileThumb(doc.coverThumb),
            ),
            if (doc.favorite) const PositionedDirectional(top: 6, end: 6, child: Icon(Icons.star, size: 18, color: Colors.amber)),
            if (selected) PositionedDirectional(top: 6, start: 6, child: Icon(Icons.check_circle, color: scheme.primary)),
          ]),
        ),
        const SizedBox(height: 6),
        Text(doc.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodyMedium),
        Text('${t.pagesCount(doc.pageCount)} · ${formatBytes(doc.sizeBytes)}', style: Theme.of(context).textTheme.labelSmall),
      ]),
    );
  }
}

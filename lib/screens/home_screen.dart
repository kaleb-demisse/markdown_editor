import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/screens/note_editor.dart';
import 'package:notes/screens/note_reader.dart';
import 'package:notes/screens/settings_screen.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/theme_controller.dart';
import 'package:notes/utils/note_query.dart';
import 'package:notes/widgets/note_card.dart';

class _FocusSearchIntent extends Intent {
  const _FocusSearchIntent();
}

class _NewNoteIntent extends Intent {
  const _NewNoteIntent();
}

class HomeScreen extends StatefulWidget {
  final AppServices services;
  final ThemeController themeController;

  const HomeScreen({
    super.key,
    required this.services,
    required this.themeController,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  String _searchQuery = '';
  String? _selectedCategory;
  NoteSortOrder _sortOrder = NoteSortOrder.updatedNewest;
  bool _isGridView = true;

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _importMarkdownFile() async {
    final user = widget.services.auth.currentUser;
    if (user == null) return;

    try {
      final imported = await widget.services.files.pickAndReadMarkdown();
      if (imported == null) return;

      await widget.services.notes.createNote(
        userId: user.uid,
        title: imported.title,
        content: imported.content.trim(),
        color: Note.defaultColorIndex,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported "${imported.title}".')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to import note: $e')),
      );
    }
  }

  Future<void> _togglePin(Note note) async {
    try {
      await widget.services.notes.updateNote(
        note.copyWith(isPinned: !note.isPinned),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update pin: $e')),
      );
    }
  }

  Future<void> _deleteNote(Note note) async {
    try {
      await widget.services.notes.deleteNote(note.id);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to delete note: $e')),
      );
    }
  }

  void _showNoteActions(Note note) {
    final tokens = MonochromeTokens.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  dense: true,
                  leading: Icon(
                    note.isPinned
                        ? Icons.push_pin_outlined
                        : Icons.push_pin_rounded,
                    size: 19,
                    color: tokens.textPrimary,
                  ),
                  title: Text(
                    note.isPinned ? 'Unpin note' : 'Pin note',
                    style: const TextStyle(fontSize: 14),
                  ),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _togglePin(note);
                  },
                ),
                ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.file_download_outlined,
                    size: 19,
                    color: tokens.textPrimary,
                  ),
                  title: const Text(
                    'Export Markdown',
                    style: TextStyle(fontSize: 14),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await widget.services.files.exportMarkdown(
                      title: note.title,
                      content: note.content,
                    );
                  },
                ),
                ListTile(
                  dense: true,
                  leading: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: tokens.danger,
                  ),
                  title: Text(
                    'Delete',
                    style: TextStyle(fontSize: 14, color: tokens.danger),
                  ),
                  onTap: () async {
                    Navigator.pop(sheetContext);
                    await _deleteNote(note);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _openNewNote() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NoteEditor(services: widget.services),
      ),
    );
  }

  void _openReader(Note note) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => NoteReader(
          services: widget.services,
          initialNote: note,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.services.auth.currentUser;
    final tokens = MonochromeTokens.of(context);

    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.keyF, control: true):
            _FocusSearchIntent(),
        SingleActivator(LogicalKeyboardKey.keyF, meta: true):
            _FocusSearchIntent(),
        SingleActivator(LogicalKeyboardKey.keyN, control: true):
            _NewNoteIntent(),
        SingleActivator(LogicalKeyboardKey.keyN, meta: true):
            _NewNoteIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _FocusSearchIntent: CallbackAction<_FocusSearchIntent>(
            onInvoke: (_) {
              _searchFocusNode.requestFocus();
              return null;
            },
          ),
          _NewNoteIntent: CallbackAction<_NewNoteIntent>(
            onInvoke: (_) {
              _openNewNote();
              return null;
            },
          ),
        },
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Notes'),
            centerTitle: false,
            titleSpacing: 16,
            actions: [
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  _isGridView
                      ? Icons.view_agenda_outlined
                      : Icons.grid_view_outlined,
                  size: 20,
                ),
                tooltip: _isGridView ? 'List View' : 'Grid View',
                onPressed: () => setState(() => _isGridView = !_isGridView),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.file_upload_outlined, size: 20),
                tooltip: 'Import Markdown',
                onPressed: _importMarkdownFile,
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.settings_outlined, size: 20),
                tooltip: 'Settings',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => SettingsScreen(
                        services: widget.services,
                        themeController: widget.themeController,
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1200),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                child: user == null
                    ? const Center(child: Text('Not signed in'))
                    : StreamBuilder<List<Note>>(
                        stream: widget.services.notes.watchNotes(user.uid),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                                  ConnectionState.waiting &&
                              !snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            );
                          }
                          if (snapshot.hasError) {
                            return Center(
                              child: Text(
                                'Error loading notes: ${snapshot.error}',
                                style: const TextStyle(fontSize: 13),
                              ),
                            );
                          }

                          final allNotes = snapshot.data ?? const [];
                          final categories =
                              NoteQuery.extractCategories(allNotes);
                          final activeCategory = (_selectedCategory != null &&
                                  categories.contains(_selectedCategory))
                              ? _selectedCategory
                              : null;

                          final filtered = NoteQuery.filterAndSort(
                            allNotes,
                            searchQuery: _searchQuery,
                            categoryFilter: activeCategory,
                            sortOrder: _sortOrder,
                          );

                          final pinned =
                              filtered.where((n) => n.isPinned).toList();
                          final others =
                              filtered.where((n) => !n.isPinned).toList();

                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildControlsRow(context, tokens),
                              if (categories.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                _buildCategoryBar(
                                  tokens,
                                  categories,
                                  activeCategory,
                                ),
                              ],
                              const SizedBox(height: 12),
                              Expanded(
                                child: allNotes.isEmpty
                                    ? _buildEmptyState(
                                        tokens,
                                        title: 'No notes yet',
                                        subtitle:
                                            'Tap + to write a Markdown note or import an .md file.',
                                      )
                                    : filtered.isEmpty
                                        ? _buildEmptyState(
                                            tokens,
                                            title: 'No matching notes',
                                            subtitle:
                                                'Try a different search term or clear filters.',
                                          )
                                        : _buildNotesListOrGrid(
                                            tokens,
                                            pinned: pinned,
                                            others: others,
                                          ),
                              ),
                            ],
                          );
                        },
                      ),
              ),
            ),
          ),
          floatingActionButton: SizedBox(
            width: 48,
            height: 48,
            child: FloatingActionButton(
              onPressed: _openNewNote,
              tooltip: 'New Note',
              child: const Icon(Icons.add, size: 22),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildControlsRow(BuildContext context, MonochromeTokens tokens) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 38,
            child: TextField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              onChanged: (value) => setState(() => _searchQuery = value),
              style: TextStyle(fontSize: 13, color: tokens.textPrimary),
              decoration: InputDecoration(
                hintText: 'Search notes...',
                hintStyle: TextStyle(fontSize: 13, color: tokens.textMuted),
                prefixIcon: const Icon(Icons.search, size: 18),
                prefixIconConstraints:
                    const BoxConstraints(minWidth: 36, minHeight: 36),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.close, size: 16),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        PopupMenuButton<NoteSortOrder>(
          tooltip: 'Sort notes',
          initialValue: _sortOrder,
          onSelected: (order) => setState(() => _sortOrder = order),
          itemBuilder: (context) => [
            for (final order in NoteSortOrder.values)
              PopupMenuItem<NoteSortOrder>(
                height: 38,
                value: order,
                child: Row(
                  children: [
                    Icon(
                      _sortOrder == order ? Icons.check : Icons.sort,
                      size: 15,
                      color: _sortOrder == order
                          ? tokens.textPrimary
                          : tokens.textMuted,
                    ),
                    const SizedBox(width: 8),
                    Text(order.label, style: const TextStyle(fontSize: 13)),
                  ],
                ),
              ),
          ],
          child: Container(
            height: 38,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tokens.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.swap_vert_rounded,
                    size: 16, color: tokens.textSecondary),
                const SizedBox(width: 5),
                Text(
                  _sortOrder.label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                    color: tokens.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryBar(
    MonochromeTokens tokens,
    List<String> categories,
    String? activeCategory,
  ) {
    return SizedBox(
      height: 30,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          _CategoryTab(
            label: 'All',
            selected: activeCategory == null,
            tokens: tokens,
            onTap: () => setState(() => _selectedCategory = null),
          ),
          const SizedBox(width: 6),
          for (final cat in categories) ...[
            _CategoryTab(
              label: cat,
              selected: activeCategory == cat,
              tokens: tokens,
              onTap: () => setState(
                () => _selectedCategory = activeCategory == cat ? null : cat,
              ),
            ),
            const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }

  Widget _buildNotesListOrGrid(
    MonochromeTokens tokens, {
    required List<Note> pinned,
    required List<Note> others,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width > 960
            ? 4
            : width > 620
                ? 3
                : 2;
        final aspectRatio = columns >= 4
            ? 1.12
            : columns == 3
                ? 1.05
                : 0.96;

        return CustomScrollView(
          slivers: [
            if (pinned.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Pinned',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: tokens.textMuted,
                    ),
                  ),
                ),
              ),
              _buildNoteSliver(pinned, columns, aspectRatio),
              const SliverToBoxAdapter(child: SizedBox(height: 16)),
            ],
            if (others.isNotEmpty) ...[
              if (pinned.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      'All notes',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: tokens.textMuted,
                      ),
                    ),
                  ),
                ),
              _buildNoteSliver(others, columns, aspectRatio),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 72)),
          ],
        );
      },
    );
  }

  Widget _buildNoteSliver(
    List<Note> items,
    int columns,
    double aspectRatio,
  ) {
    if (!_isGridView) {
      return SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final note = items[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: NoteCard(
                note: note,
                listLayout: true,
                onTap: () => _openReader(note),
                onLongPress: () => _showNoteActions(note),
                onTogglePin: () => _togglePin(note),
              ),
            );
          },
          childCount: items.length,
        ),
      );
    }

    return SliverGrid(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: aspectRatio,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final note = items[index];
          return NoteCard(
            note: note,
            onTap: () => _openReader(note),
            onLongPress: () => _showNoteActions(note),
            onTogglePin: () => _togglePin(note),
          );
        },
        childCount: items.length,
      ),
    );
  }

  Widget _buildEmptyState(
    MonochromeTokens tokens, {
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.article_outlined,
              size: 32,
              color: tokens.textMuted,
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: tokens.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTab extends StatelessWidget {
  final String label;
  final bool selected;
  final MonochromeTokens tokens;
  final VoidCallback onTap;

  const _CategoryTab({
    required this.label,
    required this.selected,
    required this.tokens,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? tokens.accent : tokens.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? tokens.accent : tokens.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? tokens.onAccent : tokens.textSecondary,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/screens/note_editor.dart';
import 'package:notes/screens/note_reader.dart';
import 'package:notes/screens/profile.dart';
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
    final isDark = Theme.of(context).brightness == Brightness.dark;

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
            title: const Text('Markdown Editor'),
            actions: [
              IconButton(
                icon: Icon(
                  _isGridView
                      ? Icons.view_agenda_outlined
                      : Icons.grid_view_outlined,
                ),
                tooltip: _isGridView ? 'List View' : 'Grid View',
                onPressed: () => setState(() => _isGridView = !_isGridView),
              ),
              IconButton(
                icon: Icon(
                  isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
                ),
                tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
                onPressed: () => widget.themeController
                    .toggleDarkLight(MediaQuery.platformBrightnessOf(context)),
              ),
              IconButton(
                icon: const Icon(Icons.file_upload_outlined),
                tooltip: 'Import Markdown',
                onPressed: _importMarkdownFile,
              ),
              IconButton(
                icon: const Icon(Icons.person_outline),
                tooltip: 'Account & Appearance',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => Profile(
                        services: widget.services,
                        themeController: widget.themeController,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          body: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1280),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                child: user == null
                    ? const Center(child: Text('Not signed in'))
                    : StreamBuilder<List<Note>>(
                        stream: widget.services.notes.watchNotes(user.uid),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                                  ConnectionState.waiting &&
                              !snapshot.hasData) {
                            return const Center(
                              child: CircularProgressIndicator(),
                            );
                          }
                          if (snapshot.hasError) {
                            return Center(
                              child: Text(
                                'Error loading notes: ${snapshot.error}',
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
                                const SizedBox(height: 12),
                                _buildCategoryBar(
                                  context,
                                  tokens,
                                  categories,
                                  activeCategory,
                                ),
                              ],
                              const SizedBox(height: 18),
                              Expanded(
                                child: allNotes.isEmpty
                                    ? _buildEmptyState(
                                        context,
                                        tokens,
                                        title: 'No notes yet',
                                        subtitle:
                                            'Create a Markdown note or import an .md file to begin.',
                                      )
                                    : filtered.isEmpty
                                        ? _buildEmptyState(
                                            context,
                                            tokens,
                                            title: 'No matching notes',
                                            subtitle:
                                                'Try a different search term or clear active filters.',
                                          )
                                        : _buildNotesListOrGrid(
                                            context,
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
          floatingActionButton: FloatingActionButton.extended(
            onPressed: _openNewNote,
            label: const Text('New Note'),
            icon: const Icon(Icons.add),
          ),
        ),
      ),
    );
  }

  Widget _buildControlsRow(BuildContext context, MonochromeTokens tokens) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocusNode,
            onChanged: (value) => setState(() => _searchQuery = value),
            decoration: InputDecoration(
              hintText: 'Search notes...',
              prefixIcon: const Icon(Icons.search, size: 20),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      tooltip: 'Clear search',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
              isDense: true,
            ),
          ),
        ),
        const SizedBox(width: 12),
        PopupMenuButton<NoteSortOrder>(
          tooltip: 'Sort notes',
          initialValue: _sortOrder,
          onSelected: (order) => setState(() => _sortOrder = order),
          itemBuilder: (context) => [
            for (final order in NoteSortOrder.values)
              PopupMenuItem<NoteSortOrder>(
                value: order,
                child: Row(
                  children: [
                    Icon(
                      _sortOrder == order
                          ? Icons.check
                          : Icons.sort,
                      size: 16,
                      color: _sortOrder == order
                          ? tokens.textPrimary
                          : tokens.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Text(order.label),
                  ],
                ),
              ),
          ],
          child: Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: tokens.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.sort, size: 18, color: tokens.textPrimary),
                const SizedBox(width: 8),
                Text(
                  _sortOrder.label,
                  style: Theme.of(context).textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCategoryBar(
    BuildContext context,
    MonochromeTokens tokens,
    List<String> categories,
    String? activeCategory,
  ) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _CategoryTab(
            label: 'All',
            selected: activeCategory == null,
            tokens: tokens,
            onTap: () => setState(() => _selectedCategory = null),
          ),
          const SizedBox(width: 8),
          for (final cat in categories) ...[
            _CategoryTab(
              label: cat,
              selected: activeCategory == cat,
              tokens: tokens,
              onTap: () => setState(
                () => _selectedCategory = activeCategory == cat ? null : cat,
              ),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _buildNotesListOrGrid(
    BuildContext context,
    MonochromeTokens tokens, {
    required List<Note> pinned,
    required List<Note> others,
  }) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final columns = width > 1050
            ? 4
            : width > 720
                ? 3
                : width > 460
                    ? 2
                    : 1;

        return CustomScrollView(
          slivers: [
            if (pinned.isNotEmpty) ...[
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.push_pin_outlined,
                        size: 15,
                        color: tokens.textMuted,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Pinned',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: tokens.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
              _buildNoteSliver(pinned, columns),
              const SliverToBoxAdapter(child: SizedBox(height: 22)),
            ],
            if (others.isNotEmpty) ...[
              if (pinned.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      'Notes',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            color: tokens.textMuted,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ),
              _buildNoteSliver(others, columns),
            ],
            const SliverToBoxAdapter(child: SizedBox(height: 76)),
          ],
        );
      },
    );
  }

  Widget _buildNoteSliver(List<Note> items, int columns) {
    if (!_isGridView) {
      return SliverList(
        delegate: SliverChildBuilderDelegate(
          (context, index) {
            final note = items[index];
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: NoteCard(
                note: note,
                listLayout: true,
                onTap: () => _openReader(note),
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
        crossAxisSpacing: 14,
        mainAxisSpacing: 14,
        childAspectRatio: 1.18,
      ),
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final note = items[index];
          return NoteCard(
            note: note,
            onTap: () => _openReader(note),
            onTogglePin: () => _togglePin(note),
          );
        },
        childCount: items.length,
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    MonochromeTokens tokens, {
    required String title,
    required String subtitle,
  }) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.article_outlined,
              size: 42,
              color: tokens.textMuted,
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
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
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: selected ? tokens.accent : tokens.surface,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: selected ? tokens.accent : tokens.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? tokens.onAccent : tokens.textSecondary,
          ),
        ),
      ),
    );
  }
}

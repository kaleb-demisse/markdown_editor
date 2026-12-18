import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/screens/edit_note.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/markdown_style.dart';
import 'package:notes/widgets/note_color_picker.dart';

enum _ReaderMenuAction { copy, exportMd, delete }

class NoteReader extends StatefulWidget {
  final AppServices services;
  final Note initialNote;

  const NoteReader({
    super.key,
    required this.services,
    required this.initialNote,
  });

  @override
  State<NoteReader> createState() => _NoteReaderState();
}

class _NoteReaderState extends State<NoteReader> {
  bool _showColorPicker = false;

  Future<void> _exportMarkdownFile(Note note) async {
    try {
      final savedUri = await widget.services.files.exportMarkdown(
        title: note.title,
        content: note.content,
      );
      if (!mounted) return;
      if (savedUri != null) {
        final name = savedUri.pathSegments.isNotEmpty
            ? savedUri.pathSegments.last
            : '${note.title}.md';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Note exported: $name')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error exporting note: $e')),
      );
    }
  }

  Future<void> _copyMarkdown(Note note) async {
    await Clipboard.setData(ClipboardData(text: note.content));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Markdown copied to clipboard.')),
    );
  }

  Future<void> _updateQuickFields(Note updated) async {
    try {
      await widget.services.notes.updateNote(updated);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update note: $e')),
      );
    }
  }

  Future<bool> _showDeleteConfirmationDialog(BuildContext context) async {
    final tokens = MonochromeTokens.of(context);
    final result = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) {
        return AlertDialog(
          title: const Text(
            'Delete Note',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: Text(
            'Are you sure you want to delete this note?',
            style: TextStyle(fontSize: 13.5, color: tokens.textSecondary),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text('Cancel', style: TextStyle(color: tokens.textMuted)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: tokens.danger,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete'),
            ),
          ],
        );
      },
    );
    return result ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final tokens = MonochromeTokens.of(context);

    return StreamBuilder<Note?>(
      stream: widget.services.notes.watchNote(widget.initialNote.id),
      initialData: widget.initialNote,
      builder: (context, snapshot) {
        final note = snapshot.data ?? widget.initialNote;
        final surface = NotePalette.resolve(note.color, brightness);
        final readLabel = note.readingMinutes == 0
            ? '0 min read'
            : '${note.readingMinutes} min read';

        return Scaffold(
          backgroundColor: surface.background,
          appBar: AppBar(
            backgroundColor: surface.background,
            foregroundColor: surface.textPrimary,
            iconTheme: IconThemeData(color: surface.textPrimary, size: 20),
            actions: [
              Tooltip(
                message: 'Background Color',
                child: IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      setState(() => _showColorPicker = !_showColorPicker),
                  icon: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: surface.background,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: _showColorPicker
                            ? tokens.accent
                            : tokens.strongBorder,
                        width: _showColorPicker ? 1.8 : 1.2,
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  note.isPinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                  size: 19,
                ),
                tooltip: note.isPinned ? 'Unpin' : 'Pin',
                onPressed: () => _updateQuickFields(
                  note.copyWith(isPinned: !note.isPinned),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.edit_outlined, size: 19),
                tooltip: 'Edit',
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => EditNote(
                        services: widget.services,
                        note: note,
                      ),
                    ),
                  );
                },
              ),
              PopupMenuButton<_ReaderMenuAction>(
                tooltip: 'More actions',
                icon: const Icon(Icons.more_vert, size: 19),
                onSelected: (action) async {
                  switch (action) {
                    case _ReaderMenuAction.copy:
                      await _copyMarkdown(note);
                    case _ReaderMenuAction.exportMd:
                      await _exportMarkdownFile(note);
                    case _ReaderMenuAction.delete:
                      final confirm =
                          await _showDeleteConfirmationDialog(context);
                      if (!confirm) return;
                      try {
                        await widget.services.notes.deleteNote(note.id);
                        if (!context.mounted) return;
                        Navigator.pop(context);
                      } catch (error) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                              content: Text('Failed to delete note: $error')),
                        );
                      }
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    height: 38,
                    value: _ReaderMenuAction.copy,
                    child: Row(
                      children: [
                        Icon(Icons.copy_outlined, size: 16),
                        SizedBox(width: 10),
                        Text('Copy Markdown', style: TextStyle(fontSize: 13)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    height: 38,
                    value: _ReaderMenuAction.exportMd,
                    child: Row(
                      children: [
                        Icon(Icons.file_download_outlined, size: 16),
                        SizedBox(width: 10),
                        Text('Export .md', style: TextStyle(fontSize: 13)),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    height: 38,
                    value: _ReaderMenuAction.delete,
                    child: Row(
                      children: [
                        Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: tokens.danger,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Delete',
                          style: TextStyle(fontSize: 13, color: tokens.danger),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: Column(
            children: [
              if (_showColorPicker)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: surface.elevated,
                    border: Border(
                      top: BorderSide(color: surface.border),
                      bottom: BorderSide(color: surface.border),
                    ),
                  ),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 740),
                      child: Row(
                        children: [
                          Text(
                            'Background',
                            style: TextStyle(
                              fontSize: 12,
                              color: surface.textMuted,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: NoteColorPicker(
                              selectedColor: note.color,
                              onColorSelected: (color) {
                                _updateQuickFields(note.copyWith(color: color));
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 740),
                    child: SelectionArea(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(18, 16, 18, 36),
                        children: [
                          Text(
                            note.title,
                            style: TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.35,
                              height: 1.25,
                              color: surface.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            [
                              note.date,
                              '${note.wordCount} ${note.wordCount == 1 ? 'word' : 'words'}',
                              readLabel,
                              if (note.category.isNotEmpty) note.category,
                            ].join('   |   '),
                            style: TextStyle(
                              fontSize: 12,
                              color: surface.textMuted,
                            ),
                          ),
                          const SizedBox(height: 14),
                          Divider(color: surface.border),
                          const SizedBox(height: 16),
                          MarkdownBody(
                            data: note.content,
                            selectable: false,
                            styleSheet:
                                buildEditorialMarkdownStyle(context, surface),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

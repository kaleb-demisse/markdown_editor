import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/screens/edit_note.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/markdown_style.dart';
import 'package:notes/widgets/note_color_picker.dart';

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
    final result = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text('Delete Note'),
          content: const Text('Are you sure you want to delete this note?'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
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
            iconTheme: IconThemeData(color: surface.textPrimary),
            actions: [
              Tooltip(
                message: 'Background Color',
                child: IconButton(
                  onPressed: () =>
                      setState(() => _showColorPicker = !_showColorPicker),
                  icon: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: surface.background,
                      borderRadius: BorderRadius.circular(5),
                      border: Border.all(
                        color: _showColorPicker
                            ? tokens.accent
                            : tokens.strongBorder,
                        width: _showColorPicker ? 2 : 1.4,
                      ),
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: Icon(
                  note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                ),
                tooltip: note.isPinned ? 'Unpin' : 'Pin',
                onPressed: () => _updateQuickFields(
                  note.copyWith(isPinned: !note.isPinned),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.copy_outlined),
                tooltip: 'Copy Markdown',
                onPressed: () => _copyMarkdown(note),
              ),
              IconButton(
                icon: const Icon(Icons.file_download_outlined),
                tooltip: 'Export Markdown',
                onPressed: () => _exportMarkdownFile(note),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined),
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
              IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Delete',
                onPressed: () async {
                  final confirm = await _showDeleteConfirmationDialog(context);
                  if (!confirm) return;
                  try {
                    await widget.services.notes.deleteNote(note.id);
                    if (!context.mounted) return;
                    Navigator.pop(context);
                  } catch (error) {
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Failed to delete note: $error')),
                    );
                  }
                },
              ),
            ],
          ),
          body: Column(
            children: [
              if (_showColorPicker)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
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
                      constraints: const BoxConstraints(maxWidth: 760),
                      child: Row(
                        children: [
                          Text(
                            'Background',
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(color: surface.textMuted),
                          ),
                          const SizedBox(width: 14),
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
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: SelectionArea(
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(24, 24, 24, 48),
                        children: [
                          Text(
                            note.title,
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(
                                  color: surface.textPrimary,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.4,
                                ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            [
                              note.date,
                              '${note.wordCount} ${note.wordCount == 1 ? 'word' : 'words'}',
                              readLabel,
                              if (note.category.isNotEmpty) note.category,
                            ].join('   |   '),
                            style: Theme.of(context)
                                .textTheme
                                .labelMedium
                                ?.copyWith(color: surface.textMuted),
                          ),
                          const SizedBox(height: 20),
                          Divider(color: surface.border),
                          const SizedBox(height: 20),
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

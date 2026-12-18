import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:notes/models/note.dart';
import 'package:notes/screens/edit_note.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/markdown_style.dart';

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

    return StreamBuilder<Note?>(
      stream: widget.services.notes.watchNote(widget.initialNote.id),
      initialData: widget.initialNote,
      builder: (context, snapshot) {
        final note = snapshot.data ?? widget.initialNote;
        final surface = NotePalette.resolve(note.color, brightness);

        return Scaffold(
          backgroundColor: surface.background,
          appBar: AppBar(
            backgroundColor: surface.background,
            foregroundColor: surface.textPrimary,
            iconTheme: IconThemeData(color: surface.textPrimary),
            actions: [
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
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                note.title,
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: surface.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                note.date,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: surface.textMuted,
                    ),
              ),
              const SizedBox(height: 24),
              MarkdownBody(
                data: note.content,
                styleSheet: buildEditorialMarkdownStyle(context, surface),
              ),
            ],
          ),
        );
      },
    );
  }
}

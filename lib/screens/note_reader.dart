import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:notes/models/note.dart';
import 'package:notes/screens/edit_note.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/style/app_style.dart';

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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Note exported: ${savedUri.pathSegments.isNotEmpty ? savedUri.pathSegments.last : note.title}.md')),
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
    return StreamBuilder<Note?>(
      stream: widget.services.notes.watchNote(widget.initialNote.id),
      initialData: widget.initialNote,
      builder: (context, snapshot) {
        final note = snapshot.data ?? widget.initialNote;
        final bgColor = AppStyle.cardColorFor(note.color);

        return Scaffold(
          backgroundColor: bgColor,
          appBar: AppBar(
            backgroundColor: bgColor,
            elevation: 0.0,
            iconTheme: const IconThemeData(color: Colors.black),
            actions: [
              IconButton(
                icon: const Icon(Icons.file_download_outlined, color: Colors.black),
                tooltip: 'Export Markdown',
                onPressed: () => _exportMarkdownFile(note),
              ),
              IconButton(
                icon: const Icon(Icons.edit_outlined, color: Colors.black),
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
                icon: const Icon(Icons.delete_outline, color: Colors.black),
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
            padding: const EdgeInsets.all(16.0),
            children: [
              Text(note.title, style: AppStyle.mainTitle),
              const SizedBox(height: 4.0),
              Text(note.date, style: AppStyle.dateTitle),
              const SizedBox(height: 24.0),
              MarkdownBody(
                data: note.content,
                styleSheet: MarkdownStyleSheet(
                  p: AppStyle.mainContent,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

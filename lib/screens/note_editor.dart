import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/widgets/markdown_editor_view.dart';

class NoteEditor extends StatelessWidget {
  final AppServices services;

  const NoteEditor({super.key, required this.services});

  @override
  Widget build(BuildContext context) {
    final today = Note.formatDate(DateTime.now());

    return MarkdownNoteEditor(
      screenTitle: 'New Note',
      dateLabel: today,
      initialColor: Note.defaultColorIndex,
      onSave: (draft) async {
        final user = services.auth.currentUser;
        if (user == null) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Please sign in to save notes.')),
          );
          return false;
        }
        try {
          await services.notes.createNote(
            userId: user.uid,
            title: draft.title,
            content: draft.content,
            color: draft.color,
            isPinned: draft.isPinned,
            category: draft.category,
          );
          return true;
        } catch (error) {
          if (!context.mounted) return false;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to save note: $error')),
          );
          return false;
        }
      },
    );
  }
}

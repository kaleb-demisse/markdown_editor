import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/widgets/markdown_editor_view.dart';

class EditNote extends StatelessWidget {
  final AppServices services;
  final Note note;

  const EditNote({
    super.key,
    required this.services,
    required this.note,
  });

  @override
  Widget build(BuildContext context) {
    return MarkdownNoteEditor(
      screenTitle: 'Edit Note',
      initialTitle: note.title,
      initialContent: note.content,
      dateLabel: note.date,
      initialColor: note.color,
      initialPinned: note.isPinned,
      initialCategory: note.category,
      onSave: (draft) async {
        final user = services.auth.currentUser;
        if (user == null || note.userId != user.uid) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Not authorized to edit this note.')),
          );
          return false;
        }
        try {
          await services.notes.updateNote(
            note.copyWith(
              title: draft.title,
              content: draft.content,
              color: draft.color,
              isPinned: draft.isPinned,
              category: draft.category,
            ),
          );
          return true;
        } catch (error) {
          if (!context.mounted) return false;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Failed to update note: $error')),
          );
          return false;
        }
      },
    );
  }
}

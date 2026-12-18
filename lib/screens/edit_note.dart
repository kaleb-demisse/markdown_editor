import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/markdown_style.dart';
import 'package:notes/widgets/note_color_picker.dart';

class EditNote extends StatefulWidget {
  final AppServices services;
  final Note note;

  const EditNote({
    super.key,
    required this.services,
    required this.note,
  });

  @override
  State<EditNote> createState() => _EditNoteState();
}

class _EditNoteState extends State<EditNote> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late int _color;
  bool _previewMode = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _color = widget.note.color;
    _titleController = TextEditingController(text: widget.note.title);
    _contentController = TextEditingController(text: widget.note.content);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _updateNote() async {
    final user = widget.services.auth.currentUser;
    if (user == null || widget.note.userId != user.uid) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Not authorized to edit this note.')),
      );
      return;
    }

    if (_titleController.text.trim().isEmpty ||
        _contentController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Title and content cannot be empty.')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.services.notes.updateNote(
        widget.note.copyWith(
          title: _titleController.text.trim(),
          content: _contentController.text,
          color: _color,
        ),
      );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to update note: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final surface = NotePalette.resolve(_color, brightness);

    return Scaffold(
      backgroundColor: surface.background,
      appBar: AppBar(
        backgroundColor: surface.background,
        foregroundColor: surface.textPrimary,
        iconTheme: IconThemeData(color: surface.textPrimary),
        title: Text(
          'Edit Note',
          style: TextStyle(color: surface.textPrimary),
        ),
        actions: [
          IconButton(
            icon: Icon(
              _previewMode ? Icons.edit_outlined : Icons.visibility_outlined,
            ),
            tooltip: _previewMode ? 'Edit' : 'Preview',
            onPressed: () => setState(() => _previewMode = !_previewMode),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          NoteColorPicker(
            selectedColor: _color,
            onColorSelected: (color) => setState(() => _color = color),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _titleController,
            decoration: InputDecoration(
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              filled: false,
              contentPadding: EdgeInsets.zero,
              hintText: 'Note Title',
              hintStyle: TextStyle(color: surface.textMuted),
            ),
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: surface.textPrimary,
                  fontWeight: FontWeight.w700,
                ),
            maxLines: 2,
          ),
          const SizedBox(height: 6),
          Text(
            widget.note.date,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: surface.textMuted,
                ),
          ),
          const SizedBox(height: 16),
          if (_previewMode)
            MarkdownBody(
              data: _contentController.text,
              styleSheet: buildEditorialMarkdownStyle(context, surface),
            )
          else
            TextField(
              controller: _contentController,
              decoration: InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
                hintText: 'Write Markdown here...',
                hintStyle: TextStyle(color: surface.textMuted),
              ),
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: surface.textPrimary,
                    height: 1.65,
                  ),
              maxLines: null,
              keyboardType: TextInputType.multiline,
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _saving ? null : _updateNote,
        child: _saving
            ? const SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.save_outlined),
      ),
    );
  }
}

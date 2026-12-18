import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/markdown_style.dart';
import 'package:notes/widgets/note_color_picker.dart';

class NoteEditor extends StatefulWidget {
  final AppServices services;

  const NoteEditor({super.key, required this.services});

  @override
  State<NoteEditor> createState() => _NoteEditorState();
}

class _NoteEditorState extends State<NoteEditor> {
  final String _date = Note.formatDate(DateTime.now());
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _contentController = TextEditingController();
  int _selectedColor = Note.defaultColorIndex;
  bool _previewMode = false;
  bool _saving = false;

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _saveNote() async {
    final user = widget.services.auth.currentUser;
    if (user == null) return;

    if (_titleController.text.trim().isEmpty ||
        _contentController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Title and content cannot be empty.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.services.notes.createNote(
        userId: user.uid,
        title: _titleController.text.trim(),
        content: _contentController.text,
        color: _selectedColor,
      );
      if (!mounted) return;
      Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to save note: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final surface = NotePalette.resolve(_selectedColor, brightness);

    return Scaffold(
      backgroundColor: surface.background,
      appBar: AppBar(
        backgroundColor: surface.background,
        foregroundColor: surface.textPrimary,
        iconTheme: IconThemeData(color: surface.textPrimary),
        title: Text(
          'New Note',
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
            selectedColor: _selectedColor,
            onColorSelected: (color) => setState(() => _selectedColor = color),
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
            _date,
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
        onPressed: _saving ? null : _saveNote,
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

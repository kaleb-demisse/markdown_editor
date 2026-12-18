import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/style/app_style.dart';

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
        const SnackBar(
          content: Text('Title and content cannot be empty.'),
          backgroundColor: Colors.red,
        ),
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
        SnackBar(
          content: Text('Failed to update note: $error'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bgColor = AppStyle.cardColorFor(_color);
    return Scaffold(
      backgroundColor: bgColor,
      appBar: AppBar(
        backgroundColor: bgColor,
        elevation: 0.0,
        iconTheme: const IconThemeData(color: Colors.black),
        title: const Text(
          'Edit Note',
          style: TextStyle(color: Colors.black),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: Icon(_previewMode ? Icons.edit_outlined : Icons.visibility_outlined),
            tooltip: _previewMode ? 'Edit' : 'Preview',
            onPressed: () => setState(() => _previewMode = !_previewMode),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          TextField(
            controller: _titleController,
            decoration: const InputDecoration(
              border: InputBorder.none,
              hintText: 'Note Title',
            ),
            style: AppStyle.mainTitle,
          ),
          const SizedBox(height: 8.0),
          Text(widget.note.date, style: AppStyle.dateTitle),
          const SizedBox(height: 16.0),
          if (_previewMode)
            MarkdownBody(
              data: _contentController.text,
              styleSheet: MarkdownStyleSheet(p: AppStyle.mainContent),
            )
          else
            TextField(
              controller: _contentController,
              decoration: const InputDecoration(
                border: InputBorder.none,
                hintText: 'Write Markdown here...',
              ),
              style: AppStyle.mainContent,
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
            : const Icon(Icons.save),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:notes/models/note.dart';
import 'package:notes/style/app_style.dart';

class NoteCard extends StatelessWidget {
  final VoidCallback onTap;
  final Note note;

  const NoteCard({
    super.key,
    required this.onTap,
    required this.note,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8.0),
      child: Container(
        padding: const EdgeInsets.all(12.0),
        margin: const EdgeInsets.all(8.0),
        decoration: BoxDecoration(
          color: AppStyle.cardColorFor(note.color),
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(color: Colors.black12),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              note.title,
              style: AppStyle.mainTitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 4.0),
            Text(
              note.date,
              style: AppStyle.dateTitle,
            ),
            const SizedBox(height: 8.0),
            Expanded(
              child: ClipRect(
                child: MarkdownBody(
                  data: note.content,
                  styleSheet: MarkdownStyleSheet(
                    p: AppStyle.mainContent,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

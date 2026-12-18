import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/theme/app_theme.dart';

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
    final brightness = Theme.of(context).brightness;
    final surface = NotePalette.resolve(note.color, brightness);
    final excerpt = note.plainTextExcerpt;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: surface.background,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: surface.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              note.title,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: surface.textPrimary,
                    fontWeight: FontWeight.w600,
                    height: 1.3,
                  ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            Expanded(
              child: Text(
                excerpt.isEmpty ? 'Empty note' : excerpt,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: excerpt.isEmpty
                          ? surface.textMuted
                          : surface.textPrimary.withValues(alpha: 0.85),
                      height: 1.5,
                    ),
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text(
                  note.date,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: surface.textMuted,
                        letterSpacing: 0.1,
                      ),
                ),
                const Spacer(),
                Text(
                  '${note.wordCount} ${note.wordCount == 1 ? 'word' : 'words'}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: surface.textMuted,
                      ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

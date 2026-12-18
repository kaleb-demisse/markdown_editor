import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/theme/app_theme.dart';

class NoteCard extends StatelessWidget {
  final VoidCallback onTap;
  final VoidCallback? onTogglePin;
  final Note note;
  final bool listLayout;

  const NoteCard({
    super.key,
    required this.onTap,
    this.onTogglePin,
    required this.note,
    this.listLayout = false,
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
          mainAxisSize: listLayout ? MainAxisSize.min : MainAxisSize.max,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    note.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: surface.textPrimary,
                          fontWeight: FontWeight.w600,
                          height: 1.3,
                        ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (onTogglePin != null)
                  SizedBox(
                    width: 28,
                    height: 28,
                    child: IconButton(
                      padding: EdgeInsets.zero,
                      iconSize: 16,
                      tooltip: note.isPinned ? 'Unpin note' : 'Pin note',
                      onPressed: onTogglePin,
                      icon: Icon(
                        note.isPinned
                            ? Icons.push_pin
                            : Icons.push_pin_outlined,
                        color: note.isPinned
                            ? surface.textPrimary
                            : surface.textMuted,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            if (listLayout)
              Text(
                excerpt.isEmpty ? 'Empty note' : excerpt,
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: excerpt.isEmpty
                          ? surface.textMuted
                          : surface.textPrimary.withValues(alpha: 0.85),
                      height: 1.5,
                    ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              )
            else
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
                Expanded(
                  child: Text(
                    note.category.isNotEmpty
                        ? '${note.date}   |   ${note.category}'
                        : note.date,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: surface.textMuted,
                          letterSpacing: 0.1,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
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

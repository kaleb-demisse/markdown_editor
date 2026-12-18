import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/theme/app_theme.dart';

class NoteCard extends StatelessWidget {
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final VoidCallback? onTogglePin;
  final Note note;
  final bool listLayout;

  const NoteCard({
    super.key,
    required this.onTap,
    this.onLongPress,
    this.onTogglePin,
    required this.note,
    this.listLayout = false,
  });

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final isDark = brightness == Brightness.dark;
    final surface = NotePalette.resolve(note.color, brightness);
    final excerpt = note.plainTextExcerpt;

    return Container(
      decoration: BoxDecoration(
        color: surface.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: surface.border, width: 1),
        boxShadow: isDark
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(12),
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
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: surface.textPrimary,
                          height: 1.28,
                          letterSpacing: -0.15,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (note.isPinned && onTogglePin != null)
                      GestureDetector(
                        onTap: onTogglePin,
                        behavior: HitTestBehavior.opaque,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 6, top: 2),
                          child: Icon(
                            Icons.push_pin_rounded,
                            size: 13.5,
                            color: surface.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                if (listLayout)
                  Text(
                    excerpt.isEmpty ? 'Empty note' : excerpt,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: excerpt.isEmpty
                          ? surface.textMuted
                          : surface.textPrimary.withValues(alpha: 0.72),
                      height: 1.45,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  )
                else
                  Expanded(
                    child: Text(
                      excerpt.isEmpty ? 'Empty note' : excerpt,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: excerpt.isEmpty
                            ? surface.textMuted
                            : surface.textPrimary.withValues(alpha: 0.72),
                        height: 1.42,
                      ),
                      maxLines: 5,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                const SizedBox(height: 8),
                if (note.category.isNotEmpty) ...[
                  Text(
                    note.category,
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
                      color: surface.textMuted,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                ],
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        note.date,
                        style: TextStyle(
                          fontSize: 10.5,
                          color: surface.textMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${note.wordCount}w',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: surface.textMuted,
                      ),
                      maxLines: 1,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/utils/markdown_formatter.dart';

/// Monochrome horizontal Markdown formatting ribbon with Undo/Redo and
/// monospace toggle.
class MarkdownToolbar extends StatelessWidget {
  final TextEditingController controller;
  final UndoHistoryController undoController;
  final FocusNode editorFocusNode;
  final NoteSurfaceStyle surface;
  final bool useMonospace;
  final VoidCallback onToggleMonospace;

  const MarkdownToolbar({
    super.key,
    required this.controller,
    required this.undoController,
    required this.editorFocusNode,
    required this.surface,
    required this.useMonospace,
    required this.onToggleMonospace,
  });

  void _apply(TextEditingValue Function(TextEditingValue) transform) {
    final next = transform(controller.value);
    controller.value = next;
    editorFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: surface.elevated,
        border: Border(
          top: BorderSide(color: surface.border),
          bottom: BorderSide(color: surface.border),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(
          children: [
            ValueListenableBuilder<UndoHistoryValue>(
              valueListenable: undoController,
              builder: (context, history, _) {
                return Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _ToolbarButton(
                      tooltip: 'Undo',
                      icon: Icons.undo,
                      surface: surface,
                      enabled: history.canUndo,
                      onTap: undoController.undo,
                    ),
                    _ToolbarButton(
                      tooltip: 'Redo',
                      icon: Icons.redo,
                      surface: surface,
                      enabled: history.canRedo,
                      onTap: undoController.redo,
                    ),
                  ],
                );
              },
            ),
            _Divider(surface: surface),
            _ToolbarTextButton(
              tooltip: 'Heading 1',
              label: 'H1',
              surface: surface,
              onTap: () => _apply(
                (v) => MarkdownFormatter.toggleLinePrefix(v, '# '),
              ),
            ),
            _ToolbarTextButton(
              tooltip: 'Heading 2',
              label: 'H2',
              surface: surface,
              onTap: () => _apply(
                (v) => MarkdownFormatter.toggleLinePrefix(v, '## '),
              ),
            ),
            _ToolbarTextButton(
              tooltip: 'Heading 3',
              label: 'H3',
              surface: surface,
              onTap: () => _apply(
                (v) => MarkdownFormatter.toggleLinePrefix(v, '### '),
              ),
            ),
            _Divider(surface: surface),
            _ToolbarButton(
              tooltip: 'Bold (Ctrl+B)',
              icon: Icons.format_bold,
              surface: surface,
              onTap: () => _apply(
                (v) => MarkdownFormatter.wrapSelection(
                  v,
                  prefix: '**',
                  suffix: '**',
                  placeholder: 'bold',
                ),
              ),
            ),
            _ToolbarButton(
              tooltip: 'Italic (Ctrl+I)',
              icon: Icons.format_italic,
              surface: surface,
              onTap: () => _apply(
                (v) => MarkdownFormatter.wrapSelection(
                  v,
                  prefix: '*',
                  suffix: '*',
                  placeholder: 'italic',
                ),
              ),
            ),
            _ToolbarButton(
              tooltip: 'Strikethrough',
              icon: Icons.format_strikethrough,
              surface: surface,
              onTap: () => _apply(
                (v) => MarkdownFormatter.wrapSelection(
                  v,
                  prefix: '~~',
                  suffix: '~~',
                  placeholder: 'text',
                ),
              ),
            ),
            _ToolbarButton(
              tooltip: 'Inline Code',
              icon: Icons.code,
              surface: surface,
              onTap: () => _apply(
                (v) => MarkdownFormatter.wrapSelection(
                  v,
                  prefix: '`',
                  suffix: '`',
                  placeholder: 'code',
                ),
              ),
            ),
            _ToolbarButton(
              tooltip: 'Code Block',
              icon: Icons.data_object,
              surface: surface,
              onTap: () => _apply(MarkdownFormatter.insertCodeBlock),
            ),
            _Divider(surface: surface),
            _ToolbarButton(
              tooltip: 'Quote',
              icon: Icons.format_quote,
              surface: surface,
              onTap: () => _apply(
                (v) => MarkdownFormatter.toggleLinePrefix(v, '> '),
              ),
            ),
            _ToolbarButton(
              tooltip: 'Bullet List',
              icon: Icons.format_list_bulleted,
              surface: surface,
              onTap: () => _apply(
                (v) => MarkdownFormatter.toggleLinePrefix(v, '- '),
              ),
            ),
            _ToolbarButton(
              tooltip: 'Numbered List',
              icon: Icons.format_list_numbered,
              surface: surface,
              onTap: () => _apply(
                (v) => MarkdownFormatter.toggleLinePrefix(v, '1. '),
              ),
            ),
            _ToolbarButton(
              tooltip: 'Checklist',
              icon: Icons.check_box_outlined,
              surface: surface,
              onTap: () => _apply(
                (v) => MarkdownFormatter.toggleLinePrefix(v, '- [ ] '),
              ),
            ),
            _ToolbarButton(
              tooltip: 'Link (Ctrl+K)',
              icon: Icons.link,
              surface: surface,
              onTap: () => _apply(MarkdownFormatter.insertLink),
            ),
            _ToolbarButton(
              tooltip: 'Horizontal Rule',
              icon: Icons.horizontal_rule,
              surface: surface,
              onTap: () => _apply(MarkdownFormatter.insertHorizontalRule),
            ),
            _Divider(surface: surface),
            _ToolbarTextButton(
              tooltip: useMonospace
                  ? 'Switch editor font to Sans'
                  : 'Switch editor font to Monospace',
              label: useMonospace ? 'MONO' : 'SANS',
              surface: surface,
              active: useMonospace,
              onTap: onToggleMonospace,
            ),
          ],
        ),
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  final NoteSurfaceStyle surface;

  const _Divider({required this.surface});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 1,
      height: 16,
      margin: const EdgeInsets.symmetric(horizontal: 5),
      color: surface.border,
    );
  }
}

class _ToolbarButton extends StatelessWidget {
  final String tooltip;
  final IconData icon;
  final NoteSurfaceStyle surface;
  final VoidCallback onTap;
  final bool enabled;

  const _ToolbarButton({
    required this.tooltip,
    required this.icon,
    required this.surface,
    required this.onTap,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(5),
        child: SizedBox(
          width: 30,
          height: 28,
          child: Icon(
            icon,
            size: 16.5,
            color: enabled
                ? surface.textPrimary
                : surface.textMuted.withValues(alpha: 0.45),
          ),
        ),
      ),
    );
  }
}

class _ToolbarTextButton extends StatelessWidget {
  final String tooltip;
  final String label;
  final NoteSurfaceStyle surface;
  final VoidCallback onTap;
  final bool active;

  const _ToolbarTextButton({
    required this.tooltip,
    required this.label,
    required this.surface,
    required this.onTap,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(5),
        child: Container(
          height: 26,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? surface.codeBackground : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
            border: active ? Border.all(color: surface.border) : null,
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: surface.textPrimary,
              letterSpacing: 0.2,
            ),
          ),
        ),
      ),
    );
  }
}

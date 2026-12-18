import 'package:flutter/services.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/markdown_style.dart';
import 'package:notes/utils/markdown_formatter.dart';
import 'package:notes/widgets/markdown_toolbar.dart';
import 'package:notes/widgets/note_color_picker.dart';

enum EditorViewMode { write, split, preview }

class NoteDraftResult {
  final String title;
  final String content;
  final int color;
  final bool isPinned;
  final String category;

  const NoteDraftResult({
    required this.title,
    required this.content,
    required this.color,
    required this.isPinned,
    required this.category,
  });
}

class _SaveNoteIntent extends Intent {
  const _SaveNoteIntent();
}

class _FormatBoldIntent extends Intent {
  const _FormatBoldIntent();
}

class _FormatItalicIntent extends Intent {
  const _FormatItalicIntent();
}

class _FormatLinkIntent extends Intent {
  const _FormatLinkIntent();
}

class _TogglePreviewIntent extends Intent {
  const _TogglePreviewIntent();
}

/// Shared monochrome Markdown editor supporting Write / Split / Preview modes,
/// formatting toolbar, background color picker, pinning, plain-text category,
/// keyboard shortcuts, live writing stats, and unsaved-changes confirmation.
class MarkdownNoteEditor extends StatefulWidget {
  final String screenTitle;
  final String initialTitle;
  final String initialContent;
  final String dateLabel;
  final int initialColor;
  final bool initialPinned;
  final String initialCategory;
  final Future<bool> Function(NoteDraftResult draft) onSave;

  const MarkdownNoteEditor({
    super.key,
    required this.screenTitle,
    this.initialTitle = '',
    this.initialContent = '',
    required this.dateLabel,
    this.initialColor = Note.defaultColorIndex,
    this.initialPinned = false,
    this.initialCategory = '',
    required this.onSave,
  });

  @override
  State<MarkdownNoteEditor> createState() => _MarkdownNoteEditorState();
}

class _MarkdownNoteEditorState extends State<MarkdownNoteEditor> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late final TextEditingController _categoryController;
  late final UndoHistoryController _undoController;
  final FocusNode _editorFocusNode = FocusNode();

  late int _selectedColor;
  late bool _isPinned;
  EditorViewMode _viewMode = EditorViewMode.write;
  bool _showColorPicker = false;
  bool _useMonospace = false;
  bool _saving = false;
  bool _allowPopAfterSave = false;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.initialTitle);
    _contentController = TextEditingController(text: widget.initialContent);
    _categoryController = TextEditingController(text: widget.initialCategory);
    _undoController = UndoHistoryController();
    _selectedColor = widget.initialColor;
    _isPinned = widget.initialPinned;

    _titleController.addListener(_onChanged);
    _contentController.addListener(_onChanged);
    _categoryController.addListener(_onChanged);
  }

  @override
  void dispose() {
    _titleController.removeListener(_onChanged);
    _contentController.removeListener(_onChanged);
    _categoryController.removeListener(_onChanged);
    _titleController.dispose();
    _contentController.dispose();
    _categoryController.dispose();
    _undoController.dispose();
    _editorFocusNode.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  bool get _isDirty {
    if (_allowPopAfterSave) return false;
    return _titleController.text != widget.initialTitle ||
        _contentController.text != widget.initialContent ||
        _selectedColor != widget.initialColor ||
        _isPinned != widget.initialPinned ||
        _categoryController.text.trim() != widget.initialCategory.trim();
  }

  Future<void> _handleSave() async {
    if (_saving) return;
    final title = _titleController.text.trim();
    final content = _contentController.text;
    if (title.isEmpty || content.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Title and content cannot be empty.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final ok = await widget.onSave(
        NoteDraftResult(
          title: title,
          content: content,
          color: _selectedColor,
          isPinned: _isPinned,
          category: _categoryController.text.trim(),
        ),
      );
      if (ok && mounted) {
        _allowPopAfterSave = true;
        Navigator.pop(context);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _confirmDiscard() async {
    final choice = await showDialog<_DiscardChoice>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Unsaved Changes'),
        content: const Text(
          'You have unsaved edits. Save before leaving?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, _DiscardChoice.discard),
            child: const Text('Discard'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, _DiscardChoice.cancel),
            child: const Text('Keep Editing'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, _DiscardChoice.save),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (!mounted) return;
    if (choice == _DiscardChoice.discard) {
      _allowPopAfterSave = true;
      Navigator.pop(context);
    } else if (choice == _DiscardChoice.save) {
      await _handleSave();
    }
  }

  void _applyEditorTransform(
    TextEditingValue Function(TextEditingValue) transform,
  ) {
    if (_viewMode == EditorViewMode.preview) return;
    _contentController.value = transform(_contentController.value);
    _editorFocusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    final surface = NotePalette.resolve(_selectedColor, brightness);
    final tokens = MonochromeTokens.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final canSplit = width >= 840;
    final effectiveMode =
        (_viewMode == EditorViewMode.split && !canSplit)
            ? EditorViewMode.write
            : _viewMode;

    return PopScope(
      canPop: !_isDirty || _saving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _confirmDiscard();
        }
      },
      child: Shortcuts(
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.keyS, control: true):
              _SaveNoteIntent(),
          SingleActivator(LogicalKeyboardKey.keyS, meta: true):
              _SaveNoteIntent(),
          SingleActivator(LogicalKeyboardKey.keyB, control: true):
              _FormatBoldIntent(),
          SingleActivator(LogicalKeyboardKey.keyB, meta: true):
              _FormatBoldIntent(),
          SingleActivator(LogicalKeyboardKey.keyI, control: true):
              _FormatItalicIntent(),
          SingleActivator(LogicalKeyboardKey.keyI, meta: true):
              _FormatItalicIntent(),
          SingleActivator(LogicalKeyboardKey.keyK, control: true):
              _FormatLinkIntent(),
          SingleActivator(LogicalKeyboardKey.keyK, meta: true):
              _FormatLinkIntent(),
          SingleActivator(
            LogicalKeyboardKey.keyP,
            control: true,
            shift: true,
          ): _TogglePreviewIntent(),
          SingleActivator(
            LogicalKeyboardKey.keyP,
            meta: true,
            shift: true,
          ): _TogglePreviewIntent(),
        },
        child: Actions(
          actions: <Type, Action<Intent>>{
            _SaveNoteIntent: CallbackAction<_SaveNoteIntent>(
              onInvoke: (_) {
                _handleSave();
                return null;
              },
            ),
            _FormatBoldIntent: CallbackAction<_FormatBoldIntent>(
              onInvoke: (_) {
                _applyEditorTransform(
                  (v) => MarkdownFormatter.wrapSelection(
                    v,
                    prefix: '**',
                    suffix: '**',
                    placeholder: 'bold',
                  ),
                );
                return null;
              },
            ),
            _FormatItalicIntent: CallbackAction<_FormatItalicIntent>(
              onInvoke: (_) {
                _applyEditorTransform(
                  (v) => MarkdownFormatter.wrapSelection(
                    v,
                    prefix: '*',
                    suffix: '*',
                    placeholder: 'italic',
                  ),
                );
                return null;
              },
            ),
            _FormatLinkIntent: CallbackAction<_FormatLinkIntent>(
              onInvoke: (_) {
                _applyEditorTransform(MarkdownFormatter.insertLink);
                return null;
              },
            ),
            _TogglePreviewIntent: CallbackAction<_TogglePreviewIntent>(
              onInvoke: (_) {
                setState(() {
                  _viewMode = _viewMode == EditorViewMode.preview
                      ? EditorViewMode.write
                      : EditorViewMode.preview;
                });
                return null;
              },
            ),
          },
          child: Scaffold(
            backgroundColor: surface.background,
            appBar: AppBar(
              backgroundColor: surface.background,
              foregroundColor: surface.textPrimary,
              iconTheme: IconThemeData(color: surface.textPrimary),
              title: Text(
                widget.screenTitle,
                style: TextStyle(color: surface.textPrimary),
              ),
              actions: [
                _ModeTabs(
                  current: effectiveMode,
                  canSplit: canSplit,
                  surface: surface,
                  tokens: tokens,
                  onSelected: (mode) => setState(() => _viewMode = mode),
                ),
                const SizedBox(width: 6),
                Tooltip(
                  message: 'Note Background Color',
                  child: IconButton(
                    onPressed: () =>
                        setState(() => _showColorPicker = !_showColorPicker),
                    icon: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        color: surface.background,
                        borderRadius: BorderRadius.circular(5),
                        border: Border.all(
                          color: _showColorPicker
                              ? tokens.accent
                              : tokens.strongBorder,
                          width: _showColorPicker ? 2 : 1.4,
                        ),
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: _isPinned ? 'Unpin note' : 'Pin note',
                  onPressed: () => setState(() => _isPinned = !_isPinned),
                  icon: Icon(
                    _isPinned ? Icons.push_pin : Icons.push_pin_outlined,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 12, left: 4),
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      minimumSize: const Size(74, 36),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    onPressed: _saving ? null : _handleSave,
                    child: _saving
                        ? SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: tokens.onAccent,
                            ),
                          )
                        : const Text('Save'),
                  ),
                ),
              ],
            ),
            body: Column(
              children: [
                if (_showColorPicker)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: surface.elevated,
                      border: Border(
                        top: BorderSide(color: surface.border),
                        bottom: BorderSide(color: surface.border),
                      ),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Row(
                          children: [
                            Text(
                              'Background',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(color: surface.textMuted),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: NoteColorPicker(
                                selectedColor: _selectedColor,
                                onColorSelected: (color) =>
                                    setState(() => _selectedColor = color),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (effectiveMode != EditorViewMode.preview)
                  MarkdownToolbar(
                    controller: _contentController,
                    undoController: _undoController,
                    editorFocusNode: _editorFocusNode,
                    surface: surface,
                    useMonospace: _useMonospace,
                    onToggleMonospace: () =>
                        setState(() => _useMonospace = !_useMonospace),
                  ),
                Expanded(
                  child: effectiveMode == EditorViewMode.split
                      ? _buildSplitLayout(context, surface)
                      : _buildSingleLayout(
                          context,
                          surface,
                          isPreview: effectiveMode == EditorViewMode.preview,
                        ),
                ),
                _EditorStatusBar(
                  content: _contentController.text,
                  isDirty: _isDirty,
                  surface: surface,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSingleLayout(
    BuildContext context,
    NoteSurfaceStyle surface, {
    required bool isPreview,
  }) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 36),
          children: [
            _buildHeaderFields(context, surface, readOnly: isPreview),
            const SizedBox(height: 18),
            Divider(color: surface.border),
            const SizedBox(height: 18),
            if (isPreview)
              _buildMarkdownPreview(context, surface)
            else
              _buildContentInput(context, surface),
          ],
        ),
      ),
    );
  }

  Widget _buildSplitLayout(BuildContext context, NoteSurfaceStyle surface) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
            children: [
              _buildHeaderFields(context, surface, readOnly: false),
              const SizedBox(height: 16),
              Divider(color: surface.border),
              const SizedBox(height: 16),
              _buildContentInput(context, surface),
            ],
          ),
        ),
        Container(width: 1, color: surface.border),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 20, 24, 36),
            children: [
              Text(
                _titleController.text.trim().isEmpty
                    ? 'Untitled Note'
                    : _titleController.text.trim(),
                style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                      color: _titleController.text.trim().isEmpty
                          ? surface.textMuted
                          : surface.textPrimary,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.4,
                    ),
              ),
              const SizedBox(height: 6),
              _buildPlainMetadataLine(context, surface),
              const SizedBox(height: 16),
              Divider(color: surface.border),
              const SizedBox(height: 16),
              _buildMarkdownPreview(context, surface),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildHeaderFields(
    BuildContext context,
    NoteSurfaceStyle surface, {
    required bool readOnly,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (readOnly)
          Text(
            _titleController.text.trim().isEmpty
                ? 'Untitled Note'
                : _titleController.text.trim(),
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: surface.textPrimary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
          )
        else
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
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  color: surface.textPrimary,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                ),
            maxLines: 2,
          ),
        const SizedBox(height: 8),
        if (readOnly)
          _buildPlainMetadataLine(context, surface)
        else
          Row(
            children: [
              Text(
                widget.dateLabel,
                style: Theme.of(context)
                    .textTheme
                    .labelMedium
                    ?.copyWith(color: surface.textMuted),
              ),
              const SizedBox(width: 16),
              Text(
                '|',
                style: TextStyle(color: surface.border),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: TextField(
                  controller: _categoryController,
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    filled: false,
                    isDense: true,
                    contentPadding: EdgeInsets.zero,
                    hintText: 'Category (optional)',
                    hintStyle: TextStyle(
                      color: surface.textMuted,
                      fontSize: 13,
                    ),
                  ),
                  style: Theme.of(context)
                      .textTheme
                      .labelMedium
                      ?.copyWith(color: surface.textPrimary),
                  maxLines: 1,
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildPlainMetadataLine(
    BuildContext context,
    NoteSurfaceStyle surface,
  ) {
    final category = _categoryController.text.trim();
    return Text(
      category.isEmpty ? widget.dateLabel : '${widget.dateLabel}   |   $category',
      style: Theme.of(context)
          .textTheme
          .labelMedium
          ?.copyWith(color: surface.textMuted),
    );
  }

  Widget _buildContentInput(BuildContext context, NoteSurfaceStyle surface) {
    final style = _useMonospace
        ? AppTheme.monoStyle(
            color: surface.textPrimary,
            fontSize: 15,
            height: 1.65,
          )
        : Theme.of(context).textTheme.bodyLarge?.copyWith(
              color: surface.textPrimary,
              fontSize: 16,
              height: 1.7,
            );

    return TextField(
      controller: _contentController,
      focusNode: _editorFocusNode,
      undoController: _undoController,
      decoration: InputDecoration(
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        filled: false,
        contentPadding: EdgeInsets.zero,
        hintText: 'Start writing in Markdown...',
        hintStyle: TextStyle(color: surface.textMuted),
      ),
      style: style,
      maxLines: null,
      minLines: 16,
      keyboardType: TextInputType.multiline,
    );
  }

  Widget _buildMarkdownPreview(BuildContext context, NoteSurfaceStyle surface) {
    final text = _contentController.text;
    if (text.trim().isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(top: 16),
        child: Text(
          'Nothing to preview yet.',
          style: TextStyle(color: surface.textMuted),
        ),
      );
    }

    return SelectionArea(
      child: MarkdownBody(
        data: text,
        selectable: false,
        styleSheet: buildEditorialMarkdownStyle(context, surface),
      ),
    );
  }
}

class _ModeTabs extends StatelessWidget {
  final EditorViewMode current;
  final bool canSplit;
  final NoteSurfaceStyle surface;
  final MonochromeTokens tokens;
  final ValueChanged<EditorViewMode> onSelected;

  const _ModeTabs({
    required this.current,
    required this.canSplit,
    required this.surface,
    required this.tokens,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final options = [
      (EditorViewMode.write, 'Write'),
      if (canSplit) (EditorViewMode.split, 'Split'),
      (EditorViewMode.preview, 'Preview'),
    ];

    return Container(
      height: 34,
      decoration: BoxDecoration(
        color: surface.elevated,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: surface.border),
      ),
      padding: const EdgeInsets.all(2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final item in options)
            InkWell(
              onTap: () => onSelected(item.$1),
              borderRadius: BorderRadius.circular(4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: current == item.$1 ? tokens.accent : Colors.transparent,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  item.$2,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: current == item.$1
                        ? tokens.onAccent
                        : surface.textMuted,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _EditorStatusBar extends StatelessWidget {
  final String content;
  final bool isDirty;
  final NoteSurfaceStyle surface;

  const _EditorStatusBar({
    required this.content,
    required this.isDirty,
    required this.surface,
  });

  @override
  Widget build(BuildContext context) {
    final words = Note.countWords(content);
    final chars = content.length;
    final mins = words == 0 ? 0 : (words / 200).ceil();
    final readLabel = mins == 0 ? '0 min read' : '$mins min read';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: BoxDecoration(
        color: surface.elevated,
        border: Border(top: BorderSide(color: surface.border)),
      ),
      child: Row(
        children: [
          Text(
            '$words ${words == 1 ? 'word' : 'words'}   $chars chars   $readLabel',
            style: Theme.of(context)
                .textTheme
                .labelSmall
                ?.copyWith(color: surface.textMuted),
          ),
          const Spacer(),
          Text(
            isDirty ? 'Unsaved' : 'Synced',
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: isDirty ? surface.textPrimary : surface.textMuted,
                  fontWeight: isDirty ? FontWeight.w600 : FontWeight.w400,
                ),
          ),
        ],
      ),
    );
  }
}

enum _DiscardChoice { discard, cancel, save }

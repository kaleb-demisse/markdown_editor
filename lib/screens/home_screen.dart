import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/screens/note_editor.dart';
import 'package:notes/screens/note_reader.dart';
import 'package:notes/screens/profile.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/theme_controller.dart';
import 'package:notes/widgets/note_card.dart';

class HomeScreen extends StatefulWidget {
  final AppServices services;
  final ThemeController themeController;

  const HomeScreen({
    super.key,
    required this.services,
    required this.themeController,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  Future<void> _importMarkdownFile() async {
    final user = widget.services.auth.currentUser;
    if (user == null) return;

    try {
      final imported = await widget.services.files.pickAndReadMarkdown();
      if (imported == null) return;

      await widget.services.notes.createNote(
        userId: user.uid,
        title: imported.title,
        content: imported.content.trim(),
        color: Note.defaultColorIndex,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Imported "${imported.title}".')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to import note: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.services.auth.currentUser;
    final tokens = MonochromeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Markdown Editor'),
        actions: [
          IconButton(
            icon: Icon(
              isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined,
            ),
            tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            onPressed: () => widget.themeController
                .toggleDarkLight(MediaQuery.platformBrightnessOf(context)),
          ),
          IconButton(
            icon: const Icon(Icons.file_upload_outlined),
            tooltip: 'Import Markdown',
            onPressed: _importMarkdownFile,
          ),
          IconButton(
            icon: const Icon(Icons.person_outline),
            tooltip: 'Profile',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => Profile(
                    services: widget.services,
                    themeController: widget.themeController,
                  ),
                ),
              );
            },
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your Notes',
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: tokens.textPrimary,
                  ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: user == null
                  ? const Center(child: Text('Not signed in'))
                  : StreamBuilder<List<Note>>(
                      stream: widget.services.notes.watchNotes(user.uid),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                                ConnectionState.waiting &&
                            !snapshot.hasData) {
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        }
                        if (snapshot.hasError) {
                          return Center(
                            child: Text('Error loading notes: ${snapshot.error}'),
                          );
                        }
                        final notes = snapshot.data ?? const [];
                        if (notes.isEmpty) {
                          return Center(
                            child: Text(
                              'No notes yet',
                              style: TextStyle(color: tokens.textMuted),
                            ),
                          );
                        }
                        return LayoutBuilder(
                          builder: (context, constraints) {
                            final width = constraints.maxWidth;
                            final columns = width > 1100
                                ? 4
                                : width > 750
                                    ? 3
                                    : width > 480
                                        ? 2
                                        : 1;
                            return GridView.builder(
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                crossAxisSpacing: 14,
                                mainAxisSpacing: 14,
                                childAspectRatio: 1.2,
                              ),
                              itemCount: notes.length,
                              itemBuilder: (context, index) {
                                final note = notes[index];
                                return NoteCard(
                                  note: note,
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (context) => NoteReader(
                                          services: widget.services,
                                          initialNote: note,
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => NoteEditor(services: widget.services),
            ),
          );
        },
        label: const Text('New Note'),
        icon: const Icon(Icons.add),
      ),
    );
  }
}

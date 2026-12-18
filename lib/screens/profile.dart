import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/theme_controller.dart';

class Profile extends StatefulWidget {
  final AppServices services;
  final ThemeController themeController;

  const Profile({
    super.key,
    required this.services,
    required this.themeController,
  });

  @override
  State<Profile> createState() => _ProfileState();
}

class _ProfileState extends State<Profile> {
  Future<void> _logOut() async {
    try {
      await widget.services.auth.signOut();
      if (!mounted) return;
      Navigator.popUntil(context, (route) => route.isFirst);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error logging out: $e')),
      );
    }
  }

  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Account'),
        content: const Text(
          'This permanently deletes your account. Are you sure?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    try {
      await widget.services.auth.deleteAccount();
      if (!mounted) return;
      Navigator.popUntil(context, (route) => route.isFirst);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Account successfully deleted.')),
      );
    } on AppAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error deleting account: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.services.auth.currentUser;
    final String email = user?.email ?? 'Unknown';
    final tokens = MonochromeTokens.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Account & Appearance')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tokens.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: tokens.elevatedSurface,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: tokens.border),
                            ),
                            child: Icon(
                              Icons.person_outline,
                              color: tokens.textPrimary,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Signed in as',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(color: tokens.textMuted),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  email,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w600),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (user != null) ...[
                        const SizedBox(height: 16),
                        Divider(color: tokens.border),
                        const SizedBox(height: 12),
                        StreamBuilder<List<Note>>(
                          stream: widget.services.notes.watchNotes(user.uid),
                          builder: (context, snapshot) {
                            final notes = snapshot.data ?? const [];
                            final totalWords = notes.fold<int>(
                              0,
                              (sum, n) => sum + n.wordCount,
                            );
                            return Row(
                              children: [
                                Expanded(
                                  child: _StatColumn(
                                    label: 'Notes',
                                    value: '${notes.length}',
                                    tokens: tokens,
                                  ),
                                ),
                                Expanded(
                                  child: _StatColumn(
                                    label: 'Total Words',
                                    value: '$totalWords',
                                    tokens: tokens,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: tokens.surface,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: tokens.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Theme',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                      const SizedBox(height: 12),
                      ListenableBuilder(
                        listenable: widget.themeController,
                        builder: (context, _) {
                          final current = widget.themeController.themeMode;
                          return Row(
                            children: [
                              for (final entry in const [
                                (ThemeMode.system, 'System'),
                                (ThemeMode.light, 'Light'),
                                (ThemeMode.dark, 'Dark'),
                              ])
                                Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 3,
                                    ),
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        backgroundColor: current == entry.$1
                                            ? tokens.accent
                                            : tokens.surface,
                                        foregroundColor: current == entry.$1
                                            ? tokens.onAccent
                                            : tokens.textPrimary,
                                        side: BorderSide(
                                          color: current == entry.$1
                                              ? tokens.accent
                                              : tokens.border,
                                        ),
                                      ),
                                      onPressed: () => widget.themeController
                                          .setThemeMode(entry.$1),
                                      child: Text(entry.$2),
                                    ),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: _logOut,
                  child: const Text('Log Out'),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: tokens.danger,
                    side: BorderSide(color: tokens.danger),
                  ),
                  onPressed: _deleteAccount,
                  child: const Text('Delete Account'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatColumn extends StatelessWidget {
  final String label;
  final String value;
  final MonochromeTokens tokens;

  const _StatColumn({
    required this.label,
    required this.value,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: tokens.textMuted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

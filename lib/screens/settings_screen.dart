import 'package:material_ui/material_ui.dart';
import 'package:notes/models/note.dart';
import 'package:notes/screens/log_in.dart';
import 'package:notes/services/app_services.dart';
import 'package:notes/services/auth_service.dart';
import 'package:notes/services/syncing_notes_repository.dart';
import 'package:notes/theme/app_theme.dart';
import 'package:notes/theme/theme_controller.dart';

enum _UnsyncedSignOutAction {
  cancel,
  discard,
  saveCopy,
}

class SettingsScreen extends StatefulWidget {
  final AppServices services;
  final ThemeController themeController;

  const SettingsScreen({
    super.key,
    required this.services,
    required this.themeController,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  Future<void> _sendPasswordReset(String? email) async {
    if (email == null || email.trim().isEmpty) return;
    try {
      await widget.services.auth.sendPasswordResetEmail(email.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Password reset email sent to $email.')),
      );
    } on AppAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to send reset email: $e')),
      );
    }
  }

  Future<void> _confirmLogout() async {
    final tokens = MonochromeTokens.of(context);
    final syncRepo = widget.services.syncRepository;

    if (syncRepo != null) {
      final prep = await syncRepo.prepareSignOut();
      if (!mounted) return;

      if (prep.requiresDecision) {
        final choice = await showDialog<_UnsyncedSignOutAction>(
          context: context,
          builder: (dialogContext) {
            return AlertDialog(
              title: const Text(
                'Unsynced Changes',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              content: Text(
                '${prep.pendingCount} ${prep.pendingCount == 1 ? 'change has' : 'changes have'} not been synced to the cloud yet. Signing out clears your cached account notes from this device.',
                style: TextStyle(fontSize: 13.5, color: tokens.textSecondary),
              ),
              actionsPadding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext)
                      .pop(_UnsyncedSignOutAction.cancel),
                  child: Text(
                    'Cancel',
                    style: TextStyle(color: tokens.textMuted),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.of(dialogContext)
                      .pop(_UnsyncedSignOutAction.discard),
                  child: Text(
                    'Discard & Log Out',
                    style: TextStyle(color: tokens.danger),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: tokens.accent,
                    foregroundColor: tokens.onAccent,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                  ),
                  onPressed: () => Navigator.of(dialogContext)
                      .pop(_UnsyncedSignOutAction.saveCopy),
                  child: const Text('Save Local Copy'),
                ),
              ],
            );
          },
        );

        if (choice == null || choice == _UnsyncedSignOutAction.cancel) return;
        try {
          final saveCopy = choice == _UnsyncedSignOutAction.saveCopy;
          await syncRepo.completeSignOut(copyUnsyncedToGuest: saveCopy);
          if (!mounted) return;
          if (saveCopy) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Saved unsynced notes to Local Workspace.'),
              ),
            );
          }
          Navigator.popUntil(context, (route) => route.isFirst);
        } catch (e) {
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error logging out: $e')),
          );
        }
        return;
      }
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Log Out',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          content: Text(
            syncRepo != null
                ? 'All changes are synced. Cached account notes will be removed from this device until you sign in again.'
                : 'Are you sure you want to end your active session?',
            style: TextStyle(fontSize: 13.5, color: tokens.textSecondary),
          ),
          actionsPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(
                'Cancel',
                style: TextStyle(color: tokens.textMuted),
              ),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: tokens.danger,
                foregroundColor: Colors.white,
                minimumSize: const Size(0, 36),
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Log Out'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;
    try {
      if (syncRepo != null) {
        await syncRepo.completeSignOut(copyUnsyncedToGuest: false);
      } else {
        await widget.services.auth.signOut();
      }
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
    final tokens = MonochromeTokens.of(context);
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Delete Account',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        content: Text(
          'This permanently deletes your account. Are you sure?',
          style: TextStyle(fontSize: 13.5, color: tokens.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text('Cancel', style: TextStyle(color: tokens.textMuted)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: tokens.danger,
              foregroundColor: Colors.white,
              minimumSize: const Size(0, 36),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    final uid = widget.services.auth.currentUser?.uid;
    try {
      await widget.services.auth.deleteAccount();
      if (uid != null) {
        await widget.services.syncRepository?.clearAccountWorkspace(uid);
      }
      await widget.services.syncRepository?.setActiveUser(null);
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

  void _openSignIn() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Login(
          services: widget.services,
          themeController: widget.themeController,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.services.auth.currentUser;
    final bool isGuest = user == null;
    final String workspaceId = user?.uid ?? Note.guestUserId;
    final String headerTitle = isGuest
        ? 'Local Workspace'
        : (user.email?.isNotEmpty == true ? user.email! : 'Signed-in Account');
    final String initial =
        headerTitle.trim().isNotEmpty ? headerTitle.trim()[0].toUpperCase() : 'U';
    final tokens = MonochromeTokens.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0E0E0E) : Colors.white,
      appBar: AppBar(
        backgroundColor: isDark ? const Color(0xFF0E0E0E) : Colors.white,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_rounded, color: tokens.textPrimary),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: Text(
          'Settings',
          style: TextStyle(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            color: tokens.textPrimary,
            letterSpacing: -0.3,
          ),
        ),
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight - 24,
                    ),
                    child: IntrinsicHeight(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // ── Workspace / User Info ─────────────────────
                          Row(
                            children: [
                              Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: tokens.elevatedSurface,
                                  border: Border.all(color: tokens.border),
                                ),
                                alignment: Alignment.center,
                                child: isGuest
                                    ? Icon(
                                        Icons.folder_outlined,
                                        size: 20,
                                        color: tokens.textPrimary,
                                      )
                                    : Text(
                                        initial,
                                        style: TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.w700,
                                          color: tokens.textPrimary,
                                        ),
                                      ),
                              ),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      headerTitle,
                                      style: TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w600,
                                        color: tokens.textPrimary,
                                        letterSpacing: -0.2,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 2),
                                    StreamBuilder<List<Note>>(
                                      stream: widget.services.notes
                                          .watchNotes(workspaceId),
                                      builder: (context, snapshot) {
                                        final notes = snapshot.data ?? const [];
                                        final totalWords = notes.fold<int>(
                                          0,
                                          (sum, n) => sum + n.wordCount,
                                        );
                                        final stats =
                                            '${notes.length} ${notes.length == 1 ? 'note' : 'notes'}, $totalWords ${totalWords == 1 ? 'word' : 'words'}';
                                        return Text(
                                          isGuest
                                              ? '$stats on this device'
                                              : stats,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            color: tokens.textMuted,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),

                          Divider(height: 1, thickness: 1, color: tokens.border),
                          const SizedBox(height: 18),

                          // ── Appearance Section ────────────────────────
                          Text(
                            'Appearance',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: tokens.textMuted,
                            ),
                          ),
                          const SizedBox(height: 16),

                          ListenableBuilder(
                            listenable: widget.themeController,
                            builder: (context, _) {
                              final currentMode =
                                  widget.themeController.themeMode;
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  _buildThemeCircularRow(
                                    currentMode: currentMode,
                                    tokens: tokens,
                                    isDark: isDark,
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    _themeSubtitle(currentMode),
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      color: tokens.textMuted,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 18),

                          Divider(height: 1, thickness: 1, color: tokens.border),
                          const SizedBox(height: 18),

                          // ── Account Section ───────────────────────────
                          Text(
                            'Account',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: tokens.textMuted,
                            ),
                          ),
                          const SizedBox(height: 8),

                          if (isGuest)
                            _SettingsActionRow(
                              icon: Icons.login_rounded,
                              label: 'Sign in or create account',
                              subtitle: 'Sync notes with your cloud account',
                              tokens: tokens,
                              onTap: _openSignIn,
                            )
                          else ...[
                            if (widget.services.syncState != null)
                              ValueListenableBuilder<SyncState>(
                                valueListenable: widget.services.syncState!,
                                builder: (context, state, _) {
                                  final IconData icon;
                                  if (!state.isOnline) {
                                    icon = Icons.cloud_off_rounded;
                                  } else if (state.phase == SyncPhase.error) {
                                    icon = Icons.sync_problem_rounded;
                                  } else if (state.isSyncing) {
                                    icon = Icons.sync_rounded;
                                  } else {
                                    icon = Icons.cloud_done_outlined;
                                  }
                                  return _SettingsActionRow(
                                    icon: icon,
                                    label: 'Sync now',
                                    subtitle: state.summaryLabel,
                                    tokens: tokens,
                                    trailing: state.isSyncing
                                        ? SizedBox(
                                            width: 16,
                                            height: 16,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: tokens.textMuted,
                                            ),
                                          )
                                        : Icon(
                                            Icons.refresh_rounded,
                                            size: 19,
                                            color: tokens.textMuted,
                                          ),
                                    onTap: state.isSyncing
                                        ? () {}
                                        : () {
                                            widget.services.syncRepository
                                                ?.syncNow();
                                          },
                                  );
                                },
                              ),
                            _SettingsActionRow(
                              icon: Icons.lock_outline_rounded,
                              label: 'Reset password via email',
                              tokens: tokens,
                              onTap: () => _sendPasswordReset(user.email),
                            ),
                            _SettingsActionRow(
                              icon: Icons.delete_outline_rounded,
                              label: 'Delete account',
                              tokens: tokens,
                              destructive: true,
                              onTap: _deleteAccount,
                            ),
                          ],

                          const Spacer(),
                          if (!isGuest) ...[
                            const SizedBox(height: 20),
                            _buildLogoutButton(tokens, isDark),
                          ],
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  String _themeSubtitle(ThemeMode mode) {
    switch (mode) {
      case ThemeMode.light:
        return 'Always light';
      case ThemeMode.dark:
        return 'Always dark';
      case ThemeMode.system:
        return 'Matches system appearance';
    }
  }

  Widget _buildThemeCircularRow({
    required ThemeMode currentMode,
    required MonochromeTokens tokens,
    required bool isDark,
  }) {
    final borderColor =
        isDark ? const Color(0xFF3A3A3A) : const Color(0xFFD4D4D4);

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildCircularThemeOption(
          label: 'Light',
          isSelected: currentMode == ThemeMode.light,
          tokens: tokens,
          onTap: () => widget.themeController.setThemeMode(ThemeMode.light),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white,
              border: Border.all(color: borderColor, width: 1),
            ),
          ),
        ),
        _buildCircularThemeOption(
          label: 'Auto',
          isSelected: currentMode == ThemeMode.system,
          tokens: tokens,
          onTap: () => widget.themeController.setThemeMode(ThemeMode.system),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: borderColor, width: 1),
            ),
            child: ClipOval(
              child: Row(
                children: [
                  Expanded(child: Container(color: Colors.white)),
                  Expanded(child: Container(color: const Color(0xFF0A0A0A))),
                ],
              ),
            ),
          ),
        ),
        _buildCircularThemeOption(
          label: 'Dark',
          isSelected: currentMode == ThemeMode.dark,
          tokens: tokens,
          onTap: () => widget.themeController.setThemeMode(ThemeMode.dark),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF0A0A0A),
              border: Border.all(color: borderColor, width: 1),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCircularThemeOption({
    required String label,
    required bool isSelected,
    required MonochromeTokens tokens,
    required VoidCallback onTap,
    required Widget child,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(30),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 54,
              height: 54,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: isSelected ? tokens.accent : Colors.transparent,
                  width: 1.8,
                ),
              ),
              child: child,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                color: tokens.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLogoutButton(MonochromeTokens tokens, bool isDark) {
    final bgColor =
        isDark ? const Color(0xFF221212) : const Color(0xFFFEF2F2);
    final borderColor =
        isDark ? const Color(0xFF522020) : const Color(0xFFFECACA);
    final contentColor =
        isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626);

    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: _confirmLogout,
        child: Container(
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor, width: 1),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.logout_rounded, size: 18, color: contentColor),
              const SizedBox(width: 8),
              Text(
                'Log out',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: contentColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? subtitle;
  final Widget? trailing;
  final MonochromeTokens tokens;
  final VoidCallback onTap;
  final bool destructive;

  const _SettingsActionRow({
    required this.icon,
    required this.label,
    this.subtitle,
    this.trailing,
    required this.tokens,
    required this.onTap,
    this.destructive = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = destructive ? tokens.danger : tokens.textPrimary;
    final iconColor = destructive ? tokens.danger : tokens.textSecondary;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Icon(icon, size: 19, color: iconColor),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      color: fg,
                    ),
                  ),
                  if (subtitle != null) ...[
                    const SizedBox(height: 1),
                    Text(
                      subtitle!,
                      style: TextStyle(
                        fontSize: 12,
                        color: tokens.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            trailing ??
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: tokens.textMuted,
                ),
          ],
        ),
      ),
    );
  }
}

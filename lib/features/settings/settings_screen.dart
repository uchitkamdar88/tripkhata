import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/services/backup_service.dart';
import '../../core/theme/tripkhata_colors.dart';
import '../../core/theme/tripkhata_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../domain/backup/backup_models.dart';
import '../../domain/engine/validators.dart';
import '../../state/app_providers.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _nameController = TextEditingController();
  bool _initialized = false;
  int _avatarIndex = 0;
  String? _nameError;
  bool _busy = false;
  String? _backupError;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final err = DomainValidators.validateProfileName(_nameController.text);
    if (err != null) {
      setState(() => _nameError = err);
      return;
    }
    setState(() {
      _nameError = null;
      _busy = true;
    });
    try {
      await ref.read(tripRepositoryProvider).saveProfile(
            name: _nameController.text.trim(),
            avatarIndex: _avatarIndex,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _shareBackup() async {
    setState(() {
      _busy = true;
      _backupError = null;
    });
    try {
      await BackupService.shareBackup(ref.read(tripRepositoryProvider));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup exported')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _backupError = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveBackup() async {
    setState(() {
      _busy = true;
      _backupError = null;
    });
    try {
      final path =
          await BackupService.saveBackupToFile(ref.read(tripRepositoryProvider));
      if (mounted && path != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup saved to device')),
        );
      }
    } catch (e) {
      if (mounted) setState(() => _backupError = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restoreBackup() async {
    setState(() {
      _busy = true;
      _backupError = null;
    });
    try {
      final payload = await BackupService.pickAndParseBackup();
      if (payload == null || !mounted) {
        setState(() => _busy = false);
        return;
      }
      setState(() => _busy = false);

      final mode = await _showRestorePreviewDialog(payload);
      if (mode == null || !mounted) return;

      setState(() => _busy = true);
      await ref.read(tripRepositoryProvider).restoreBackup(
            payload: payload,
            mode: mode,
          );
      _initialized = false;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              mode == BackupImportMode.replace
                  ? 'Restored ${payload.tripCount} trips (replaced existing data)'
                  : 'Merged ${payload.tripCount} trips from backup',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _backupError = e.toString();
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<BackupImportMode?> _showRestorePreviewDialog(BackupPayload payload) {
    final textTheme = Theme.of(context).textTheme;
    return showDialog<BackupImportMode>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore backup?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Backup exported ${AppDateFormatters.timestamp(payload.exportedAt)} (schema v${payload.schemaVersion}).',
              style: textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            Text(
              '• Trips: ${payload.tripCount}\n'
              '• Members: ${payload.memberCount}\n'
              '• Expenses: ${payload.expenseCount}\n'
              '• Settlements: ${payload.settlementCount}',
              style: textTheme.bodyMedium?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Choose whether to merge with your current trips or replace all local data.',
              style: textTheme.bodySmall,
            ),
          ],
        ),
        actions: [
          AppButton(
            label: 'Cancel',
            variant: AppButtonVariant.text,
            onPressed: () => Navigator.of(ctx).pop(),
          ),
          AppButton(
            label: 'Merge',
            variant: AppButtonVariant.secondary,
            onPressed: () => Navigator.of(ctx).pop(BackupImportMode.merge),
          ),
          AppButton(
            label: 'Replace all',
            variant: AppButtonVariant.destructive,
            onPressed: () => Navigator.of(ctx).pop(BackupImportMode.replace),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tk = context.tkColors;

    final prefs = ref.watch(prefsStreamProvider).value;
    if (!_initialized && prefs != null) {
      _initialized = true;
      _nameController.text = prefs.profileName ?? '';
      _avatarIndex = prefs.profileAvatarIndex;
    }
    final currentTheme = prefs?.themeMode ?? 'system';
    final lastBackupAt = prefs?.lastBackupAt;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        toolbarHeight: 64,
        leading: AppIconButton(
          icon: Icons.arrow_back,
          tooltip: 'Back',
          onPressed: () => context.pop(),
        ),
        title: Text('Settings & Backup', style: textTheme.headlineSmall),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(TripKhataTheme.spaceMd),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 672),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Local Profile
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Local profile', style: textTheme.titleLarge),
                        const SizedBox(height: 12),
                        AppTextField(
                          label: 'Display name',
                          controller: _nameController,
                          isRequired: true,
                          maxLength: DomainValidators.maxMemberNameLength,
                          errorText: _nameError,
                          onChanged: (_) => setState(() => _nameError = null),
                        ),
                        const SizedBox(height: 12),
                        Text('Avatar color', style: textTheme.labelMedium),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: [
                            for (var i = 0; i < tk.avatarPalette.length; i++)
                              InkWell(
                                onTap: () => setState(() => _avatarIndex = i),
                                customBorder: const CircleBorder(),
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: i == _avatarIndex
                                          ? scheme.primary
                                          : Colors.transparent,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: MemberAvatar(
                                    name: _nameController.text.trim().isEmpty
                                        ? 'U'
                                        : _nameController.text.trim(),
                                    colorIndex: i,
                                    size: 38,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        AppButton(
                          label: 'Save profile',
                          isLoading: _busy,
                          onPressed: _saveProfile,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TripKhataTheme.spaceMd),

                  // Theme selector
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Appearance', style: textTheme.titleLarge),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            SelectableChip(
                              label: 'System',
                              icon: Icons.brightness_auto_outlined,
                              selected: currentTheme == 'system',
                              onTap: () => ref
                                  .read(tripRepositoryProvider)
                                  .setThemeMode('system'),
                            ),
                            SelectableChip(
                              label: 'Light',
                              icon: Icons.light_mode_outlined,
                              selected: currentTheme == 'light',
                              onTap: () => ref
                                  .read(tripRepositoryProvider)
                                  .setThemeMode('light'),
                            ),
                            SelectableChip(
                              label: 'Dark',
                              icon: Icons.dark_mode_outlined,
                              selected: currentTheme == 'dark',
                              onTap: () => ref
                                  .read(tripRepositoryProvider)
                                  .setThemeMode('dark'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TripKhataTheme.spaceMd),

                  // Backup & Restore
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Backup & restore', style: textTheme.titleLarge),
                        const SizedBox(height: 4),
                        Text(
                          'All trips are stored offline on this device. Export a versioned JSON backup anytime.',
                          style: textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(
                              TripKhataTheme.radiusMd,
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.history,
                                size: 18,
                                color: scheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  lastBackupAt != null
                                      ? 'Last backup: ${AppDateFormatters.timestamp(lastBackupAt)}'
                                      : 'Last backup: Never backed up',
                                  style: tk.monoTextStyle,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (_backupError != null) ...[
                          const SizedBox(height: 12),
                          ErrorState(
                            message: _backupError!,
                            inline: true,
                            onRetry: () => setState(() => _backupError = null),
                            retryLabel: 'Dismiss',
                          ),
                        ],
                        const SizedBox(height: 14),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            AppButton(
                              label: 'Share JSON backup',
                              icon: Icons.share_outlined,
                              onPressed: _busy ? null : _shareBackup,
                            ),
                            AppButton(
                              label: 'Save to Files',
                              icon: Icons.save_alt_outlined,
                              variant: AppButtonVariant.secondary,
                              onPressed: _busy ? null : _saveBackup,
                            ),
                            AppButton(
                              label: 'Restore backup',
                              icon: Icons.restore_outlined,
                              variant: AppButtonVariant.tonal,
                              onPressed: _busy ? null : _restoreBackup,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TripKhataTheme.spaceMd),

                  AppCard(
                    variant: AppCardVariant.tonal,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('About TripKhata', style: textTheme.titleMedium),
                        const SizedBox(height: 4),
                        Text(
                          'v${BackupService.appVersion} · 100% offline · ₹ INR only · Zero tracking, ads, or cloud dependencies.',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tripkhata_theme.dart';
import '../../core/widgets/widgets.dart';
import '../../domain/engine/validators.dart';
import '../../state/app_providers.dart';

class ManageMembersScreen extends ConsumerStatefulWidget {
  const ManageMembersScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<ManageMembersScreen> createState() =>
      _ManageMembersScreenState();
}

class _ManageMembersScreenState extends ConsumerState<ManageMembersScreen> {
  final _nameController = TextEditingController();
  final _contactController = TextEditingController();
  bool _isGuest = false;
  String? _errorText;
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _contactController.dispose();
    super.dispose();
  }

  Future<void> _addMember() async {
    setState(() {
      _errorText = null;
      _saving = true;
    });
    try {
      await ref.read(tripRepositoryProvider).addMember(
            tripId: widget.tripId,
            name: _nameController.text,
            contact: _contactController.text,
            isGuest: _isGuest,
          );
      _nameController.clear();
      _contactController.clear();
      setState(() {
        _isGuest = false;
        _saving = false;
      });
    } catch (e) {
      setState(() {
        _saving = false;
        _errorText = e
            .toString()
            .replaceFirst('Invalid argument(s): ', '')
            .replaceFirst('Bad state: ', '');
      });
    }
  }

  Future<void> _removeMember(String memberId, String memberName) async {
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: 'Remove $memberName?',
      message:
          'This removes $memberName from the trip. Members with existing expenses or settlements cannot be removed.',
      confirmLabel: 'Remove',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    try {
      await ref
          .read(tripRepositoryProvider)
          .deleteMember(tripId: widget.tripId, memberId: memberId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$memberName removed')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              e.toString().replaceFirst('Bad state: ', ''),
            ),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bundleAsync = ref.watch(tripBundleProvider(widget.tripId));

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        toolbarHeight: 64,
        leading: AppIconButton(
          icon: Icons.arrow_back,
          tooltip: 'Back',
          onPressed: () => context.pop(),
        ),
        title: Text('Trip Members', style: textTheme.headlineSmall),
      ),
      body: SafeArea(
        child: bundleAsync.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(16),
            child: LoadingState(itemCount: 2),
          ),
          error: (e, _) => Padding(
            padding: const EdgeInsets.all(16),
            child: ErrorState(message: e.toString()),
          ),
          data: (bundle) {
            if (bundle == null) {
              return const EmptyState(
                icon: Icons.group_off_outlined,
                title: 'Trip not found',
                description: 'This trip may have been deleted.',
              );
            }

            final isEnded = bundle.trip.isEnded;
            return Center(
              child: ListView(
                padding: const EdgeInsets.all(TripKhataTheme.spaceMd),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 672),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isEnded) ...[
                            const ErrorState(
                              message:
                                  'This trip has ended and is permanently read-only.',
                              inline: true,
                            ),
                            const SizedBox(height: TripKhataTheme.spaceMd),
                          ],
                          AppCard(
                            padding: EdgeInsets.zero,
                            child: Column(
                              children: [
                                for (var i = 0;
                                    i < bundle.members.length;
                                    i++) ...[
                                  if (i > 0) const Divider(),
                                  Builder(
                                    builder: (context) {
                                      final m = bundle.members[i];
                                      final canDelete = !isEnded &&
                                          bundle.members.length >
                                              DomainValidators.minTripMembers &&
                                          DomainValidators.canDeleteMember(
                                            member: m,
                                            expenses: bundle.expenses,
                                            settlements: bundle.settlements,
                                          );
                                      return ListTile(
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 16,
                                          vertical: 6,
                                        ),
                                        leading: MemberAvatar(
                                          name: m.name,
                                          colorIndex: m.avatarColorIndex,
                                          isOwner: m.isOwner,
                                        ),
                                        title: Text(
                                          '${m.name}${m.isOwner ? ' (You)' : m.isGuest ? ' (Guest)' : ''}',
                                          style: textTheme.titleMedium,
                                        ),
                                        subtitle: Text(
                                          m.contact ??
                                              (canDelete
                                                  ? 'No recorded expenses'
                                                  : m.isOwner
                                                      ? 'Trip owner'
                                                      : 'Has financial records'),
                                          style: textTheme.bodySmall,
                                        ),
                                        trailing: m.isOwner
                                            ? Icon(
                                                Icons.verified_user_outlined,
                                                color: scheme.primary,
                                              )
                                            : IconButton(
                                                tooltip: canDelete
                                                    ? 'Remove ${m.name}'
                                                    : 'Cannot remove member with expenses',
                                                onPressed: isEnded
                                                    ? null
                                                    : () => _removeMember(
                                                          m.id,
                                                          m.name,
                                                        ),
                                                icon: Icon(
                                                  canDelete
                                                      ? Icons.delete_outline
                                                      : Icons.lock_outline,
                                                  color: canDelete
                                                      ? scheme.error
                                                      : scheme.outline,
                                                ),
                                              ),
                                      );
                                    },
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (!isEnded) ...[
                            const SizedBox(height: TripKhataTheme.spaceMd),
                            AppCard(
                              padding: const EdgeInsets.all(20),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Add new member',
                                      style: textTheme.titleLarge),
                                  const SizedBox(height: 12),
                                  AppTextField(
                                    label: 'Name',
                                    controller: _nameController,
                                    isRequired: true,
                                    hintText: 'e.g. Rohan',
                                    maxLength:
                                        DomainValidators.maxMemberNameLength,
                                    errorText: _errorText,
                                  ),
                                  const SizedBox(height: 12),
                                  AppTextField(
                                    label: 'Phone or email',
                                    controller: _contactController,
                                    isOptional: true,
                                    hintText: '+91 98xxx or email',
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Checkbox(
                                        value: _isGuest,
                                        onChanged: (v) => setState(
                                          () => _isGuest = v ?? false,
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          'Guest (no account)',
                                          style: textTheme.bodyMedium,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 12),
                                  AppButton(
                                    label: 'Add member',
                                    icon: Icons.person_add_outlined,
                                    expanded: true,
                                    isLoading: _saving,
                                    onPressed: _addMember,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tripkhata_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../domain/engine/validators.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/trip_models.dart';
import '../../state/app_providers.dart';

class _DraftMember {
  const _DraftMember({
    required this.name,
    this.contact,
    this.isGuest = false,
  });

  final String name;
  final String? contact;
  final bool isGuest;
}

class CreateTripScreen extends ConsumerStatefulWidget {
  const CreateTripScreen({super.key, this.tripId});

  final String? tripId;

  bool get isEditing => tripId != null;

  @override
  ConsumerState<CreateTripScreen> createState() => _CreateTripScreenState();
}

class _CreateTripScreenState extends ConsumerState<CreateTripScreen> {
  static const List<String> _emojis = [
    '🏖️',
    '🏔️',
    '🏜️',
    '🏕️',
    '🚆',
    '✈️',
    '🚗',
    '🎉',
  ];

  final _nameController = TextEditingController();
  final _destinationController = TextEditingController();
  final _newMemberNameController = TextEditingController();
  final _newMemberContactController = TextEditingController();

  String _selectedEmoji = '🏖️';
  late DateTime _startDate;
  late DateTime _endDate;
  DefaultSplitRule _splitRule = DefaultSplitRule.equal;
  bool _newMemberGuest = false;
  final List<_DraftMember> _draftMembers = [];

  bool _initializedFromExisting = false;
  bool _submitting = false;
  bool _nameTouched = false;
  String? _memberError;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    final today = normalizeCalendarDate(DateTime.now());
    _startDate = today;
    _endDate = today.add(const Duration(days: 3));
  }

  @override
  void dispose() {
    _nameController.dispose();
    _destinationController.dispose();
    _newMemberNameController.dispose();
    _newMemberContactController.dispose();
    super.dispose();
  }

  void _initFromBundleIfNeeded() {
    if (!widget.isEditing || _initializedFromExisting) return;
    final bundle = ref.read(tripBundleProvider(widget.tripId!)).value;
    if (bundle == null) return;
    _initializedFromExisting = true;
    _nameController.text = bundle.trip.name;
    _destinationController.text = bundle.trip.destination ?? '';
    _selectedEmoji = bundle.trip.emoji;
    _startDate = bundle.trip.startDate;
    _endDate = bundle.trip.endDate;
    _splitRule = bundle.trip.defaultSplitRule;
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(initial.year, initial.month, initial.day),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      final norm = normalizeCalendarDate(picked);
      if (isStart) {
        _startDate = norm;
        if (_endDate.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      } else {
        _endDate = norm;
      }
      _submitError = null;
    });
  }

  void _addDraftMember(String ownerName) {
    final existingNames = [
      ownerName,
      ..._draftMembers.map((m) => m.name),
    ];
    final err = DomainValidators.validateNewMemberName(
      _newMemberNameController.text,
      existingNames,
    );
    if (err != null) {
      setState(() => _memberError = err);
      return;
    }
    setState(() {
      _memberError = null;
      _draftMembers.add(
        _DraftMember(
          name: _newMemberNameController.text.trim(),
          contact: _newMemberContactController.text.trim().isEmpty
              ? null
              : _newMemberContactController.text.trim(),
          isGuest: _newMemberGuest,
        ),
      );
      _newMemberNameController.clear();
      _newMemberContactController.clear();
      _newMemberGuest = false;
    });
  }

  Future<void> _submit(String ownerName, int ownerAvatarIndex) async {
    setState(() {
      _nameTouched = true;
      _submitError = null;
    });

    final nameErr = DomainValidators.validateTripName(_nameController.text);
    final dateErr = DomainValidators.validateTripDates(_startDate, _endDate);
    if (nameErr != null || dateErr != null) return;

    if (!widget.isEditing) {
      final countErr =
          DomainValidators.validateMembersCount(1 + _draftMembers.length);
      if (countErr != null) {
        setState(() => _memberError = countErr);
        return;
      }
    }

    setState(() => _submitting = true);
    try {
      final repo = ref.read(tripRepositoryProvider);
      if (widget.isEditing) {
        await repo.updateTrip(
          tripId: widget.tripId!,
          name: _nameController.text,
          destination: _destinationController.text,
          emoji: _selectedEmoji,
          startDate: _startDate,
          endDate: _endDate,
          defaultSplitRule: _splitRule,
        );
        if (mounted) context.pop();
      } else {
        final tripId = await repo.createTrip(
          name: _nameController.text,
          destination: _destinationController.text,
          emoji: _selectedEmoji,
          startDate: _startDate,
          endDate: _endDate,
          defaultSplitRule: _splitRule,
          ownerDisplayName: ownerName,
          ownerAvatarIndex: ownerAvatarIndex,
          extraMembers: [
            for (final m in _draftMembers)
              (name: m.name, contact: m.contact, isGuest: m.isGuest),
          ],
        );
        if (mounted) {
          context.go('/trips/$tripId');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _submitError = e.toString().replaceFirst('Bad state: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    if (widget.isEditing) {
      final bundleAsync = ref.watch(tripBundleProvider(widget.tripId!));
      if (bundleAsync.isLoading && !_initializedFromExisting) {
        return const Scaffold(
          body: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: LoadingState(itemCount: 2),
            ),
          ),
        );
      }
      _initFromBundleIfNeeded();
    }

    final prefs = ref.watch(prefsStreamProvider).value;
    final ownerName = prefs?.profileName ?? 'You';
    final ownerAvatar = prefs?.profileAvatarIndex ?? 0;

    final nameErr =
        _nameTouched ? DomainValidators.validateTripName(_nameController.text) : null;
    final dateErr = DomainValidators.validateTripDates(_startDate, _endDate);
    final totalDays =
        normalizeCalendarDate(_endDate).difference(normalizeCalendarDate(_startDate)).inDays +
            1;
    final isNameValid =
        DomainValidators.validateTripName(_nameController.text) == null;
    final isMembersValid = widget.isEditing || _draftMembers.isNotEmpty;
    final canSubmit = isNameValid && dateErr == null && isMembersValid;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        toolbarHeight: 64,
        leading: AppIconButton(
          icon: Icons.arrow_back,
          tooltip: 'Back',
          onPressed: () => context.pop(),
        ),
        title: Text(
          widget.isEditing ? 'Edit Trip' : 'Create Trip',
          style: textTheme.headlineSmall,
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: TripKhataTheme.spaceMd),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(TripKhataTheme.radiusFull),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 15, color: scheme.primary),
                const SizedBox(width: 6),
                Text('₹ INR', style: textTheme.labelMedium),
              ],
            ),
          ),
        ],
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
                  if (_submitError != null) ...[
                    ErrorState(message: _submitError!, inline: true),
                    const SizedBox(height: TripKhataTheme.spaceMd),
                  ],
                  // Section 1: Trip details
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Trip details', style: textTheme.titleLarge),
                        const SizedBox(height: TripKhataTheme.spaceMd),
                        Text('Cover icon', style: textTheme.labelMedium),
                        const SizedBox(height: TripKhataTheme.spaceSm),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final emoji in _emojis)
                              Semantics(
                                button: true,
                                selected: _selectedEmoji == emoji,
                                label: 'Select icon $emoji',
                                child: InkWell(
                                  onTap: () =>
                                      setState(() => _selectedEmoji = emoji),
                                  borderRadius: BorderRadius.circular(
                                    TripKhataTheme.radiusMd,
                                  ),
                                  child: Container(
                                    width: TripKhataTheme.tapMin,
                                    height: TripKhataTheme.tapMin,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: _selectedEmoji == emoji
                                          ? scheme.surfaceContainerLow
                                          : scheme.surfaceContainerLowest,
                                      borderRadius: BorderRadius.circular(
                                        TripKhataTheme.radiusMd,
                                      ),
                                      border: Border.all(
                                        color: _selectedEmoji == emoji
                                            ? scheme.primary
                                            : scheme.outlineVariant,
                                        width: _selectedEmoji == emoji ? 2 : 1,
                                      ),
                                    ),
                                    child: Text(
                                      emoji,
                                      style: const TextStyle(fontSize: 20),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                        const SizedBox(height: TripKhataTheme.spaceMd),
                        AppTextField(
                          label: 'Trip name',
                          controller: _nameController,
                          isRequired: true,
                          hintText: 'e.g. Goa Beach Escape',
                          maxLength: DomainValidators.maxTripNameLength,
                          errorText: nameErr,
                          onChanged: (_) => setState(() => _nameTouched = true),
                        ),
                        const SizedBox(height: TripKhataTheme.spaceMd),
                        AppTextField(
                          label: 'Destination',
                          controller: _destinationController,
                          isOptional: true,
                          hintText: 'e.g. North Goa, India',
                          maxLength: DomainValidators.maxDestinationLength,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TripKhataTheme.spaceMd),
                  // Section 2: Trip dates
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text('Trip dates',
                                  style: textTheme.titleLarge),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: dateErr == null
                                    ? scheme.surfaceContainerLow
                                    : scheme.errorContainer,
                                borderRadius: BorderRadius.circular(
                                  TripKhataTheme.radiusFull,
                                ),
                              ),
                              child: Text(
                                dateErr == null
                                    ? '$totalDays ${totalDays == 1 ? 'day' : 'days'}'
                                    : 'Invalid range',
                                style: textTheme.labelMedium?.copyWith(
                                  color: dateErr == null
                                      ? scheme.primary
                                      : scheme.onErrorContainer,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: TripKhataTheme.spaceMd),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final wide = constraints.maxWidth >= 420;
                            final startTile = _DatePickerTile(
                              label: 'Start date',
                              date: _startDate,
                              onTap: () => _pickDate(isStart: true),
                            );
                            final endTile = _DatePickerTile(
                              label: 'End date',
                              date: _endDate,
                              onTap: () => _pickDate(isStart: false),
                            );
                            if (wide) {
                              return Row(
                                children: [
                                  Expanded(child: startTile),
                                  const SizedBox(width: 12),
                                  Expanded(child: endTile),
                                ],
                              );
                            }
                            return Column(
                              children: [
                                startTile,
                                const SizedBox(height: 12),
                                endTile,
                              ],
                            );
                          },
                        ),
                        if (dateErr != null) ...[
                          const SizedBox(height: 8),
                          Text(
                            dateErr,
                            style: textTheme.bodySmall?.copyWith(
                              color: scheme.error,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: TripKhataTheme.spaceMd),
                  // Section 3: Members (for create mode; link to manage in edit mode)
                  if (!widget.isEditing)
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Members (min 2)',
                                  style: textTheme.titleLarge,
                                ),
                              ),
                              Text(
                                '${1 + _draftMembers.length} added',
                                style: textTheme.bodySmall?.copyWith(
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              Container(
                                constraints: const BoxConstraints(
                                  minHeight: TripKhataTheme.tapMin,
                                ),
                                padding: const EdgeInsets.fromLTRB(8, 6, 14, 6),
                                decoration: BoxDecoration(
                                  color: scheme.surfaceContainerLow,
                                  borderRadius: BorderRadius.circular(
                                    TripKhataTheme.radiusFull,
                                  ),
                                  border: Border.all(
                                    color: scheme.outlineVariant,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    MemberAvatar(
                                      name: ownerName,
                                      colorIndex: ownerAvatar,
                                      size: 28,
                                      isOwner: true,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$ownerName (You)',
                                      style: textTheme.labelMedium,
                                    ),
                                  ],
                                ),
                              ),
                              for (var i = 0; i < _draftMembers.length; i++)
                                Container(
                                  constraints: const BoxConstraints(
                                    minHeight: TripKhataTheme.tapMin,
                                  ),
                                  padding:
                                      const EdgeInsets.fromLTRB(8, 4, 4, 4),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerLowest,
                                    borderRadius: BorderRadius.circular(
                                      TripKhataTheme.radiusFull,
                                    ),
                                    border: Border.all(
                                      color: scheme.outlineVariant,
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      MemberAvatar(
                                        name: _draftMembers[i].name,
                                        colorIndex: i + 1,
                                        size: 28,
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '${_draftMembers[i].name}${_draftMembers[i].isGuest ? ' (Guest)' : ''}',
                                        style: textTheme.labelMedium,
                                      ),
                                      IconButton(
                                        tooltip:
                                            'Remove ${_draftMembers[i].name}',
                                        constraints: const BoxConstraints(
                                          minWidth: 36,
                                          minHeight: 36,
                                        ),
                                        padding: EdgeInsets.zero,
                                        onPressed: () {
                                          setState(() {
                                            _draftMembers.removeAt(i);
                                          });
                                        },
                                        icon: const Icon(Icons.close, size: 16),
                                      ),
                                    ],
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: TripKhataTheme.spaceMd),
                          const Divider(),
                          const SizedBox(height: TripKhataTheme.spaceMd),
                          AppTextField(
                            label: "Friend's name",
                            controller: _newMemberNameController,
                            hintText: 'e.g. Rohan',
                            maxLength: DomainValidators.maxMemberNameLength,
                            onChanged: (_) {
                              if (_memberError != null) {
                                setState(() => _memberError = null);
                              }
                            },
                          ),
                          const SizedBox(height: 12),
                          AppTextField(
                            label: 'Phone or email',
                            controller: _newMemberContactController,
                            isOptional: true,
                            hintText: '+91 98xxx or email',
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              InkWell(
                                onTap: () => setState(
                                  () => _newMemberGuest = !_newMemberGuest,
                                ),
                                borderRadius: BorderRadius.circular(8),
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 4),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Checkbox(
                                        value: _newMemberGuest,
                                        onChanged: (v) => setState(
                                          () => _newMemberGuest = v ?? false,
                                        ),
                                      ),
                                      Flexible(
                                        child: Text(
                                          'Guest (no account)',
                                          style: textTheme.bodyMedium?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              AppButton(
                                label: 'Add member',
                                icon: Icons.person_add_outlined,
                                variant: AppButtonVariant.tonal,
                                onPressed: () => _addDraftMember(ownerName),
                              ),
                            ],
                          ),
                          if (_memberError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _memberError!,
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.error,
                              ),
                            ),
                          ] else if (_draftMembers.isEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                              'Add at least 1 more member (minimum 2 total).',
                              style: textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ],
                      ),
                    )
                  else
                    AppCard(
                      onTap: () =>
                          context.push('/trips/${widget.tripId}/members'),
                      child: Row(
                        children: [
                          Icon(Icons.group_outlined, color: scheme.primary),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Manage members',
                                    style: textTheme.titleMedium),
                                Text(
                                  'Add friends or remove unused members',
                                  style: textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right),
                        ],
                      ),
                    ),
                  const SizedBox(height: TripKhataTheme.spaceMd),
                  // Section 4: Default split rule
                  AppCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Default split rule',
                            style: textTheme.titleLarge),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<DefaultSplitRule>(
                          initialValue: _splitRule,
                          isExpanded: true,
                          decoration: const InputDecoration(),
                          items: [
                            for (final rule in DefaultSplitRule.values)
                              DropdownMenuItem(
                                value: rule,
                                child: Text(rule.label),
                              ),
                          ],
                          onChanged: (val) {
                            if (val != null) setState(() => _splitRule = val);
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: TripKhataTheme.spaceLg),
                  AppButton(
                    label: widget.isEditing ? 'Save changes' : 'Create Trip',
                    expanded: true,
                    isLoading: _submitting,
                    onPressed: canSubmit
                        ? () => _submit(ownerName, ownerAvatar)
                        : null,
                  ),
                  const SizedBox(height: TripKhataTheme.spaceLg),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DatePickerTile extends StatelessWidget {
  const _DatePickerTile({
    required this.label,
    required this.date,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            style: textTheme.labelMedium,
            children: [
              TextSpan(
                text: ' *',
                style: textTheme.labelMedium?.copyWith(color: scheme.error),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Material(
          color: scheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(TripKhataTheme.radiusMd),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(TripKhataTheme.radiusMd),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: TripKhataTheme.tapMin,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(TripKhataTheme.radiusMd),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      AppDateFormatters.fullDay(date),
                      style: textTheme.bodyMedium?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: scheme.primary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

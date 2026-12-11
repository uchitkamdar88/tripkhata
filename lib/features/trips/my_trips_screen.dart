import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tripkhata_colors.dart';
import '../../core/theme/tripkhata_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../domain/backup/backup_models.dart';
import '../../domain/engine/accounting_engine.dart';
import '../../domain/models/accounting_models.dart';
import '../../domain/models/enums.dart';
import '../../state/app_providers.dart';

enum _TripSortOption {
  dateNewest('Newest first'),
  dateOldest('Oldest first'),
  highestSpend('Highest spend'),
  nameAsc('Name A–Z');

  const _TripSortOption(this.label);
  final String label;
}

class MyTripsScreen extends ConsumerStatefulWidget {
  const MyTripsScreen({super.key});

  @override
  ConsumerState<MyTripsScreen> createState() => _MyTripsScreenState();
}

class _MyTripsScreenState extends ConsumerState<MyTripsScreen> {
  final _searchController = TextEditingController();
  TripStatus? _statusFilter;
  _TripSortOption _sortOption = _TripSortOption.dateNewest;
  bool _bannerDismissed = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tk = context.tkColors;

    final prefsAsync = ref.watch(prefsStreamProvider);
    final bundlesAsync = ref.watch(allTripBundlesProvider);

    final prefs = prefsAsync.value;
    final profileName = prefs?.profileName ?? 'Friend';
    final avatarIdx = prefs?.profileAvatarIndex ?? 0;
    final lastBackupAt = prefs?.lastBackupAt;
    final needsBackupReminder = !_bannerDismissed &&
        (bundlesAsync.value?.isNotEmpty ?? false) &&
        (lastBackupAt == null ||
            DateTime.now().difference(lastBackupAt).inDays >= 7);

    return AppShell(
      leading: const BrandLogo(size: 36, borderRadius: 10),
      title: Text('TripKhata', style: textTheme.headlineSmall),
      actions: [
        AppIconButton(
          icon: Icons.settings_outlined,
          tooltip: 'Settings & Backup',
          onPressed: () => context.push('/settings'),
        ),
        const SizedBox(width: 4),
        Semantics(
          button: true,
          label: 'Open profile and settings',
          child: InkWell(
            onTap: () => context.push('/settings'),
            customBorder: const CircleBorder(),
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: MemberAvatar(
                name: profileName,
                colorIndex: avatarIdx,
                size: 36,
              ),
            ),
          ),
        ),
      ],
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.push('/trips/new'),
        icon: const Icon(Icons.add),
        label: const Text('New Trip'),
      ),
      body: bundlesAsync.when(
        loading: () => const SingleChildScrollView(
          padding: EdgeInsets.all(TripKhataTheme.spaceMd),
          child: LoadingState(itemCount: 3),
        ),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(TripKhataTheme.spaceMd),
          child: ErrorState(
            message: err.toString(),
            onRetry: () => ref.invalidate(allTripBundlesProvider),
          ),
        ),
        data: (bundles) {
          final entries = bundles
              .map((b) => _TripListItem(
                    bundle: b,
                    status: b.trip.statusAt(),
                    summary: AccountingEngine.computeSummary(
                      trip: b.trip,
                      members: b.members,
                      expenses: b.expenses,
                      settlements: b.settlements,
                    ),
                  ))
              .toList();

          final query = _searchController.text.trim().toLowerCase();
          final filtered = entries.where((item) {
            if (_statusFilter != null && item.status != _statusFilter) {
              return false;
            }
            if (query.isNotEmpty) {
              final matchesName =
                  item.bundle.trip.name.toLowerCase().contains(query);
              final matchesDest = (item.bundle.trip.destination ?? '')
                  .toLowerCase()
                  .contains(query);
              if (!matchesName && !matchesDest) return false;
            }
            return true;
          }).toList();

          filtered.sort((a, b) => switch (_sortOption) {
                _TripSortOption.dateNewest =>
                  b.bundle.trip.startDate.compareTo(a.bundle.trip.startDate),
                _TripSortOption.dateOldest =>
                  a.bundle.trip.startDate.compareTo(b.bundle.trip.startDate),
                _TripSortOption.highestSpend => b.summary.totalSpendPaise
                    .compareTo(a.summary.totalSpendPaise),
                _TripSortOption.nameAsc => a.bundle.trip.name
                    .toLowerCase()
                    .compareTo(b.bundle.trip.name.toLowerCase()),
              });

          return ListView(
            padding: const EdgeInsets.fromLTRB(
              TripKhataTheme.spaceMd,
              TripKhataTheme.spaceMd,
              TripKhataTheme.spaceMd,
              96,
            ),
            children: [
              // Greeting
              Text(
                'Hi, $profileName',
                style: textTheme.headlineLarge,
              ),
              const SizedBox(height: 4),
              Text(
                'Track shared trip expenses and settle up cleanly.',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (needsBackupReminder) ...[
                const SizedBox(height: TripKhataTheme.spaceMd),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: tk.warningContainer,
                    borderRadius:
                        BorderRadius.circular(TripKhataTheme.radiusMd),
                    border: Border.all(color: tk.warning),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.backup_outlined,
                        color: tk.onWarningContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          lastBackupAt == null
                              ? 'Back up your trips to a JSON file so your data stays safe.'
                              : 'Last backup was over 7 days ago. Export a fresh backup.',
                          style: textTheme.bodySmall?.copyWith(
                            color: tk.onWarningContainer,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () => context.push('/settings'),
                        child: Text(
                          'Backup',
                          style: textTheme.labelMedium?.copyWith(
                            color: tk.onWarningContainer,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Dismiss reminder',
                        onPressed: () =>
                            setState(() => _bannerDismissed = true),
                        icon: Icon(
                          Icons.close,
                          size: 18,
                          color: tk.onWarningContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              if (bundles.isEmpty) ...[
                const SizedBox(height: TripKhataTheme.spaceLg),
                EmptyState(
                  icon: Icons.luggage_outlined,
                  title: 'No trips yet',
                  description:
                      'Start a shared ledger for your next group getaway and keep every rupee transparent.',
                  actionLabel: 'Create your first trip',
                  actionIcon: Icons.add,
                  onAction: () => context.push('/trips/new'),
                ),
              ] else ...[
                const SizedBox(height: TripKhataTheme.spaceMd),
                // Search + Sort row
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _searchController,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Search trips or destination…',
                          prefixIcon: const Icon(Icons.search, size: 20),
                          suffixIcon: query.isNotEmpty
                              ? IconButton(
                                  tooltip: 'Clear search',
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() {});
                                  },
                                  icon: const Icon(Icons.close, size: 18),
                                )
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(width: TripKhataTheme.spaceSm),
                    PopupMenuButton<_TripSortOption>(
                      tooltip: 'Sort trips',
                      initialValue: _sortOption,
                      onSelected: (v) => setState(() => _sortOption = v),
                      itemBuilder: (_) => [
                        for (final opt in _TripSortOption.values)
                          PopupMenuItem(
                            value: opt,
                            child: Row(
                              children: [
                                if (opt == _sortOption)
                                  Icon(Icons.check,
                                      size: 18, color: scheme.primary)
                                else
                                  const SizedBox(width: 18),
                                const SizedBox(width: 8),
                                Text(opt.label),
                              ],
                            ),
                          ),
                      ],
                      child: Container(
                        constraints: const BoxConstraints(
                          minWidth: TripKhataTheme.tapMin,
                          minHeight: TripKhataTheme.tapMin,
                        ),
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLowest,
                          borderRadius:
                              BorderRadius.circular(TripKhataTheme.radiusMd),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.sort, size: 20, color: scheme.primary),
                            const SizedBox(width: 4),
                            Text('Sort', style: textTheme.labelMedium),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Filter chips
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      SelectableChip(
                        label: 'All (${entries.length})',
                        selected: _statusFilter == null,
                        onTap: () => setState(() => _statusFilter = null),
                      ),
                      const SizedBox(width: 8),
                      for (final status in TripStatus.values) ...[
                        SelectableChip(
                          label:
                              '${status.label} (${entries.where((e) => e.status == status).length})',
                          selected: _statusFilter == status,
                          onTap: () => setState(() => _statusFilter = status),
                        ),
                        const SizedBox(width: 8),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: TripKhataTheme.spaceLg),
                if (filtered.isEmpty)
                  EmptyState(
                    icon: Icons.filter_list_off,
                    title: 'No matching trips',
                    description: 'Try clearing your search or status filter.',
                    actionLabel: 'Show all trips',
                    onAction: () {
                      _searchController.clear();
                      setState(() => _statusFilter = null);
                    },
                  )
                else
                  ..._buildGroupedSections(context, filtered),
              ],
            ],
          );
        },
      ),
    );
  }

  List<Widget> _buildGroupedSections(
    BuildContext context,
    List<_TripListItem> items,
  ) {
    const order = [
      TripStatus.ongoing,
      TripStatus.upcoming,
      TripStatus.completed,
      TripStatus.ended,
    ];

    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 720 ? 2 : 1;
    final widgets = <Widget>[];

    for (final status in order) {
      final group = items.where((e) => e.status == status).toList();
      if (group.isEmpty) continue;

      widgets.add(
        Text(
          status.label,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      );
      widgets.add(const SizedBox(height: 12));

      if (columns == 1) {
        for (final item in group) {
          widgets.add(_TripSummaryCard(item: item));
          widgets.add(const SizedBox(height: 12));
        }
      } else {
        for (var i = 0; i < group.length; i += 2) {
          widgets.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _TripSummaryCard(item: group[i])),
                  const SizedBox(width: TripKhataTheme.spaceMd),
                  Expanded(
                    child: i + 1 < group.length
                        ? _TripSummaryCard(item: group[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          );
          widgets.add(const SizedBox(height: TripKhataTheme.spaceMd));
        }
      }
      widgets.add(const SizedBox(height: 12));
    }

    return widgets;
  }
}

class _TripListItem {
  const _TripListItem({
    required this.bundle,
    required this.status,
    required this.summary,
  });

  final TripBackupBundle bundle;
  final TripStatus status;
  final TripAccountingSummary summary;
}

class _TripSummaryCard extends StatelessWidget {
  const _TripSummaryCard({required this.item});

  final _TripListItem item;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tk = context.tkColors;
    final trip = item.bundle.trip;
    final members = item.bundle.members;

    final owner = members.where((m) => m.isOwner).firstOrNull ?? members.first;
    final ownerBal = item.summary.memberBalances[owner.id];
    final netPaise = ownerBal?.remainingNetPaise ?? 0;

    final subtitleParts = <String>[
      AppDateFormatters.dateRange(trip.startDate, trip.endDate),
      '${members.length} members',
      if (trip.destination != null && trip.destination!.isNotEmpty)
        trip.destination!,
    ];

    return AppCard(
      onTap: () => context.push('/trips/${trip.id}'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(TripKhataTheme.radiusMd),
                ),
                child: Text(
                  trip.emoji,
                  style: textTheme.titleLarge?.copyWith(fontSize: 22),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trip.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.titleLarge,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitleParts.join(' · '),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              TripStatusChip(status: item.status),
            ],
          ),
          const SizedBox(height: TripKhataTheme.spaceMd),
          const Divider(),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Total spent', style: textTheme.bodySmall),
                    const SizedBox(height: 2),
                    AmountText(
                      item.summary.totalSpendPaise,
                      style: textTheme.headlineMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    item.summary.isFullySettled
                        ? 'Status'
                        : netPaise > 0
                            ? 'You get back'
                            : netPaise < 0
                                ? 'You owe'
                                : 'Status',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 2),
                  if (item.summary.isFullySettled &&
                      item.summary.totalSpendPaise > 0)
                    Text(
                      'All settled',
                      style: textTheme.labelMedium?.copyWith(color: tk.success),
                    )
                  else if (netPaise == 0)
                    Text(
                      item.summary.totalSpendPaise == 0
                          ? 'No expenses'
                          : 'Settled',
                      style: textTheme.labelMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  else
                    AmountText(
                      netPaise,
                      showPlusSign: true,
                      semanticBalanceColor: true,
                      style: textTheme.labelLarge,
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

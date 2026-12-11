import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/tripkhata_colors.dart';
import '../../core/theme/tripkhata_theme.dart';
import '../../core/utils/category_visuals.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../domain/backup/backup_models.dart';
import '../../domain/engine/accounting_engine.dart';
import '../../domain/models/accounting_models.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/trip_models.dart';
import '../../state/app_providers.dart';
import '../expenses/add_edit_expense_sheet.dart';

class TripDashboardScreen extends ConsumerStatefulWidget {
  const TripDashboardScreen({super.key, required this.tripId});

  final String tripId;

  @override
  ConsumerState<TripDashboardScreen> createState() =>
      _TripDashboardScreenState();
}

class _TripDashboardScreenState extends ConsumerState<TripDashboardScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  int _selectedDayIndex = 0;
  final _searchController = TextEditingController();
  String? _filterMemberId;
  ExpenseCategory? _filterCategory;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _openAddExpense(TripBackupBundle bundle) {
    final days = bundle.trip.allDays;
    final idx = _selectedDayIndex.clamp(0, days.length - 1);
    showAddEditExpenseModal(
      context: context,
      trip: bundle.trip,
      members: bundle.members,
      initialDate: days[idx],
    );
  }

  Future<void> _deleteTrip(TripModel trip) async {
    final confirmed = await showAppConfirmDialog(
      context: context,
      title: 'Delete ${trip.name}?',
      message:
          'This permanently deletes the trip, its members, expenses, and settlements on this device.',
      confirmLabel: 'Delete trip',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    await ref.read(tripRepositoryProvider).deleteTrip(trip.id);
    if (mounted) context.go('/trips');
  }

  Future<void> _openExpenseDetail(
    TripBackupBundle bundle,
    ExpenseModel expense,
  ) async {
    final memberMap = {for (final m in bundle.members) m.id: m};
    final isEnded = bundle.trip.isEnded;

    await showAppResponsiveModal<void>(
      context: context,
      builder: (modalCtx) {
        final scheme = Theme.of(modalCtx).colorScheme;
        final textTheme = Theme.of(modalCtx).textTheme;
        final tk = modalCtx.tkColors;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          expense.category.label.toUpperCase(),
                          style: textTheme.labelMedium?.copyWith(
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          expense.description,
                          style: textTheme.headlineMedium,
                        ),
                      ],
                    ),
                  ),
                  AppIconButton(
                    icon: Icons.close,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(modalCtx).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(TripKhataTheme.radiusMd),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Total amount',
                      style: textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    AmountText(
                      expense.amountPaise,
                      style: textTheme.headlineMedium,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              Text(
                '${AppDateFormatters.fullDay(expense.date)} · ${expense.paymentMode.label} · ${expense.splitType.label} split',
                style: textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (expense.note != null && expense.note!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  'Note: ${expense.note}',
                  style: textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 14),
              Text('Paid by', style: textTheme.labelLarge),
              const SizedBox(height: 6),
              for (final p in expense.payers)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          memberMap[p.memberId]?.name ?? 'Member',
                          style: textTheme.bodyMedium,
                        ),
                      ),
                      AmountText(p.amountPaise, style: textTheme.labelMedium),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              Text('Split shares', style: textTheme.labelLarge),
              const SizedBox(height: 6),
              for (final s in expense.splits)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          memberMap[s.memberId]?.name ?? 'Member',
                          style: textTheme.bodyMedium,
                        ),
                      ),
                      AmountText(s.amountPaise, style: textTheme.labelMedium),
                    ],
                  ),
                ),
              if (expense.receiptPath != null &&
                  File(expense.receiptPath!).existsSync()) ...[
                const SizedBox(height: 14),
                Text('Receipt photo', style: textTheme.labelLarge),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(TripKhataTheme.radiusMd),
                  child: Image.file(
                    File(expense.receiptPath!),
                    height: 160,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                'Created ${AppDateFormatters.timestamp(expense.createdAt)} · Updated ${AppDateFormatters.timestamp(expense.updatedAt)}',
                style: tk.monoTextStyle.copyWith(fontSize: 11),
              ),
              if (!isEnded) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    Expanded(
                      child: AppButton(
                        label: 'Edit',
                        icon: Icons.edit_outlined,
                        variant: AppButtonVariant.secondary,
                        onPressed: () async {
                          Navigator.of(modalCtx).pop();
                          await showAddEditExpenseModal(
                            context: context,
                            trip: bundle.trip,
                            members: bundle.members,
                            initialDate: expense.date,
                            existingExpense: expense,
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppButton(
                        label: 'Delete',
                        icon: Icons.delete_outline,
                        variant: AppButtonVariant.destructive,
                        onPressed: () async {
                          final ok = await showAppConfirmDialog(
                            context: modalCtx,
                            title: 'Delete expense?',
                            message:
                                'Delete "${expense.description}"? Balances will recalculate for all ${bundle.members.length} members.',
                            confirmLabel: 'Confirm delete',
                            isDestructive: true,
                          );
                          if (!ok) return;
                          final deleted = await ref
                              .read(tripRepositoryProvider)
                              .deleteExpense(
                                tripId: bundle.trip.id,
                                expenseId: expense.id,
                              );
                          if (modalCtx.mounted) Navigator.of(modalCtx).pop();
                          if (deleted != null && mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content:
                                    Text('Deleted "${deleted.description}"'),
                                action: SnackBarAction(
                                  label: 'UNDO',
                                  onPressed: () {
                                    ref
                                        .read(tripRepositoryProvider)
                                        .saveExpense(deleted);
                                  },
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bundleAsync = ref.watch(tripBundleProvider(widget.tripId));

    return bundleAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Trip')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: LoadingState(itemCount: 3),
        ),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Trip')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: ErrorState(
            message: err.toString(),
            onRetry: () => ref.invalidate(tripBundleProvider(widget.tripId)),
          ),
        ),
      ),
      data: (bundle) {
        if (bundle == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Trip')),
            body: EmptyState(
              icon: Icons.luggage_outlined,
              title: 'Trip not found',
              description: 'This trip may have been deleted.',
              actionLabel: 'Back to My Trips',
              onAction: () => context.go('/trips'),
            ),
          );
        }

        final trip = bundle.trip;
        final members = bundle.members;
        final summary = AccountingEngine.computeSummary(
          trip: trip,
          members: members,
          expenses: bundle.expenses,
          settlements: bundle.settlements,
        );
        final days = trip.allDays;
        if (_selectedDayIndex >= days.length) {
          _selectedDayIndex = 0;
        }

        return AppShell(
          leading: AppIconButton(
            icon: Icons.arrow_back,
            tooltip: 'Back to My Trips',
            onPressed: () => context.go('/trips'),
          ),
          title: Text('${trip.emoji} ${trip.name}', style: textTheme.titleLarge),
          subtitle: Text(
            '${AppDateFormatters.dateRange(trip.startDate, trip.endDate)} · ${members.length} members',
            style: textTheme.bodySmall,
          ),
          selectedNavIndex: 1,
          destinations: [
            AppNavDestination(
              label: 'Trips',
              icon: Icons.luggage_outlined,
              selectedIcon: Icons.luggage,
              onTap: () => context.go('/trips'),
            ),
            AppNavDestination(
              label: 'Expenses',
              icon: Icons.receipt_long_outlined,
              selectedIcon: Icons.receipt_long,
              onTap: () {},
            ),
            AppNavDestination(
              label: 'Settle',
              icon: Icons.handshake_outlined,
              selectedIcon: Icons.handshake,
              onTap: () => context.go('/trips/${trip.id}/settle'),
            ),
            AppNavDestination(
              label: 'Report',
              icon: Icons.description_outlined,
              selectedIcon: Icons.description,
              onTap: () => context.go('/trips/${trip.id}/report'),
            ),
          ],
          actions: [
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                minimumSize: const Size(44, 44),
              ),
              onPressed: () => context.go('/trips/${trip.id}/settle'),
              child: const Text('Settle up'),
            ),
            PopupMenuButton<String>(
              tooltip: 'Trip options',
              onSelected: (value) {
                if (value == 'edit') {
                  context.push('/trips/${trip.id}/edit');
                } else if (value == 'members') {
                  context.push('/trips/${trip.id}/members');
                } else if (value == 'delete') {
                  _deleteTrip(trip);
                }
              },
              itemBuilder: (_) => [
                if (!trip.isEnded)
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit trip details'),
                  ),
                const PopupMenuItem(
                  value: 'members',
                  child: Text('Manage members'),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete trip'),
                ),
              ],
            ),
          ],
          floatingActionButton: trip.isEnded
              ? null
              : FloatingActionButton.extended(
                  onPressed: () => _openAddExpense(bundle),
                  icon: const Icon(Icons.add),
                  label: const Text('Add Expense'),
                ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  TripKhataTheme.spaceMd,
                  TripKhataTheme.spaceMd,
                  TripKhataTheme.spaceMd,
                  0,
                ),
                child: Column(
                  children: [
                    if (trip.isEnded) ...[
                      const ErrorState(
                        message:
                            'Trip ended · Ledger is permanently read-only.',
                        inline: true,
                      ),
                      const SizedBox(height: 12),
                    ],
                    _DashboardSummaryCard(
                      bundle: bundle,
                      summary: summary,
                    ),
                    const SizedBox(height: TripKhataTheme.spaceMd),
                    // Segmented Tabs: Days | Members | Balances
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(
                          TripKhataTheme.radiusMd,
                        ),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        labelPadding:
                            const EdgeInsets.symmetric(horizontal: 4),
                        indicator: BoxDecoration(
                          color: scheme.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(
                            TripKhataTheme.radiusDefault,
                          ),
                          boxShadow: scheme.brightness == Brightness.light
                              ? [
                                  BoxShadow(
                                    color:
                                        scheme.shadow.withValues(alpha: 0.05),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ]
                              : null,
                        ),
                        tabs: const [
                          Tab(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Days'),
                            ),
                          ),
                          Tab(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Members'),
                            ),
                          ),
                          Tab(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text('Balances'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildDaysTab(context, bundle, summary, days),
                    _buildMembersTab(context, bundle, summary),
                    _buildBalancesTab(context, bundle, summary),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDaysTab(
    BuildContext context,
    TripBackupBundle bundle,
    TripAccountingSummary summary,
    List<DateTime> days,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tk = context.tkColors;

    final selectedDate = days[_selectedDayIndex];
    final memberMap = {for (final m in bundle.members) m.id: m};
    final query = _searchController.text.trim().toLowerCase();

    final dayExpenses = bundle.expenses.where((e) {
      if (normalizeCalendarDate(e.date) != selectedDate) return false;
      if (query.isNotEmpty && !e.description.toLowerCase().contains(query)) {
        return false;
      }
      if (_filterCategory != null && e.category != _filterCategory) {
        return false;
      }
      if (_filterMemberId != null) {
        final involved = e.payers.any((p) => p.memberId == _filterMemberId) ||
            e.splits.any((s) => s.memberId == _filterMemberId);
        if (!involved) return false;
      }
      return true;
    }).toList();

    final dayTotalPaise =
        dayExpenses.fold<int>(0, (sum, e) => sum + e.amountPaise);
    final hasAnyFilters =
        query.isNotEmpty || _filterCategory != null || _filterMemberId != null;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        TripKhataTheme.spaceMd,
        0,
        TripKhataTheme.spaceMd,
        96,
      ),
      children: [
        // Horizontal scrollable Day Selector
        SizedBox(
          height: 62,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: days.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, idx) {
              final dayDate = days[idx];
              final isSelected = idx == _selectedDayIndex;
              final hasExpenses =
                  (summary.insights.dailyTotalsPaise[dayDate] ?? 0) > 0;

              return Material(
                color: isSelected
                    ? scheme.primary
                    : scheme.surfaceContainerLowest,
                borderRadius: BorderRadius.circular(TripKhataTheme.radiusMd),
                child: InkWell(
                  onTap: () => setState(() => _selectedDayIndex = idx),
                  borderRadius:
                      BorderRadius.circular(TripKhataTheme.radiusMd),
                  child: Container(
                    constraints: const BoxConstraints(
                      minWidth: 80,
                      minHeight: TripKhataTheme.tapMin,
                    ),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      borderRadius:
                          BorderRadius.circular(TripKhataTheme.radiusMd),
                      border: Border.all(
                        color: isSelected
                            ? scheme.primary
                            : scheme.outlineVariant,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          'Day ${idx + 1}',
                          style: textTheme.labelMedium?.copyWith(
                            color: isSelected
                                ? scheme.onPrimary
                                : scheme.onSurface,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              AppDateFormatters.shortDay(dayDate),
                              style: textTheme.bodySmall?.copyWith(
                                color: isSelected
                                    ? scheme.onPrimary.withValues(alpha: 0.9)
                                    : scheme.onSurfaceVariant,
                              ),
                            ),
                            if (hasExpenses) ...[
                              const SizedBox(width: 4),
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  color: tk.brandAmber,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 12),
        // Search & Filter by member or category
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _searchController,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Search Day ${_selectedDayIndex + 1} expenses…',
                  prefixIcon: const Icon(Icons.search, size: 18),
                  isDense: true,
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
            const SizedBox(width: 8),
            PopupMenuButton<String?>(
              tooltip: 'Filter by member',
              onSelected: (v) => setState(() => _filterMemberId = v),
              itemBuilder: (_) => [
                const PopupMenuItem(value: null, child: Text('All members')),
                for (final m in bundle.members)
                  PopupMenuItem(value: m.id, child: Text(m.name)),
              ],
              child: Container(
                constraints: const BoxConstraints(
                  minWidth: TripKhataTheme.tapMin,
                  minHeight: TripKhataTheme.tapMin,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: _filterMemberId != null
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerLowest,
                  borderRadius:
                      BorderRadius.circular(TripKhataTheme.radiusMd),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Icon(
                  Icons.person_outline,
                  size: 20,
                  color: _filterMemberId != null
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(width: 6),
            PopupMenuButton<ExpenseCategory?>(
              tooltip: 'Filter by category',
              onSelected: (v) => setState(() => _filterCategory = v),
              itemBuilder: (_) => [
                const PopupMenuItem(value: null, child: Text('All categories')),
                for (final c in ExpenseCategory.values)
                  PopupMenuItem(value: c, child: Text(c.label)),
              ],
              child: Container(
                constraints: const BoxConstraints(
                  minWidth: TripKhataTheme.tapMin,
                  minHeight: TripKhataTheme.tapMin,
                ),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: _filterCategory != null
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerLowest,
                  borderRadius:
                      BorderRadius.circular(TripKhataTheme.radiusMd),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Icon(
                  Icons.category_outlined,
                  size: 20,
                  color: _filterCategory != null
                      ? scheme.onPrimaryContainer
                      : scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
        if (hasAnyFilters) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              if (_filterMemberId != null)
                InputChip(
                  label: Text(
                    'Member: ${memberMap[_filterMemberId]?.name ?? ''}',
                  ),
                  onDeleted: () => setState(() => _filterMemberId = null),
                ),
              if (_filterCategory != null)
                InputChip(
                  label: Text('Category: ${_filterCategory!.label}'),
                  onDeleted: () => setState(() => _filterCategory = null),
                ),
            ],
          ),
        ],
        const SizedBox(height: 12),
        if (dayExpenses.isEmpty)
          EmptyState(
            icon: Icons.event_available_outlined,
            title: hasAnyFilters
                ? 'No matching expenses'
                : 'No shared expenses on this day',
            description: hasAnyFilters
                ? 'Try clearing your search or filters.'
                : 'Nothing was logged for the group on Day ${_selectedDayIndex + 1} (${AppDateFormatters.shortDay(selectedDate)}).',
            actionLabel: hasAnyFilters
                ? 'Clear filters'
                : (bundle.trip.isEnded ? null : 'Add expense'),
            actionIcon: hasAnyFilters ? Icons.filter_alt_off : Icons.add,
            onAction: hasAnyFilters
                ? () {
                    _searchController.clear();
                    setState(() {
                      _filterMemberId = null;
                      _filterCategory = null;
                    });
                  }
                : (bundle.trip.isEnded ? null : () => _openAddExpense(bundle)),
          )
        else ...[
          for (final exp in dayExpenses) ...[
            _ExpenseListCard(
              expense: exp,
              memberMap: memberMap,
              onTap: () => _openExpenseDetail(bundle, exp),
            ),
            const SizedBox(height: 10),
          ],
          // Day Total Footer
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(TripKhataTheme.radiusMd),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Day ${_selectedDayIndex + 1} total',
                  style: textTheme.labelLarge,
                ),
                AmountText(
                  dayTotalPaise,
                  style: textTheme.headlineSmall,
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildMembersTab(
    BuildContext context,
    TripBackupBundle bundle,
    TripAccountingSummary summary,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        TripKhataTheme.spaceMd,
        0,
        TripKhataTheme.spaceMd,
        96,
      ),
      children: [
        AppCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < bundle.members.length; i++) ...[
                if (i > 0) const Divider(),
                Builder(
                  builder: (context) {
                    final m = bundle.members[i];
                    final bal = summary.memberBalances[m.id];
                    final paid = bal?.totalPaidPaise ?? 0;
                    final share = bal?.totalSharePaise ?? 0;
                    final net = bal?.remainingNetPaise ?? 0;

                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          MemberAvatar(
                            name: m.name,
                            colorIndex: m.avatarColorIndex,
                            isOwner: m.isOwner,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${m.name}${m.isOwner ? ' (You)' : m.isGuest ? ' (Guest)' : ''}',
                                  style: textTheme.titleMedium,
                                ),
                                const SizedBox(height: 2),
                                Wrap(
                                  spacing: 6,
                                  children: [
                                    Text(
                                      'Paid ',
                                      style: textTheme.bodySmall,
                                    ),
                                    AmountText(
                                      paid,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                    Text('· Share ', style: textTheme.bodySmall),
                                    AmountText(
                                      share,
                                      style: textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          AmountText(
                            net,
                            showPlusSign: true,
                            semanticBalanceColor: true,
                            style: textTheme.labelLarge,
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 12),
        AppButton(
          label: 'Manage members',
          icon: Icons.group_outlined,
          variant: AppButtonVariant.secondary,
          expanded: true,
          onPressed: () => context.push('/trips/${bundle.trip.id}/members'),
        ),
      ],
    );
  }

  Widget _buildBalancesTab(
    BuildContext context,
    TripBackupBundle bundle,
    TripAccountingSummary summary,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final memberMap = {for (final m in bundle.members) m.id: m};

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        TripKhataTheme.spaceMd,
        0,
        TripKhataTheme.spaceMd,
        96,
      ),
      children: [
        if (summary.suggestedTransfers.isEmpty)
          EmptyState(
            icon: Icons.check_circle_outline,
            title: summary.totalSpendPaise == 0
                ? 'No balances yet'
                : 'All balances settled',
            description: summary.totalSpendPaise == 0
                ? 'Add shared expenses to see who owes whom.'
                : 'Every rupee has been settled across the group.',
            actionLabel: 'View Final Report',
            onAction: () => context.go('/trips/${bundle.trip.id}/report'),
          )
        else ...[
          for (final t in summary.suggestedTransfers) ...[
            Builder(
              builder: (context) {
                final from = memberMap[t.fromMemberId];
                final to = memberMap[t.toMemberId];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    child: Row(
                      children: [
                        MemberAvatar(
                          name: from?.name ?? '?',
                          colorIndex: from?.avatarColorIndex ?? 0,
                          size: 36,
                          isOwner: from?.isOwner ?? false,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text.rich(
                            TextSpan(
                              style: textTheme.bodyMedium,
                              children: [
                                TextSpan(
                                  text: from?.name ?? 'Member',
                                  style: textTheme.titleMedium,
                                ),
                                const TextSpan(text: ' owes '),
                                TextSpan(
                                  text: to?.name ?? 'Member',
                                  style: textTheme.titleMedium,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        AmountText(
                          t.amountPaise,
                          style: textTheme.titleLarge,
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
          const SizedBox(height: 8),
          AppButton(
            label: 'Go to Settle Up',
            icon: Icons.handshake_outlined,
            expanded: true,
            onPressed: () => context.go('/trips/${bundle.trip.id}/settle'),
          ),
        ],
      ],
    );
  }
}

class _DashboardSummaryCard extends StatelessWidget {
  const _DashboardSummaryCard({
    required this.bundle,
    required this.summary,
  });

  final TripBackupBundle bundle;
  final TripAccountingSummary summary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tk = context.tkColors;

    final owner = bundle.members.where((m) => m.isOwner).firstOrNull ??
        bundle.members.first;
    final ownerNet = summary.memberBalances[owner.id]?.remainingNetPaise ?? 0;

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Total Spend', maxLines: 2, style: textTheme.bodySmall),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: AmountText(
                      summary.totalSpendPaise,
                      style: textTheme.headlineSmall,
                    ),
                  ),
                ],
              ),
            ),
            VerticalDivider(width: 14, color: scheme.outlineVariant),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Per-person avg',
                    maxLines: 2,
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: AmountText(
                      summary.groupAveragePaise,
                      style: textTheme.headlineSmall,
                    ),
                  ),
                ],
              ),
            ),
            VerticalDivider(width: 14, color: scheme.outlineVariant),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your net', maxLines: 2, style: textTheme.bodySmall),
                  const SizedBox(height: 4),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: AmountText(
                      ownerNet,
                      showPlusSign: true,
                      semanticBalanceColor: true,
                      style: textTheme.headlineSmall,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    ownerNet > 0
                        ? 'You get back'
                        : ownerNet < 0
                            ? 'You owe'
                            : 'Settled',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall?.copyWith(
                      color: ownerNet > 0
                          ? tk.success
                          : ownerNet < 0
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExpenseListCard extends StatelessWidget {
  const _ExpenseListCard({
    required this.expense,
    required this.memberMap,
    required this.onTap,
  });

  final ExpenseModel expense;
  final Map<String, MemberModel> memberMap;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final firstPayer = memberMap[expense.payers.first.memberId];
    final payerLabel = expense.payers.length == 1
        ? 'Paid by ${firstPayer?.name ?? 'Member'}'
        : 'Paid by ${expense.payers.length} people';

    return AppCard(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(TripKhataTheme.radiusMd),
            ),
            child: Icon(
              CategoryVisuals.iconForCategory(expense.category),
              size: 22,
              color: scheme.primary,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        expense.description,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    AmountText(
                      expense.amountPaise,
                      style: textTheme.titleLarge,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (firstPayer != null)
                      MemberAvatar(
                        name: firstPayer.name,
                        colorIndex: firstPayer.avatarColorIndex,
                        size: 18,
                        isOwner: firstPayer.isOwner,
                      ),
                    Text(payerLabel, style: textTheme.bodySmall),
                    Text('·', style: textTheme.bodySmall),
                    Text(
                      'Split among ${expense.splits.length}',
                      style: textTheme.bodySmall,
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(
                          TripKhataTheme.radiusFull,
                        ),
                      ),
                      child: Text(
                        expense.paymentMode.label,
                        style: textTheme.labelSmall,
                      ),
                    ),
                    Text(
                      AppDateFormatters.timeOnly(expense.createdAt),
                      style: textTheme.bodySmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

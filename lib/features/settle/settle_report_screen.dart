import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:printing/printing.dart';

import '../../core/services/backup_service.dart';
import '../../core/services/csv_export_service.dart';
import '../../core/services/pdf_export_service.dart';
import '../../core/theme/tripkhata_colors.dart';
import '../../core/theme/tripkhata_theme.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../domain/backup/backup_models.dart';
import '../../domain/engine/accounting_engine.dart';
import '../../domain/engine/inr_formatter.dart';
import '../../domain/models/accounting_models.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/trip_models.dart';
import '../../state/app_providers.dart';

class SettleReportScreen extends ConsumerStatefulWidget {
  const SettleReportScreen({
    super.key,
    required this.tripId,
    this.initialTabIndex = 0,
  });

  final String tripId;
  final int initialTabIndex;

  @override
  ConsumerState<SettleReportScreen> createState() => _SettleReportScreenState();
}

class _SettleReportScreenState extends ConsumerState<SettleReportScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final Set<String> _inFlightKeys = {};
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTabIndex.clamp(0, 1),
    );
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void didUpdateWidget(covariant SettleReportScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialTabIndex != oldWidget.initialTabIndex) {
      _tabController.animateTo(widget.initialTabIndex.clamp(0, 1));
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _markPaid({
    required TripBackupBundle bundle,
    required SuggestedTransfer transfer,
    required int amountPaise,
    required String fromName,
    required String toName,
  }) async {
    final key =
        '${transfer.fromMemberId}->${transfer.toMemberId}->${transfer.amountPaise}';
    if (_inFlightKeys.contains(key)) return;

    setState(() => _inFlightKeys.add(key));
    try {
      await ref.read(tripRepositoryProvider).recordSettlement(
            tripId: bundle.trip.id,
            fromMemberId: transfer.fromMemberId,
            toMemberId: transfer.toMemberId,
            amountPaise: amountPaise,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Recorded ${InrFormatter.format(amountPaise)} ($fromName → $toName)',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Bad state: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _inFlightKeys.remove(key));
      }
    }
  }

  Future<void> _promptPartialPayment({
    required TripBackupBundle bundle,
    required SuggestedTransfer transfer,
    required String fromName,
    required String toName,
  }) async {
    final controller = TextEditingController(
      text: InrFormatter.formatForInput(transfer.amountPaise),
    );
    String? errorText;

    final amountPaise = await showDialog<int>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Record partial payment'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$fromName pays $toName (up to ${InrFormatter.format(transfer.amountPaise)})',
              ),
              const SizedBox(height: 12),
              AppTextField(
                label: 'Amount paid (₹)',
                controller: controller,
                prefixText: '₹ ',
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                ],
                errorText: errorText,
              ),
            ],
          ),
          actions: [
            AppButton(
              label: 'Cancel',
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            AppButton(
              label: 'Record',
              onPressed: () {
                final parsed = InrFormatter.parseToPaise(controller.text);
                if (parsed == null || parsed <= 0) {
                  setDialogState(
                    () => errorText = 'Enter an amount greater than ₹0.',
                  );
                  return;
                }
                if (parsed > transfer.amountPaise) {
                  setDialogState(
                    () => errorText =
                        'Cannot exceed ${InrFormatter.format(transfer.amountPaise)}.',
                  );
                  return;
                }
                Navigator.of(ctx).pop(parsed);
              },
            ),
          ],
        ),
      ),
    );

    controller.dispose();
    if (amountPaise != null && mounted) {
      await _markPaid(
        bundle: bundle,
        transfer: transfer,
        amountPaise: amountPaise,
        fromName: fromName,
        toName: toName,
      );
    }
  }

  Future<void> _confirmEndTrip(
    TripBackupBundle bundle,
    TripAccountingSummary summary,
  ) async {
    final pendingCount = summary.suggestedTransfers.length;
    final warningText = pendingCount > 0
        ? 'Warning: $pendingCount settlement ${pendingCount == 1 ? 'transfer is' : 'transfers are'} still unpaid (${InrFormatter.format(summary.totalPendingTransferPaise)}).\n\nEnding "${bundle.trip.name}" permanently locks all expenses, members, and settlements as read-only.'
        : 'Ending "${bundle.trip.name}" permanently locks the ledger as read-only. You can still export PDF, CSV, and JSON backups.';

    final ok = await showAppConfirmDialog(
      context: context,
      title: 'End ${bundle.trip.name}?',
      message: warningText,
      confirmLabel: 'End Trip',
      isDestructive: pendingCount > 0,
    );
    if (!ok || !mounted) return;
    await ref.read(tripRepositoryProvider).endTrip(bundle.trip.id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Trip ended · Ledger is now read-only')),
      );
    }
  }

  Future<void> _previewPdf(
    TripBackupBundle bundle,
    TripAccountingSummary summary,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => Scaffold(
          appBar: AppBar(title: Text('${bundle.trip.name} PDF')),
          body: PdfPreview(
            build: (_) => PdfExportService.buildTripReportPdf(
              bundle: bundle,
              summary: summary,
            ),
            pdfFileName: PdfExportService.safeFileName(bundle.trip.name, 'pdf'),
            canChangeOrientation: false,
            canDebug: false,
          ),
        ),
      ),
    );
  }

  Future<void> _savePdf(
    TripBackupBundle bundle,
    TripAccountingSummary summary,
  ) async {
    setState(() => _exporting = true);
    try {
      final bytes = await PdfExportService.buildTripReportPdf(
        bundle: bundle,
        summary: summary,
      );
      final path = await PdfExportService.savePdfBytes(
        bytes: bytes,
        fileName: PdfExportService.safeFileName(bundle.trip.name, 'pdf'),
      );
      if (mounted && path != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('PDF report saved')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF save failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _sharePdf(
    TripBackupBundle bundle,
    TripAccountingSummary summary,
  ) async {
    setState(() => _exporting = true);
    try {
      final bytes = await PdfExportService.buildTripReportPdf(
        bundle: bundle,
        summary: summary,
      );
      await PdfExportService.sharePdfBytes(
        bytes: bytes,
        fileName: PdfExportService.safeFileName(bundle.trip.name, 'pdf'),
        tripName: bundle.trip.name,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('PDF share failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportCsv(TripBackupBundle bundle) async {
    setState(() => _exporting = true);
    try {
      await CsvExportService.shareCsv(bundle: bundle);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('CSV export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportBackup() async {
    setState(() => _exporting = true);
    try {
      await BackupService.shareBackup(ref.read(tripRepositoryProvider));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Backup exported')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup export failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final bundleAsync = ref.watch(tripBundleProvider(widget.tripId));

    return bundleAsync.when(
      loading: () => Scaffold(
        appBar: AppBar(title: const Text('Settle & Report')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: LoadingState(itemCount: 3),
        ),
      ),
      error: (err, _) => Scaffold(
        appBar: AppBar(title: const Text('Settle & Report')),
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
            appBar: AppBar(title: const Text('Settle & Report')),
            body: EmptyState(
              icon: Icons.handshake_outlined,
              title: 'Trip not found',
              description: 'This trip may have been deleted.',
              actionLabel: 'Back to My Trips',
              onAction: () => context.go('/trips'),
            ),
          );
        }

        final trip = bundle.trip;
        final summary = AccountingEngine.computeSummary(
          trip: trip,
          members: bundle.members,
          expenses: bundle.expenses,
          settlements: bundle.settlements,
        );

        final currentNavIdx = _tabController.index == 0 ? 2 : 3;

        return AppShell(
          leading: AppIconButton(
            icon: Icons.arrow_back,
            tooltip: 'Back to Trip Dashboard',
            onPressed: () => context.go('/trips/${trip.id}'),
          ),
          title: Text('${trip.emoji} ${trip.name}', style: textTheme.titleLarge),
          subtitle: Text(
            'Settle Up & Final Report',
            style: textTheme.bodySmall,
          ),
          selectedNavIndex: currentNavIdx,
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
              onTap: () => context.go('/trips/${trip.id}'),
            ),
            AppNavDestination(
              label: 'Settle',
              icon: Icons.handshake_outlined,
              selectedIcon: Icons.handshake,
              onTap: () => _tabController.animateTo(0),
            ),
            AppNavDestination(
              label: 'Report',
              icon: Icons.description_outlined,
              selectedIcon: Icons.description,
              onTap: () => _tabController.animateTo(1),
            ),
          ],
          actions: [
            if (!trip.isEnded)
              TextButton.icon(
                onPressed: () => _confirmEndTrip(bundle, summary),
                icon: const Icon(Icons.lock_outline, size: 16),
                label: const Text('End Trip'),
              )
            else
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TripStatusChip(status: TripStatus.ended),
              ),
          ],
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  TripKhataTheme.spaceMd,
                  TripKhataTheme.spaceMd,
                  TripKhataTheme.spaceMd,
                  0,
                ),
                child: Container(
                  constraints: const BoxConstraints(maxWidth: 420),
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius:
                        BorderRadius.circular(TripKhataTheme.radiusMd),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: TabBar(
                    controller: _tabController,
                    indicator: BoxDecoration(
                      color: scheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(
                        TripKhataTheme.radiusDefault,
                      ),
                    ),
                    tabs: const [
                      Tab(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.handshake_outlined, size: 18),
                              SizedBox(width: 6),
                              Text('Settle Up'),
                            ],
                          ),
                        ),
                      ),
                      Tab(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.description_outlined, size: 18),
                              SizedBox(width: 6),
                              Text('Final Report'),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Expanded(
                child: TabBarView(
                  controller: _tabController,
                  children: [
                    _buildSettleTab(context, bundle, summary),
                    _buildReportTab(context, bundle, summary),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSettleTab(
    BuildContext context,
    TripBackupBundle bundle,
    TripAccountingSummary summary,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final memberMap = {for (final m in bundle.members) m.id: m};

    final settledAmt = summary.totalSettledTransferPaise;
    final pendingAmt = summary.totalPendingTransferPaise;
    final totalTransferVolume = settledAmt + pendingAmt;
    final progress = totalTransferVolume == 0
        ? (summary.totalSpendPaise > 0 ? 1.0 : 0.0)
        : (settledAmt / totalTransferVolume).clamp(0.0, 1.0);
    final pct = (progress * 100).round();

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        TripKhataTheme.spaceMd,
        0,
        TripKhataTheme.spaceMd,
        32,
      ),
      children: [
        if (bundle.trip.isEnded) ...[
          const ErrorState(
            message: 'Trip ended · Settlements and expenses are locked read-only.',
            inline: true,
          ),
          const SizedBox(height: 12),
        ],
        // Progress Card
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      'Settlement progress',
                      style: textTheme.titleLarge,
                    ),
                  ),
                  Text(
                    '$pct% settled',
                    style: textTheme.labelMedium?.copyWith(
                      color: scheme.primary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(TripKhataTheme.radiusFull),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 10,
                  backgroundColor: scheme.surfaceContainerLow,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '${InrFormatter.format(settledAmt)} settled · ${InrFormatter.format(pendingAmt)} pending (${summary.suggestedTransfers.length} remaining transfers)',
                style: textTheme.bodySmall?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        Text('Minimal transfers', style: textTheme.headlineSmall),
        const SizedBox(height: 10),
        if (summary.suggestedTransfers.isEmpty)
          EmptyState(
            icon: Icons.check_circle_outline,
            title: summary.totalSpendPaise == 0
                ? 'Nothing to settle yet'
                : 'Everyone is settled up',
            description: summary.totalSpendPaise == 0
                ? 'Add shared expenses first to calculate minimal settlements.'
                : 'All member balances are ₹0. Ready to export your final report.',
          )
        else
          for (final t in summary.suggestedTransfers) ...[
            Builder(
              builder: (context) {
                final from = memberMap[t.fromMemberId];
                final to = memberMap[t.toMemberId];
                final fromName = from?.name ?? 'Member';
                final toName = to?.name ?? 'Member';
                final key =
                    '${t.fromMemberId}->${t.toMemberId}->${t.amountPaise}';
                final busy = _inFlightKeys.contains(key);

                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            MemberAvatar(
                              name: fromName,
                              colorIndex: from?.avatarColorIndex ?? 0,
                              isOwner: from?.isOwner ?? false,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '$fromName pays $toName',
                                    style: textTheme.titleMedium,
                                  ),
                                  Text(
                                    'Direct UPI or cash transfer',
                                    style: textTheme.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),
                            AmountText(
                              t.amountPaise,
                              style: textTheme.headlineSmall,
                            ),
                          ],
                        ),
                        if (!bundle.trip.isEnded) ...[
                          const SizedBox(height: 12),
                          Align(
                            alignment: Alignment.centerRight,
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              alignment: WrapAlignment.end,
                              children: [
                                AppButton(
                                  label: 'Partial',
                                  variant: AppButtonVariant.secondary,
                                  onPressed: busy
                                      ? null
                                      : () => _promptPartialPayment(
                                            bundle: bundle,
                                            transfer: t,
                                            fromName: fromName,
                                            toName: toName,
                                          ),
                                ),
                                AppButton(
                                  label: 'Mark as paid',
                                  isLoading: busy,
                                  onPressed: busy
                                      ? null
                                      : () => _markPaid(
                                            bundle: bundle,
                                            transfer: t,
                                            amountPaise: t.amountPaise,
                                            fromName: fromName,
                                            toName: toName,
                                          ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        if (bundle.settlements.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text('Recorded payments', style: textTheme.headlineSmall),
          const SizedBox(height: 10),
          for (final s in bundle.settlements) ...[
            Builder(
              builder: (context) {
                final from = memberMap[s.fromMemberId];
                final to = memberMap[s.toMemberId];
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AppCard(
                    variant: AppCardVariant.tonal,
                    child: Row(
                      children: [
                        MemberAvatar(
                          name: from?.name ?? '?',
                          colorIndex: from?.avatarColorIndex ?? 0,
                          isOwner: from?.isOwner ?? false,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${from?.name ?? 'Member'} paid ${to?.name ?? 'Member'}',
                                style: textTheme.titleMedium,
                              ),
                              Text(
                                s.paidAt != null
                                    ? 'Marked settled on ${AppDateFormatters.shortDay(s.paidAt!)}'
                                    : 'Marked settled',
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            AmountText(
                              s.amountPaise,
                              style: textTheme.titleLarge,
                            ),
                            const SizedBox(height: 4),
                            const SettlementStatusChip(isSettled: true),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ],
        ],
        if (!bundle.trip.isEnded) ...[
          const SizedBox(height: 16),
          AppCard(
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              runSpacing: 12,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Ready to close this trip?',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Lock all expenses and settlements into a permanent read-only TripKhata record.',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                AppButton(
                  label: 'End Trip',
                  icon: Icons.lock_outline,
                  variant: AppButtonVariant.tonal,
                  onPressed: () => _confirmEndTrip(bundle, summary),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildReportTab(
    BuildContext context,
    TripBackupBundle bundle,
    TripAccountingSummary summary,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tk = context.tkColors;
    final memberMap = {for (final m in bundle.members) m.id: m};
    final insights = summary.insights;

    final categoryEntries = insights.categoryTotalsPaise.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        TripKhataTheme.spaceMd,
        0,
        TripKhataTheme.spaceMd,
        32,
      ),
      children: [
        // Export Action Bar
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AppButton(
              label: 'Preview PDF',
              icon: Icons.picture_as_pdf_outlined,
              isLoading: _exporting,
              onPressed: () => _previewPdf(bundle, summary),
            ),
            AppButton(
              label: 'Save PDF',
              icon: Icons.download_outlined,
              variant: AppButtonVariant.secondary,
              onPressed: _exporting ? null : () => _savePdf(bundle, summary),
            ),
            AppButton(
              label: 'Share PDF',
              icon: Icons.share_outlined,
              variant: AppButtonVariant.secondary,
              onPressed: _exporting ? null : () => _sharePdf(bundle, summary),
            ),
            AppButton(
              label: 'Export CSV',
              icon: Icons.table_chart_outlined,
              variant: AppButtonVariant.secondary,
              onPressed: _exporting ? null : () => _exportCsv(bundle),
            ),
            AppButton(
              label: 'Export backup',
              icon: Icons.backup_outlined,
              variant: AppButtonVariant.tonal,
              onPressed: _exporting ? null : _exportBackup,
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Hero "Final cost per person" Card
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'FINAL COST PER PERSON',
                          style: textTheme.labelMedium?.copyWith(
                            color: scheme.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Actual share vs group average',
                          style: textTheme.headlineSmall,
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('Group average', style: textTheme.bodySmall),
                      AmountText(
                        summary.groupAveragePaise,
                        style: textTheme.headlineSmall,
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(),
              const SizedBox(height: 10),
              for (final m in bundle.members) ...[
                Builder(
                  builder: (context) {
                    final bal = summary.memberBalances[m.id];
                    final paid = bal?.totalPaidPaise ?? 0;
                    final share = bal?.totalSharePaise ?? 0;
                    final net = bal?.remainingNetPaise ?? 0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          MemberAvatar(
                            name: m.name,
                            colorIndex: m.avatarColorIndex,
                            size: 34,
                            isOwner: m.isOwner,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${m.name}${m.isOwner ? ' (You)' : ''}',
                                  style: textTheme.titleMedium,
                                ),
                                Text(
                                  'Paid ${InrFormatter.format(paid)} · Actual cost ${InrFormatter.format(share)}',
                                  style: textTheme.bodySmall?.copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              AmountText(
                                share,
                                style: textTheme.titleLarge,
                              ),
                              AmountText(
                                net,
                                showPlusSign: true,
                                semanticBalanceColor: true,
                                style: textTheme.labelSmall,
                              ),
                            ],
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
        const SizedBox(height: 16),

        // Insights Grid
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Trip insights', style: textTheme.headlineSmall),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 520;
                  final tiles = [
                    _InsightTile(
                      label: 'Most expensive day',
                      value: insights.mostExpensiveDay != null
                          ? '${AppDateFormatters.shortDay(insights.mostExpensiveDay!)} (${InrFormatter.format(insights.mostExpensiveDayAmountPaise)})'
                          : '—',
                    ),
                    _InsightTile(
                      label: 'Top category',
                      value: insights.topCategory != null
                          ? '${insights.topCategory!.label} (${InrFormatter.format(insights.topCategoryAmountPaise)})'
                          : '—',
                    ),
                    _InsightTile(
                      label: 'Biggest spender',
                      value: insights.biggestSpenderMemberId != null
                          ? '${memberMap[insights.biggestSpenderMemberId]?.name ?? 'Member'} (${InrFormatter.format(insights.biggestSpenderAmountPaise)})'
                          : '—',
                    ),
                    _InsightTile(
                      label: 'Avg spend / day',
                      value: InrFormatter.format(insights.avgSpendPerDayPaise),
                    ),
                  ];

                  if (wide) {
                    return Column(
                      children: [
                        Row(
                          children: [
                            Expanded(child: tiles[0]),
                            const SizedBox(width: 10),
                            Expanded(child: tiles[1]),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(child: tiles[2]),
                            const SizedBox(width: 10),
                            Expanded(child: tiles[3]),
                          ],
                        ),
                      ],
                    );
                  }
                  return Column(
                    children: [
                      for (var i = 0; i < tiles.length; i++) ...[
                        tiles[i],
                        if (i < tiles.length - 1) const SizedBox(height: 10),
                      ],
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              if (categoryEntries.isEmpty)
                const EmptyState(
                  icon: Icons.pie_chart_outline,
                  title: 'No chart data yet',
                  description:
                      'Add shared expenses to see category donut and member comparison charts.',
                )
              else ...[
                Text('Category breakdown', style: textTheme.titleLarge),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final sideBySide = constraints.maxWidth >= 480;
                    final chartWidget = SizedBox(
                      width: 150,
                      height: 150,
                      child: PieChart(
                        PieChartData(
                          centerSpaceRadius: 38,
                          sectionsSpace: 2,
                          sections: [
                            for (var i = 0; i < categoryEntries.length; i++)
                              PieChartSectionData(
                                value: categoryEntries[i].value.toDouble(),
                                color: tk.chartPalette[
                                    i % tk.chartPalette.length],
                                radius: 28,
                                showTitle: false,
                              ),
                          ],
                        ),
                      ),
                    );
                    final legendWidget = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (var i = 0; i < categoryEntries.length; i++)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: tk.chartPalette[
                                        i % tk.chartPalette.length],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    categoryEntries[i].key.label,
                                    style: textTheme.bodySmall,
                                  ),
                                ),
                                Text(
                                  '${InrFormatter.format(categoryEntries[i].value)} (${summary.totalSpendPaise == 0 ? 0 : ((categoryEntries[i].value / summary.totalSpendPaise) * 100).round()}%)',
                                  style: textTheme.labelMedium?.copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    );

                    if (sideBySide) {
                      return Row(
                        children: [
                          chartWidget,
                          const SizedBox(width: 20),
                          Expanded(child: legendWidget),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        Center(child: chartWidget),
                        const SizedBox(height: 14),
                        legendWidget,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 20),
                Text('Member comparison (Paid vs Actual Share)',
                    style: textTheme.titleLarge),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _LegendDot(color: scheme.primary, label: 'Paid'),
                    const SizedBox(width: 16),
                    _LegendDot(color: tk.brandAmber, label: 'Actual share'),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 180,
                  child: BarChart(
                    BarChartData(
                      borderData: FlBorderData(show: false),
                      gridData: FlGridData(
                        drawVerticalLine: false,
                        getDrawingHorizontalLine: (_) => FlLine(
                          color: scheme.outlineVariant,
                          strokeWidth: 0.8,
                        ),
                      ),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        bottomTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 28,
                            getTitlesWidget: (val, _) {
                              final idx = val.toInt();
                              if (idx < 0 || idx >= bundle.members.length) {
                                return const SizedBox.shrink();
                              }
                              return Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  bundle.members[idx].name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: textTheme.labelSmall,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      barGroups: [
                        for (var i = 0; i < bundle.members.length; i++)
                          () {
                            final bal =
                                summary.memberBalances[bundle.members[i].id];
                            final paid =
                                (bal?.totalPaidPaise ?? 0) / 100.0;
                            final share =
                                (bal?.totalSharePaise ?? 0) / 100.0;
                            return BarChartGroupData(
                              x: i,
                              barsSpace: 4,
                              barRods: [
                                BarChartRodData(
                                  toY: paid,
                                  color: scheme.primary,
                                  width: 10,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                                BarChartRodData(
                                  toY: share,
                                  color: tk.brandAmber,
                                  width: 10,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(4),
                                  ),
                                ),
                              ],
                            );
                          }(),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),

        // Day-by-day Ledger Preview Card
        AppCard(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Day-by-day ledger', style: textTheme.headlineSmall),
              const SizedBox(height: 12),
              for (final day in bundle.trip.allDays) ...[
                Builder(
                  builder: (context) {
                    final dayExps = bundle.expenses
                        .where((e) => normalizeCalendarDate(e.date) == day)
                        .toList();
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(
                            TripKhataTheme.radiusMd,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppDateFormatters.fullDay(day),
                              style: textTheme.labelLarge?.copyWith(
                                color: scheme.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            if (dayExps.isEmpty)
                              Text(
                                'No shared expenses',
                                style: textTheme.bodySmall?.copyWith(
                                  fontStyle: FontStyle.italic,
                                ),
                              )
                            else
                              for (final exp in dayExps)
                                Padding(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 3),
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          '${exp.description} (${exp.category.label})',
                                          style: textTheme.bodyMedium,
                                        ),
                                      ),
                                      AmountText(
                                        exp.amountPaise,
                                        style: textTheme.labelLarge,
                                      ),
                                    ],
                                  ),
                                ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
              const SizedBox(height: 6),
              Text(
                'Generated ${AppDateFormatters.timestamp(DateTime.now())}',
                style: tk.monoTextStyle,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _InsightTile extends StatelessWidget {
  const _InsightTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(TripKhataTheme.radiusMd),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: textTheme.bodySmall),
          const SizedBox(height: 4),
          Text(
            value,
            style: textTheme.titleMedium?.copyWith(
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/theme/tripkhata_colors.dart';
import '../../core/theme/tripkhata_theme.dart';
import '../../core/utils/category_visuals.dart';
import '../../core/utils/date_formatters.dart';
import '../../core/widgets/widgets.dart';
import '../../domain/engine/inr_formatter.dart';
import '../../domain/engine/split_calculator.dart';
import '../../domain/engine/validators.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/trip_models.dart';
import '../../state/app_providers.dart';

Future<bool> showAddEditExpenseModal({
  required BuildContext context,
  required TripModel trip,
  required List<MemberModel> members,
  required DateTime initialDate,
  ExpenseModel? existingExpense,
}) async {
  final saved = await showAppResponsiveModal<bool>(
    context: context,
    builder: (_) => AddEditExpenseSheet(
      trip: trip,
      members: members,
      initialDate: initialDate,
      existingExpense: existingExpense,
    ),
  );
  return saved ?? false;
}

class AddEditExpenseSheet extends ConsumerStatefulWidget {
  const AddEditExpenseSheet({
    super.key,
    required this.trip,
    required this.members,
    required this.initialDate,
    this.existingExpense,
  });

  final TripModel trip;
  final List<MemberModel> members;
  final DateTime initialDate;
  final ExpenseModel? existingExpense;

  bool get isEditing => existingExpense != null;

  @override
  ConsumerState<AddEditExpenseSheet> createState() =>
      _AddEditExpenseSheetState();
}

class _AddEditExpenseSheetState extends ConsumerState<AddEditExpenseSheet> {
  final _amountController = TextEditingController();
  final _descController = TextEditingController();
  final _noteController = TextEditingController();

  late DateTime _selectedDate;
  late ExpenseCategory _category;
  late PaymentMode _paymentMode;
  late String _singlePayerId;
  bool _multiPayer = false;
  late SplitType _splitType;

  final Map<String, TextEditingController> _payerControllers = {};
  final Map<String, bool> _splitIncluded = {};
  final Map<String, TextEditingController> _splitValueControllers = {};

  String? _receiptPath;
  bool _amountTouched = false;
  bool _descTouched = false;
  bool _saving = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    final prefs = ref.read(prefsStreamProvider).value;
    final exp = widget.existingExpense;

    final memberIds = widget.members.map((m) => m.id).toSet();
    final ownerId =
        widget.members.where((m) => m.isOwner).firstOrNull?.id ??
            widget.members.first.id;

    if (exp != null) {
      _amountController.text = InrFormatter.formatForInput(exp.amountPaise);
      _descController.text = exp.description;
      _noteController.text = exp.note ?? '';
      _selectedDate = exp.date;
      _category = exp.category;
      _paymentMode = exp.paymentMode;
      _receiptPath = exp.receiptPath;
      _splitType = exp.splitType;
      _multiPayer = exp.payers.length > 1;
      _singlePayerId = exp.payers.first.memberId;

      for (final m in widget.members) {
        final payerEntry = exp.payers
            .where((p) => p.memberId == m.id)
            .cast<PayerEntry?>()
            .firstOrNull;
        _payerControllers[m.id] = TextEditingController(
          text: payerEntry != null
              ? InrFormatter.formatForInput(payerEntry.amountPaise)
              : '',
        );

        final splitEntry = exp.splits
            .where((s) => s.memberId == m.id)
            .cast<SplitEntry?>()
            .firstOrNull;
        _splitIncluded[m.id] = splitEntry != null;
        _splitValueControllers[m.id] = TextEditingController(
          text: _initialSplitFieldText(exp.splitType, splitEntry),
        );
      }
    } else {
      _selectedDate = _clampDateToTrip(widget.initialDate);
      _category = prefs?.lastCategory != null
          ? ExpenseCategory.fromNameOrDefault(prefs!.lastCategory!)
          : ExpenseCategory.food;
      _paymentMode = prefs?.lastPaymentMode != null
          ? PaymentMode.fromNameOrDefault(prefs!.lastPaymentMode!)
          : PaymentMode.upi;

      final prefPayer = prefs?.lastPayerMemberId;
      _singlePayerId =
          (prefPayer != null && memberIds.contains(prefPayer))
              ? prefPayer
              : ownerId;
      _splitType = widget.trip.defaultSplitRule == DefaultSplitRule.custom
          ? SplitType.exact
          : SplitType.equal;

      for (final m in widget.members) {
        _payerControllers[m.id] = TextEditingController();
        _splitIncluded[m.id] = true;
        _splitValueControllers[m.id] = TextEditingController(
          text: _splitType == SplitType.shares ? '1' : '',
        );
      }
    }
  }

  String _initialSplitFieldText(SplitType type, SplitEntry? entry) {
    if (entry == null) return '';
    return switch (type) {
      SplitType.equal => '',
      SplitType.exact => InrFormatter.formatForInput(entry.amountPaise),
      SplitType.percentage => entry.inputValue != null
          ? ((entry.inputValue! / 100)
              .toStringAsFixed(entry.inputValue! % 100 == 0 ? 0 : 2))
          : '',
      SplitType.shares => (entry.inputValue ?? 1).toString(),
    };
  }

  DateTime _clampDateToTrip(DateTime d) {
    final norm = normalizeCalendarDate(d);
    final s = normalizeCalendarDate(widget.trip.startDate);
    final e = normalizeCalendarDate(widget.trip.endDate);
    if (norm.isBefore(s)) return s;
    if (norm.isAfter(e)) return e;
    return norm;
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descController.dispose();
    _noteController.dispose();
    for (final c in _payerControllers.values) {
      c.dispose();
    }
    for (final c in _splitValueControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  int get _totalPaise =>
      InrFormatter.parseToPaise(_amountController.text) ?? 0;

  List<MemberModel> get _selectedMembers =>
      widget.members.where((m) => _splitIncluded[m.id] == true).toList();

  List<PayerEntry> _computePayers() {
    if (!_multiPayer) {
      if (_totalPaise <= 0) return const [];
      return [PayerEntry(memberId: _singlePayerId, amountPaise: _totalPaise)];
    }
    final list = <PayerEntry>[];
    for (final m in widget.members) {
      final val =
          InrFormatter.parseToPaise(_payerControllers[m.id]?.text ?? '') ?? 0;
      if (val > 0) {
        list.add(PayerEntry(memberId: m.id, amountPaise: val));
      }
    }
    return list;
  }

  int get _payerAssignedPaise =>
      _computePayers().fold<int>(0, (sum, p) => sum + p.amountPaise);

  ({List<SplitEntry>? entries, int assignedDisplayPaise, int remainingPaise, String statusMessage, bool isBalanced})
      _evaluateSplits() {
    final total = _totalPaise;
    final selected = _selectedMembers;

    if (total <= 0) {
      return (
        entries: null,
        assignedDisplayPaise: 0,
        remainingPaise: 0,
        statusMessage: 'Enter an amount above ₹0',
        isBalanced: false,
      );
    }

    if (selected.isEmpty) {
      return (
        entries: null,
        assignedDisplayPaise: 0,
        remainingPaise: total,
        statusMessage: '${InrFormatter.format(total)} left to assign',
        isBalanced: false,
      );
    }

    switch (_splitType) {
      case SplitType.equal:
        final entries = SplitCalculator.splitEqual(
          totalPaise: total,
          memberIds: selected.map((m) => m.id).toList(),
        );
        return (
          entries: entries,
          assignedDisplayPaise: total,
          remainingPaise: 0,
          statusMessage: '₹0 left to assign · Balanced',
          isBalanced: true,
        );

      case SplitType.exact:
        final map = <String, int>{};
        var sum = 0;
        for (final m in selected) {
          final raw = _splitValueControllers[m.id]?.text.trim() ?? '';
          final paise = raw.isEmpty ? 0 : InrFormatter.parseToPaise(raw);
          if (paise == null || paise < 0) {
            return (
              entries: null,
              assignedDisplayPaise: sum,
              remainingPaise: total - sum,
              statusMessage: 'Enter valid rupee amounts',
              isBalanced: false,
            );
          }
          map[m.id] = paise;
          sum += paise;
        }
        final diff = total - sum;
        if (diff != 0) {
          final label = diff > 0
              ? '${InrFormatter.format(diff)} left to assign'
              : '${InrFormatter.format(-diff)} over assigned';
          return (
            entries: null,
            assignedDisplayPaise: sum,
            remainingPaise: diff,
            statusMessage: label,
            isBalanced: false,
          );
        }
        return (
          entries: SplitCalculator.splitExact(
            totalPaise: total,
            memberAmountsPaise: map,
          ),
          assignedDisplayPaise: sum,
          remainingPaise: 0,
          statusMessage: '₹0 left to assign · Balanced',
          isBalanced: true,
        );

      case SplitType.percentage:
        final bpsMap = <String, int>{};
        var sumBps = 0;
        for (final m in selected) {
          final raw = _splitValueControllers[m.id]?.text.trim() ?? '';
          final pct = raw.isEmpty ? 0.0 : double.tryParse(raw);
          if (pct == null || pct < 0 || pct > 100) {
            return (
              entries: null,
              assignedDisplayPaise: 0,
              remainingPaise: total,
              statusMessage: 'Enter valid percentages (0–100%)',
              isBalanced: false,
            );
          }
          final bps = (pct * 100).round();
          bpsMap[m.id] = bps;
          sumBps += bps;
        }
        final diffBps = 10000 - sumBps;
        if (diffBps != 0) {
          final pctText = (diffBps.abs() / 100).toStringAsFixed(2);
          final label = diffBps > 0
              ? '$pctText% left to assign'
              : '$pctText% over 100%';
          return (
            entries: null,
            assignedDisplayPaise: ((total * sumBps) / 10000).round(),
            remainingPaise: total - ((total * sumBps) / 10000).round(),
            statusMessage: label,
            isBalanced: false,
          );
        }
        final entries = SplitCalculator.splitPercentage(
          totalPaise: total,
          memberBasisPoints: bpsMap,
        );
        return (
          entries: entries,
          assignedDisplayPaise: total,
          remainingPaise: 0,
          statusMessage: '₹0 left to assign · 100% Balanced',
          isBalanced: true,
        );

      case SplitType.shares:
        final shareMap = <String, int>{};
        var totalShares = 0;
        for (final m in selected) {
          final raw = _splitValueControllers[m.id]?.text.trim() ?? '';
          final val = raw.isEmpty ? 0 : int.tryParse(raw);
          if (val == null || val < 0) {
            return (
              entries: null,
              assignedDisplayPaise: 0,
              remainingPaise: total,
              statusMessage: 'Enter whole number shares (≥ 0)',
              isBalanced: false,
            );
          }
          shareMap[m.id] = val;
          totalShares += val;
        }
        if (totalShares <= 0) {
          return (
            entries: null,
            assignedDisplayPaise: 0,
            remainingPaise: total,
            statusMessage: 'Total shares must be at least 1',
            isBalanced: false,
          );
        }
        final entries = SplitCalculator.splitShares(
          totalPaise: total,
          memberShares: shareMap,
        );
        return (
          entries: entries,
          assignedDisplayPaise: total,
          remainingPaise: 0,
          statusMessage: '₹0 left to assign · $totalShares shares',
          isBalanced: true,
        );
    }
  }

  void _splitEquallyEveryone() {
    setState(() {
      _splitType = SplitType.equal;
      for (final m in widget.members) {
        _splitIncluded[m.id] = true;
      }
    });
  }

  void _switchSplitType(SplitType type) {
    setState(() {
      _splitType = type;
      if (type == SplitType.shares) {
        for (final m in widget.members) {
          if ((_splitValueControllers[m.id]?.text.trim() ?? '').isEmpty) {
            _splitValueControllers[m.id]?.text = '1';
          }
        }
      } else if (type == SplitType.percentage && _selectedMembers.isNotEmpty) {
        final existingEmpty = _selectedMembers.every(
          (m) => (_splitValueControllers[m.id]?.text.trim() ?? '').isEmpty,
        );
        if (existingEmpty) {
          final n = _selectedMembers.length;
          final baseBps = 10000 ~/ n;
          final remBps = 10000 % n;
          for (var i = 0; i < _selectedMembers.length; i++) {
            final bps = baseBps + (i < remBps ? 1 : 0);
            _splitValueControllers[_selectedMembers[i].id]?.text =
                (bps / 100).toStringAsFixed(bps % 100 == 0 ? 0 : 2);
          }
        }
      }
    });
  }

  Future<void> _pickDate() async {
    final s = widget.trip.startDate;
    final e = widget.trip.endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate:
          DateTime(_selectedDate.year, _selectedDate.month, _selectedDate.day),
      firstDate: DateTime(s.year, s.month, s.day),
      lastDate: DateTime(e.year, e.month, e.day),
    );
    if (picked != null) {
      setState(() => _selectedDate = normalizeCalendarDate(picked));
    }
  }

  Future<void> _pickReceipt() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.image,
        dialogTitle: 'Select receipt photo',
      );
      if (file == null || file.path == null) return;
      final docsDir = await getApplicationDocumentsDirectory();
      final receiptsDir = Directory(p.join(docsDir.path, 'receipts'));
      if (!await receiptsDir.exists()) {
        await receiptsDir.create(recursive: true);
      }
      final ext = p.extension(file.path!);
      final destPath = p.join(
        receiptsDir.path,
        '${const Uuid().v4()}${ext.isEmpty ? '.jpg' : ext}',
      );
      await File(file.path!).copy(destPath);
      if (mounted) {
        setState(() => _receiptPath = destPath);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not attach receipt: $e')),
        );
      }
    }
  }

  Future<void> _save() async {
    setState(() {
      _amountTouched = true;
      _descTouched = true;
      _submitError = null;
    });

    final total = _totalPaise;
    final splitEval = _evaluateSplits();
    final payers = _computePayers();

    if (total <= 0 ||
        DomainValidators.validateExpenseDescription(_descController.text) !=
            null ||
        DomainValidators.validatePayers(totalPaise: total, payers: payers) !=
            null ||
        !splitEval.isBalanced ||
        splitEval.entries == null) {
      return;
    }

    setState(() => _saving = true);
    try {
      final now = DateTime.now().toUtc();
      final ownerId =
          widget.members.where((m) => m.isOwner).firstOrNull?.id ??
              widget.members.first.id;
      final existing = widget.existingExpense;

      final expense = ExpenseModel(
        id: existing?.id ?? const Uuid().v4(),
        tripId: widget.trip.id,
        date: _selectedDate,
        amountPaise: total,
        description: _descController.text.trim(),
        category: _category,
        paymentMode: _paymentMode,
        note: _noteController.text.trim().isEmpty
            ? null
            : _noteController.text.trim(),
        receiptPath: _receiptPath,
        splitType: _splitType,
        payers: payers,
        splits: splitEval.entries!,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
        createdBy: existing?.createdBy ?? ownerId,
        updatedBy: ownerId,
      );

      final repo = ref.read(tripRepositoryProvider);
      await repo.saveExpense(expense);
      await repo.saveQuickExpenseDefaults(
        payerMemberId: !_multiPayer ? _singlePayerId : null,
        category: _category,
        paymentMode: _paymentMode,
      );

      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _saving = false;
          _submitError = e
              .toString()
              .replaceFirst('Invalid argument(s): ', '')
              .replaceFirst('Bad state: ', '');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final tk = context.tkColors;

    final total = _totalPaise;
    final amountErr =
        _amountTouched ? DomainValidators.validateExpenseAmount(total) : null;
    final descErr = _descTouched
        ? DomainValidators.validateExpenseDescription(_descController.text)
        : null;

    final payers = _computePayers();
    final payerBalanced = total > 0 && _payerAssignedPaise == total && payers.isNotEmpty;
    final payerDiff = total - _payerAssignedPaise;

    final splitEval = _evaluateSplits();
    final canSave = total > 0 &&
        DomainValidators.validateExpenseDescription(_descController.text) ==
            null &&
        payerBalanced &&
        splitEval.isBalanced &&
        splitEval.entries != null;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Drag handle + Header
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 12, 12),
          child: Column(
            children: [
              if (MediaQuery.sizeOf(context).width < 600) ...[
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: scheme.outlineVariant,
                    borderRadius:
                        BorderRadius.circular(TripKhataTheme.radiusFull),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.isEditing
                              ? 'Edit Shared Expense'
                              : 'Add Shared Expense',
                          style: textTheme.headlineSmall,
                        ),
                        Text(
                          '${widget.trip.name} · Shared with group',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  AppIconButton(
                    icon: Icons.close,
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
            ],
          ),
        ),
        const Divider(),
        // Scrollable form body
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_submitError != null) ...[
                  ErrorState(message: _submitError!, inline: true),
                  const SizedBox(height: 12),
                ],
                // Amount & Date
                LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 420;
                    final amountField = AppTextField(
                      label: 'Amount (₹)',
                      controller: _amountController,
                      isRequired: true,
                      prefixText: '₹ ',
                      hintText: '0',
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[\d.]')),
                      ],
                      errorText: amountErr,
                      style: textTheme.titleLarge?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      onChanged: (_) => setState(() => _amountTouched = true),
                    );
                    final dateField = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text.rich(
                          TextSpan(
                            text: 'Date',
                            style: textTheme.labelMedium,
                            children: [
                              TextSpan(
                                text: ' *',
                                style: textTheme.labelMedium?.copyWith(
                                  color: scheme.error,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Material(
                          color: scheme.surfaceContainerLowest,
                          borderRadius: BorderRadius.circular(
                            TripKhataTheme.radiusMd,
                          ),
                          child: InkWell(
                            onTap: _pickDate,
                            borderRadius: BorderRadius.circular(
                              TripKhataTheme.radiusMd,
                            ),
                            child: Container(
                              constraints: const BoxConstraints(
                                minHeight: TripKhataTheme.tapMin,
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(
                                  TripKhataTheme.radiusMd,
                                ),
                                border:
                                    Border.all(color: scheme.outlineVariant),
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      AppDateFormatters.fullDay(_selectedDate),
                                      style: textTheme.bodyMedium?.copyWith(
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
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

                    if (wide) {
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: amountField),
                          const SizedBox(width: 12),
                          Expanded(child: dateField),
                        ],
                      );
                    }
                    return Column(
                      children: [
                        amountField,
                        const SizedBox(height: 12),
                        dateField,
                      ],
                    );
                  },
                ),
                const SizedBox(height: 16),
                // Description
                AppTextField(
                  label: 'Description',
                  controller: _descController,
                  isRequired: true,
                  hintText: "What was this shared expense for?",
                  maxLength: DomainValidators.maxExpenseDescriptionLength,
                  showCounter: true,
                  errorText: descErr,
                  onChanged: (_) => setState(() => _descTouched = true),
                ),
                const SizedBox(height: 16),
                // Category chips
                Text('Category', style: textTheme.labelMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final cat in ExpenseCategory.values)
                      SelectableChip(
                        label: cat.label,
                        icon: CategoryVisuals.iconForCategory(cat),
                        selected: _category == cat,
                        onTap: () => setState(() => _category = cat),
                      ),
                  ],
                ),
                const SizedBox(height: 16),
                // Payment Mode
                Text('Payment mode', style: textTheme.labelMedium),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 0; i < PaymentMode.values.length; i++) ...[
                      Expanded(
                        child: SelectableChip(
                          label: PaymentMode.values[i].label,
                          icon: CategoryVisuals.iconForPaymentMode(
                            PaymentMode.values[i],
                          ),
                          selected: _paymentMode == PaymentMode.values[i],
                          isPill: false,
                          onTap: () => setState(
                            () => _paymentMode = PaymentMode.values[i],
                          ),
                        ),
                      ),
                      if (i < PaymentMode.values.length - 1)
                        const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                // Paid by + Multi-payer toggle
                if (!_multiPayer) ...[
                  Text('Paid by', style: textTheme.labelMedium),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<String>(
                    initialValue: _singlePayerId,
                    isExpanded: true,
                    decoration: const InputDecoration(),
                    items: [
                      for (final m in widget.members)
                        DropdownMenuItem(
                          value: m.id,
                          child: Text(
                            m.isOwner ? '${m.name} (You)' : m.name,
                          ),
                        ),
                    ],
                    onChanged: (val) {
                      if (val != null) setState(() => _singlePayerId = val);
                    },
                  ),
                ],
                const SizedBox(height: 8),
                InkWell(
                  onTap: () => setState(() => _multiPayer = !_multiPayer),
                  borderRadius: BorderRadius.circular(8),
                  child: Row(
                    children: [
                      Checkbox(
                        value: _multiPayer,
                        onChanged: (v) =>
                            setState(() => _multiPayer = v ?? false),
                      ),
                      Expanded(
                        child: Text(
                          'Multiple people paid for this',
                          style: textTheme.bodyMedium,
                        ),
                      ),
                    ],
                  ),
                ),
                if (_multiPayer) ...[
                  const SizedBox(height: 8),
                  AppCard(
                    variant: AppCardVariant.tonal,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final m in widget.members) ...[
                          Row(
                            children: [
                              MemberAvatar(
                                name: m.name,
                                colorIndex: m.avatarColorIndex,
                                size: 30,
                                isOwner: m.isOwner,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  m.isOwner ? '${m.name} (You)' : m.name,
                                  style: textTheme.bodyMedium,
                                ),
                              ),
                              SizedBox(
                                width: 110,
                                child: TextField(
                                  controller: _payerControllers[m.id],
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: [
                                    FilteringTextInputFormatter.allow(
                                      RegExp(r'[\d.]'),
                                    ),
                                  ],
                                  textAlign: TextAlign.right,
                                  onChanged: (_) => setState(() {}),
                                  decoration: const InputDecoration(
                                    prefixText: '₹ ',
                                    hintText: '0',
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                        ],
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: payerBalanced
                                ? tk.successContainer
                                : scheme.errorContainer,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  payerBalanced
                                      ? 'Payers balanced'
                                      : payerDiff >= 0
                                          ? '${InrFormatter.format(payerDiff)} left from payers'
                                          : '${InrFormatter.format(-payerDiff)} overpaid by payers',
                                  style: textTheme.labelMedium?.copyWith(
                                    color: payerBalanced
                                        ? tk.onSuccessContainer
                                        : scheme.onErrorContainer,
                                  ),
                                ),
                              ),
                              Text(
                                '${InrFormatter.format(_payerAssignedPaise)} / ${InrFormatter.format(total)}',
                                style: textTheme.labelMedium?.copyWith(
                                  color: payerBalanced
                                      ? tk.onSuccessContainer
                                      : scheme.onErrorContainer,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                // Split among card
                AppCard(
                  variant: AppCardVariant.tonal,
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          Text('Split among', style: textTheme.titleMedium),
                          TextButton(
                            onPressed: _splitEquallyEveryone,
                            child: const Text('Split equally among everyone'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      // Split type segmented tabs
                      Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainer,
                          borderRadius: BorderRadius.circular(
                            TripKhataTheme.radiusMd,
                          ),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Row(
                          children: [
                            for (final type in SplitType.values)
                              Expanded(
                                child: InkWell(
                                  onTap: () => _switchSplitType(type),
                                  borderRadius: BorderRadius.circular(8),
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      minHeight: TripKhataTheme.tapMin,
                                    ),
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: _splitType == type
                                          ? scheme.surfaceContainerLowest
                                          : Colors.transparent,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      type.label,
                                      textAlign: TextAlign.center,
                                      style: textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: _splitType == type
                                            ? scheme.primary
                                            : scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Member split rows
                      for (final m in widget.members) ...[
                        _buildSplitMemberRow(context, m, splitEval.entries),
                        const SizedBox(height: 6),
                      ],
                      const SizedBox(height: 8),
                      // Live validation indicator
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: splitEval.isBalanced
                              ? tk.successContainer
                              : scheme.errorContainer,
                          borderRadius: BorderRadius.circular(
                            TripKhataTheme.radiusMd,
                          ),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                splitEval.statusMessage,
                                style: textTheme.labelMedium?.copyWith(
                                  color: splitEval.isBalanced
                                      ? tk.onSuccessContainer
                                      : scheme.onErrorContainer,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${InrFormatter.format(splitEval.assignedDisplayPaise)} / ${InrFormatter.format(total)}',
                              style: textTheme.labelMedium?.copyWith(
                                color: splitEval.isBalanced
                                    ? tk.onSuccessContainer
                                    : scheme.onErrorContainer,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                // Optional note + receipt photo
                AppTextField(
                  label: 'Note',
                  controller: _noteController,
                  isOptional: true,
                  hintText: 'e.g. Included tip',
                ),
                const SizedBox(height: 12),
                Text('Receipt photo (optional)', style: textTheme.labelMedium),
                const SizedBox(height: 6),
                Container(
                  constraints:
                      const BoxConstraints(minHeight: TripKhataTheme.tapMin),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLowest,
                    borderRadius:
                        BorderRadius.circular(TripKhataTheme.radiusMd),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _receiptPath != null
                            ? Icons.check_circle_outline
                            : Icons.receipt_outlined,
                        color: _receiptPath != null
                            ? tk.success
                            : scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _receiptPath != null
                              ? p.basename(_receiptPath!)
                              : 'Attach receipt photo (saved offline)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodySmall,
                        ),
                      ),
                      if (_receiptPath != null)
                        IconButton(
                          tooltip: 'Remove receipt',
                          onPressed: () => setState(() => _receiptPath = null),
                          icon: const Icon(Icons.close, size: 18),
                        ),
                      TextButton(
                        onPressed: _pickReceipt,
                        child: Text(_receiptPath != null ? 'Change' : 'Pick'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const Divider(),
        // Footer actions
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
          child: Row(
            children: [
              Expanded(
                child: AppButton(
                  label: 'Cancel',
                  variant: AppButtonVariant.secondary,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: AppButton(
                  label: 'Save expense',
                  isLoading: _saving,
                  onPressed: canSave ? _save : null,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSplitMemberRow(
    BuildContext context,
    MemberModel m,
    List<SplitEntry>? computedEntries,
  ) {
    final textTheme = Theme.of(context).textTheme;
    final included = _splitIncluded[m.id] == true;
    final computedEntry = computedEntries
        ?.where((e) => e.memberId == m.id)
        .cast<SplitEntry?>()
        .firstOrNull;

    return Row(
      children: [
        Checkbox(
          value: included,
          onChanged: (v) => setState(() => _splitIncluded[m.id] = v ?? false),
        ),
        MemberAvatar(
          name: m.name,
          colorIndex: m.avatarColorIndex,
          size: 28,
          isOwner: m.isOwner,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: InkWell(
            onTap: () =>
                setState(() => _splitIncluded[m.id] = !included),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(
                m.isOwner ? '${m.name} (You)' : m.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodyMedium,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (!included)
          AmountText(0, style: textTheme.labelMedium)
        else if (_splitType == SplitType.equal)
          AmountText(
            computedEntry?.amountPaise ?? 0,
            style: textTheme.labelMedium,
          )
        else
          SizedBox(
            width: 104,
            child: TextField(
              controller: _splitValueControllers[m.id],
              keyboardType: _splitType == SplitType.shares
                  ? TextInputType.number
                  : const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                  _splitType == SplitType.shares
                      ? RegExp(r'\d')
                      : RegExp(r'[\d.]'),
                ),
              ],
              textAlign: TextAlign.right,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixText: _splitType == SplitType.exact ? '₹' : null,
                suffixText: _splitType == SplitType.percentage
                    ? '%'
                    : (_splitType == SplitType.shares ? 'x' : null),
                hintText: '0',
                isDense: true,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              ),
            ),
          ),
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../domain/models/enums.dart';
import '../theme/tripkhata_colors.dart';
import '../theme/tripkhata_theme.dart';

/// Pill status badge for Trip lifecycle status (`Ongoing`, `Upcoming`, `Completed`, `Ended`).
class TripStatusChip extends StatelessWidget {
  const TripStatusChip({super.key, required this.status});

  final TripStatus status;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tk = context.tkColors;

    final (bg, fg, icon) = switch (status) {
      TripStatus.ongoing => (
          tk.successContainer,
          tk.onSuccessContainer,
          null,
        ),
      TripStatus.upcoming => (
          tk.warningContainer,
          tk.onWarningContainer,
          null,
        ),
      TripStatus.completed => (
          scheme.surfaceContainer,
          scheme.onSurfaceVariant,
          null,
        ),
      TripStatus.ended => (
          scheme.surfaceContainerHigh,
          scheme.onSurface,
          Icons.lock_outline,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(TripKhataTheme.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            status.label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
          ),
        ],
      ),
    );
  }
}

/// Pill badge for Settlement status (`Settled` or `Pending`).
class SettlementStatusChip extends StatelessWidget {
  const SettlementStatusChip({super.key, required this.isSettled});

  final bool isSettled;

  @override
  Widget build(BuildContext context) {
    final tk = context.tkColors;

    final bg = isSettled ? tk.successContainer : tk.warningContainer;
    final fg = isSettled ? tk.onSuccessContainer : tk.onWarningContainer;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(TripKhataTheme.radiusFull),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            isSettled ? Icons.check_circle_outline : Icons.schedule,
            size: 16,
            color: fg,
          ),
          const SizedBox(width: 4),
          Text(
            isSettled ? 'Settled' : 'Pending',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(color: fg),
          ),
        ],
      ),
    );
  }
}

/// Selectable chip with minimum 44dp hit target for categories, filters, and modes.
class SelectableChip extends StatelessWidget {
  const SelectableChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.isPill = true,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final bool isPill;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(
      isPill ? TripKhataTheme.radiusFull : TripKhataTheme.radiusMd,
    );

    return Material(
      color: selected ? scheme.primary : scheme.surfaceContainerLow,
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          constraints: const BoxConstraints(minHeight: TripKhataTheme.tapMin),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: selected ? scheme.primary : scheme.outlineVariant,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 16,
                  color: selected ? scheme.onPrimary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: selected ? scheme.onPrimary : scheme.onSurface,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

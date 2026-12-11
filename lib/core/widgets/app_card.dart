import 'package:material_ui/material_ui.dart';

import '../theme/tripkhata_theme.dart';

enum AppCardVariant {
  elevated,
  tonal,
}

/// Standardized 16px-radius card with crisp 1px slate hairline border and subtle ambient shadow.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(TripKhataTheme.spaceMd),
    this.variant = AppCardVariant.elevated,
    this.onTap,
    this.borderColor,
    this.backgroundColor,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final AppCardVariant variant;
  final VoidCallback? onTap;
  final Color? borderColor;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bg = backgroundColor ??
        (variant == AppCardVariant.elevated
            ? scheme.surfaceContainerLowest
            : scheme.surfaceContainerLow);
    final border = borderColor ?? scheme.outlineVariant;
    final radius = BorderRadius.circular(TripKhataTheme.radiusLg);

    final Widget content = Padding(
      padding: padding,
      child: child,
    );

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        border: Border.all(color: border, width: 1),
        boxShadow: variant == AppCardVariant.elevated &&
                scheme.brightness == Brightness.light
            ? [
                BoxShadow(
                  color: scheme.shadow.withValues(alpha: 0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: onTap != null
            ? InkWell(
                onTap: onTap,
                borderRadius: radius,
                hoverColor: scheme.primary.withValues(alpha: 0.04),
                highlightColor: scheme.primary.withValues(alpha: 0.06),
                child: content,
              )
            : content,
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../domain/engine/inr_formatter.dart';
import '../theme/tripkhata_colors.dart';

/// Displays an integer paise monetary value formatted in INR with Indian comma
/// grouping and `tabular-nums` alignment.
class AmountText extends StatelessWidget {
  const AmountText(
    this.paise, {
    super.key,
    this.style,
    this.showPlusSign = false,
    this.semanticBalanceColor = false,
    this.alwaysShowDecimals = false,
    this.textAlign,
    this.maxLines = 1,
  });

  final int paise;
  final TextStyle? style;
  final bool showPlusSign;
  final bool semanticBalanceColor;
  final bool alwaysShowDecimals;
  final TextAlign? textAlign;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tk = context.tkColors;
    final baseStyle = style ?? Theme.of(context).textTheme.titleLarge!;

    Color? color = baseStyle.color;
    if (semanticBalanceColor) {
      if (paise > 0) {
        color = tk.success;
      } else if (paise < 0) {
        color = scheme.error;
      } else {
        color = scheme.onSurfaceVariant;
      }
    }

    final formatted = InrFormatter.format(
      paise,
      alwaysShowDecimals: alwaysShowDecimals,
      showPlusSign: showPlusSign,
    );

    return Text(
      formatted,
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: TextOverflow.ellipsis,
      style: baseStyle.copyWith(
        color: color,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
  }
}

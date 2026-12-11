import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/tripkhata_theme.dart';

/// Standardized 12px-radius labeled text field matching the Stitch forms.
class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.label,
    this.controller,
    this.hintText,
    this.errorText,
    this.isRequired = false,
    this.isOptional = false,
    this.maxLength,
    this.showCounter = false,
    this.keyboardType,
    this.inputFormatters,
    this.prefixText,
    this.prefixIcon,
    this.suffixIcon,
    this.onChanged,
    this.textInputAction,
    this.onSubmitted,
    this.readOnly = false,
    this.onTap,
    this.maxLines = 1,
    this.autofocus = false,
    this.textCapitalization = TextCapitalization.sentences,
    this.style,
    this.textAlign = TextAlign.start,
  });

  final String label;
  final TextEditingController? controller;
  final String? hintText;
  final String? errorText;
  final bool isRequired;
  final bool isOptional;
  final int? maxLength;
  final bool showCounter;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final String? prefixText;
  final Widget? prefixIcon;
  final Widget? suffixIcon;
  final ValueChanged<String>? onChanged;
  final TextInputAction? textInputAction;
  final ValueChanged<String>? onSubmitted;
  final bool readOnly;
  final VoidCallback? onTap;
  final int maxLines;
  final bool autofocus;
  final TextCapitalization textCapitalization;
  final TextStyle? style;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final currentLen = controller?.text.runes.length ?? 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    text: label,
                    style: textTheme.labelMedium,
                    children: [
                      if (isRequired)
                        TextSpan(
                          text: ' *',
                          style: textTheme.labelMedium?.copyWith(
                            color: scheme.error,
                          ),
                        ),
                      if (isOptional)
                        TextSpan(
                          text: ' (optional)',
                          style: textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (showCounter && maxLength != null)
                Text(
                  '$currentLen / $maxLength',
                  style: textTheme.bodySmall?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
        ],
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TripKhataTheme.tapMin),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            onChanged: onChanged,
            textInputAction: textInputAction,
            onSubmitted: onSubmitted,
            readOnly: readOnly,
            onTap: onTap,
            maxLines: maxLines,
            autofocus: autofocus,
            textCapitalization: textCapitalization,
            textAlign: textAlign,
            style: style ?? textTheme.bodyMedium,
            maxLength: maxLength,
            decoration: InputDecoration(
              hintText: hintText,
              errorText: errorText,
              prefixText: prefixText,
              prefixStyle: textTheme.titleLarge?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
              prefixIcon: prefixIcon,
              suffixIcon: suffixIcon,
              counterText: '',
            ),
          ),
        ),
      ],
    );
  }
}

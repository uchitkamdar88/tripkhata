import 'package:material_ui/material_ui.dart';

import '../theme/tripkhata_colors.dart';

/// Deterministic circular avatar for trip members and local profile.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({
    super.key,
    required this.name,
    this.colorIndex = 0,
    this.size = 40,
    this.isOwner = false,
  });

  final String name;
  final int colorIndex;
  final double size;
  final bool isOwner;

  String get _initial {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '?';
    return String.fromCharCode(trimmed.runes.first).toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final tk = context.tkColors;
    final idx = isOwner ? 0 : (colorIndex.abs() % tk.avatarPalette.length);
    final bg = tk.avatarPalette[idx];
    final fg = tk.avatarOnPalette[idx];

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,
      ),
      child: Text(
        _initial,
        style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: fg,
              fontSize: size * 0.42,
              height: 1,
            ),
      ),
    );
  }
}

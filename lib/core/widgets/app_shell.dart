import 'package:material_ui/material_ui.dart';

import '../theme/tripkhata_theme.dart';

class AppNavDestination {
  const AppNavDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final VoidCallback onTap;
}

/// Responsive TripKhata shell with sticky header (including desktop nav pills
/// on wide screens), centered 1024px max-width body, and mobile bottom nav.
class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
    this.destinations = const [],
    this.selectedNavIndex = 0,
    this.floatingActionButton,
    required this.body,
    this.maxContentWidth = 1024,
  });

  final Widget title;
  final Widget? subtitle;
  final Widget? leading;
  final List<Widget> actions;
  final List<AppNavDestination> destinations;
  final int selectedNavIndex;
  final Widget? floatingActionButton;
  final Widget body;
  final double maxContentWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 768;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        toolbarHeight: 64,
        titleSpacing: TripKhataTheme.spaceMd,
        title: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxContentWidth),
            child: Row(
              children: [
                if (leading != null) ...[
                  leading!,
                  const SizedBox(width: TripKhataTheme.spaceSm),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DefaultTextStyle.merge(
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        child: title,
                      ),
                      if (subtitle != null)
                        DefaultTextStyle.merge(
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          child: subtitle!,
                        ),
                    ],
                  ),
                ),
                if (isWide && destinations.isNotEmpty) ...[
                  const SizedBox(width: TripKhataTheme.spaceMd),
                  for (var i = 0; i < destinations.length; i++) ...[
                    _DesktopNavPill(
                      destination: destinations[i],
                      selected: i == selectedNavIndex,
                    ),
                    if (i < destinations.length - 1) const SizedBox(width: 4),
                  ],
                  const SizedBox(width: TripKhataTheme.spaceMd),
                ],
                if (actions.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: actions,
                  ),
              ],
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxContentWidth),
            child: body,
          ),
        ),
      ),
      floatingActionButton: floatingActionButton,
      bottomNavigationBar: (!isWide && destinations.isNotEmpty)
          ? Container(
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLowest,
                border: Border(
                  top: BorderSide(color: scheme.outlineVariant, width: 1),
                ),
              ),
              child: NavigationBar(
                height: 68,
                backgroundColor: scheme.surfaceContainerLowest,
                surfaceTintColor: Colors.transparent,
                indicatorColor: scheme.surfaceContainerLow,
                selectedIndex: selectedNavIndex,
                onDestinationSelected: (idx) => destinations[idx].onTap(),
                destinations: [
                  for (final d in destinations)
                    NavigationDestination(
                      icon: Icon(d.icon, color: scheme.onSurfaceVariant),
                      selectedIcon: Icon(d.selectedIcon, color: scheme.primary),
                      label: d.label,
                    ),
                ],
              ),
            )
          : null,
    );
  }
}

class _DesktopNavPill extends StatelessWidget {
  const _DesktopNavPill({
    required this.destination,
    required this.selected,
  });

  final AppNavDestination destination;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    return Material(
      color: selected ? scheme.surfaceContainerLow : Colors.transparent,
      shape: const StadiumBorder(),
      child: InkWell(
        onTap: destination.onTap,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: TripKhataTheme.tapMin),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  selected ? destination.selectedIcon : destination.icon,
                  size: 18,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 6),
                Text(
                  destination.label,
                  style: textTheme.labelLarge?.copyWith(
                    color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

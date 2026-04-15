import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AppScaffold extends StatelessWidget {
  const AppScaffold({
    super.key,
    required this.title,
    required this.body,
    this.fab,
    this.actions,
  });

  final String title;
  final Widget body;
  final Widget? fab;
  final List<Widget>? actions;

  static const _tabs = <({IconData icon, String label, String route})>[
    (icon: Icons.home_rounded, label: 'Home', route: '/home'),
    (icon: Icons.shopping_bag_rounded, label: 'Products', route: '/products'),
    (icon: Icons.book_rounded, label: 'Journal', route: '/journal'),
    (
      icon: Icons.medical_services_rounded,
      label: 'Consult',
      route: '/consultation'
    ),
    (icon: Icons.settings_rounded, label: 'Settings', route: '/settings'),
  ];

  int _indexForLocation(String location) {
    final idx = _tabs.indexWhere((t) => location.startsWith(t.route));
    return idx >= 0 ? idx : 0;
  }

  @override
  Widget build(BuildContext context) {
    String location;
    try {
      location = GoRouterState.of(context).matchedLocation;
    } catch (_) {
      // Fallback for environments without GoRouter (e.g., simple widget tests)
      location = '/home';
    }
    final idx = _indexForLocation(location);
    final cs = Theme.of(context).colorScheme;

    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= 1024;
        final nav = isWide
            ? NavigationRail(
                selectedIndex: idx,
                onDestinationSelected: (i) {
                  try {
                    // Use push for navigation to maintain back stack
                    final route = _tabs[i].route;
                    if (location != route) {
                      context.push(route);
                    }
                  } catch (_) {
                    // Ignore when GoRouter is not available (e.g., tests)
                  }
                },
                labelType: NavigationRailLabelType.all,
                leading: const SizedBox(height: 8),
                destinations: [
                  for (final t in _tabs)
                    NavigationRailDestination(
                      icon: Icon(t.icon),
                      selectedIcon: Icon(t.icon, color: cs.primary),
                      label: Text(t.label),
                    ),
                ],
              )
            : null;

        final scaffold = Scaffold(
          appBar: AppBar(title: Text(title), actions: actions),
          body: isWide
              ? Row(
                  children: [
                    if (nav != null) nav,
                    const VerticalDivider(width: 1),
                    Expanded(child: body),
                  ],
                )
              : body,
          bottomNavigationBar: isWide
              ? null
              : NavigationBar(
                  selectedIndex: idx,
                  onDestinationSelected: (i) {
                    try {
                      // Use push for navigation to maintain back stack
                      final route = _tabs[i].route;
                      if (location != route) {
                        context.push(route);
                      }
                    } catch (_) {
                      // Ignore when GoRouter is not available (e.g., tests)
                    }
                  },
                  destinations: [
                    for (final t in _tabs)
                      NavigationDestination(icon: Icon(t.icon), label: t.label),
                  ],
                ),
          floatingActionButton: fab,
        );

        return scaffold;
      },
    );
  }
}

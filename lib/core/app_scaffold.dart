import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

const _kForestNav = Color(0xFF1F4D3A);
const _kSageNav = Color(0xFFA8C3A0);
const _kMossNav = Color(0xFFDDE8D8);
const _kCreamNav = Color(0xFFF7F5EF);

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
                useIndicator: true,
                indicatorColor: _kMossNav,
                backgroundColor: _kCreamNav,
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
                      icon: Icon(t.icon, color: _kForestNav.withOpacity(0.65)),
                      selectedIcon: Icon(t.icon, color: _kForestNav),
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
              : Container(
                  decoration: BoxDecoration(
                    color: _kCreamNav,
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.06),
                        blurRadius: 12,
                        offset: const Offset(0, -2),
                      ),
                    ],
                  ),
                  child: NavigationBarTheme(
                    data: NavigationBarThemeData(
                      backgroundColor: _kCreamNav,
                      indicatorColor: _kMossNav,
                      elevation: 0,
                      iconTheme: WidgetStateProperty.resolveWith((states) {
                        final isSelected =
                            states.contains(WidgetState.selected);
                        return IconThemeData(
                          color: isSelected
                              ? _kForestNav
                              : _kForestNav.withOpacity(0.65),
                        );
                      }),
                      labelTextStyle: WidgetStateProperty.resolveWith((states) {
                        final isSelected =
                            states.contains(WidgetState.selected);
                        return TextStyle(
                          color: isSelected
                              ? _kForestNav
                              : _kForestNav.withOpacity(0.7),
                          fontWeight:
                              isSelected ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 12,
                        );
                      }),
                    ),
                    child: NavigationBar(
                      height: 70,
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
                          NavigationDestination(
                            icon: Icon(t.icon),
                            label: t.label,
                          ),
                      ],
                    ),
                  ),
                ),
          floatingActionButton: fab,
        );

        return scaffold;
      },
    );
  }
}

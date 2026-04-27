import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:myskinapp/core/app_scaffold.dart';
import 'package:myskinapp/core/theme.dart';
import 'package:myskinapp/providers.dart';

// Muted color palette
const _kMutedPrimary = Color(0xFF6F63B6); // soft purple
const _kMutedSecondary = Color(0xFF8FA8C9); // soft blue-gray
const _kMutedFab = Color(0xFF6B5FAF); // muted fab purple

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tokens = Theme.of(context).extension<AppTokens>();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;

        // Show exit confirmation dialog
        final shouldExit = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Exit App'),
            content: const Text('Are you sure you want to exit MySkinApp?'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Exit'),
              ),
            ],
          ),
        );

        if (shouldExit == true) {
          SystemNavigator.pop();
        }
      },
      child: AppScaffold(
        title: 'Twaak',
        body: ListView(
          padding: EdgeInsets.all(tokens?.space.lg ?? 16),
          children: [
            _HeroCard(onTapAi: () => context.push('/quiz')),
            const SizedBox(height: 24),
            _QuickStatsSection(ref: ref),
            const SizedBox(height: 24),
            _SectionHeader(title: 'Explore Features', icon: Icons.explore),
            const SizedBox(height: 12),
            _FeaturesGrid(),
          ],
        ),
        fab: FloatingActionButton.extended(
          onPressed: () => context.push('/quiz'),
          icon: const Icon(Icons.auto_awesome),
          label: const Text('SKin AI'),
          backgroundColor: _kMutedFab,
        ),
      ),
    );
  }
}

class _HeroCard extends StatefulWidget {
  const _HeroCard({required this.onTapAi});
  final VoidCallback onTapAi;

  @override
  State<_HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends State<_HeroCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tokens = Theme.of(context).extension<AppTokens>();
    final radius = BorderRadius.circular(tokens?.radius.card ?? 12);

    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [_kMutedPrimary, _kMutedSecondary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: radius,
          boxShadow: _hovering
              ? [
                  BoxShadow(
                      color: _kMutedPrimary.withOpacity(0.2),
                      blurRadius: 20,
                      offset: const Offset(0, 8))
                ]
              : [
                  BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 8,
                      offset: const Offset(0, 3))
                ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome to Twaak',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(color: cs.onPrimary),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Let’s personalize your routine with SKin AI — simple, effective, and safe.',
                        style: Theme.of(context)
                            .textTheme
                            .bodyMedium
                            ?.copyWith(color: cs.onPrimary),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                AnimatedScale(
                  scale: _hovering ? 1.03 : 1.0,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  child: FilledButton.icon(
                    onPressed: widget.onTapAi,
                    style: FilledButton.styleFrom(
                        backgroundColor: _kMutedSecondary,
                        elevation: _hovering ? 4 : 0),
                    icon: const Icon(Icons.psychology),
                    label: const Text('Start SKin AI'),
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

// Modern section header with icon
class _SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;

  const _SectionHeader({required this.title, required this.icon});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.purple.shade50,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: Colors.purple.shade400, size: 20),
        ),
        const SizedBox(width: 12),
        Text(
          title,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
                color: Colors.grey.shade800,
              ),
        ),
      ],
    );
  }
}

// Quick stats showing user activity
class _QuickStatsSection extends StatelessWidget {
  final WidgetRef ref;

  const _QuickStatsSection({required this.ref});

  @override
  Widget build(BuildContext context) {
    // Get actual data from repositories
    final journalRepo = ref.watch(journalRepoProvider);
    final consultations = ref.watch(consultationsStreamProvider);
    final aiSessions = ref.watch(aiCoachHistoryProvider);

    // Count journal entries by checking last 365 days for any checked or unchecked entries
    final journalEntries = journalRepo.lastDays(365);
    final journalCount = journalEntries
        .where((e) => e.checked || e.photos.isNotEmpty || e.title != null)
        .length;

    final consultsCount = consultations.when(
      data: (list) => list.length,
      loading: () => 0,
      error: (_, __) => 0,
    );
    final aiSessionsCount = aiSessions.when(
      data: (list) => list.length,
      loading: () => 0,
      error: (_, __) => 0,
    );

    return Row(
      children: [
        Expanded(
          child: _StatCard(
            icon: Icons.book,
            label: 'Journal',
            value: '$journalCount',
            gradient: [Colors.indigo.shade300, Colors.purple.shade300],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            icon: Icons.auto_awesome,
            label: 'AI Sessions',
            value: '$aiSessionsCount',
            gradient: [Colors.purple.shade300, Colors.blue.shade300],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: _StatCard(
            icon: Icons.medical_services,
            label: 'Consults',
            value: '$consultsCount',
            gradient: [Colors.teal.shade300, Colors.cyan.shade300],
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final List<Color> gradient;

  const _StatCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.gradient,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: gradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: gradient[0].withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 24),
          const SizedBox(height: 8),
          Text(
            value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 11,
                ),
          ),
        ],
      ),
    );
  }
}

// Features grid with colorful gradient cards
class _FeaturesGrid extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final features = [
      _FeatureData(
        icon: Icons.auto_awesome,
        label: 'SKin AI',
        description: 'AI-powered skin analysis',
        route: '/quiz',
        gradient: [Colors.purple.shade400, Colors.blue.shade400],
      ),
      _FeatureData(
        icon: Icons.shopping_bag,
        label: 'Products',
        description: 'Browse skincare catalog',
        route: '/products',
        gradient: [Colors.orange.shade300, Colors.amber.shade300],
      ),
      _FeatureData(
        icon: Icons.book,
        label: 'Journal',
        description: 'Track your progress',
        route: '/journal',
        gradient: [Colors.indigo.shade400, Colors.purple.shade400],
      ),
      _FeatureData(
        icon: Icons.medical_services,
        label: 'Consultation',
        description: 'Connect with doctors',
        route: '/consultation',
        gradient: [Colors.teal.shade300, Colors.cyan.shade300],
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1024
            ? 4
            : constraints.maxWidth >= 600
                ? 2
                : 2;
        return GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            mainAxisSpacing: 16,
            crossAxisSpacing: 16,
            childAspectRatio: 0.80,
          ),
          itemCount: features.length,
          itemBuilder: (context, i) => _FeatureCard(feature: features[i]),
        );
      },
    );
  }
}

class _FeatureData {
  final IconData icon;
  final String label;
  final String description;
  final String route;
  final List<Color> gradient;

  _FeatureData({
    required this.icon,
    required this.label,
    required this.description,
    required this.route,
    required this.gradient,
  });
}

class _FeatureCard extends StatefulWidget {
  final _FeatureData feature;

  const _FeatureCard({required this.feature});

  @override
  State<_FeatureCard> createState() => _FeatureCardState();
}

class _FeatureCardState extends State<_FeatureCard> {
  bool _hovering = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => _hovering = true),
      onExit: (_) => setState(() => _hovering = false),
      child: GestureDetector(
        onTap: () => context.push(widget.feature.route),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: widget.feature.gradient,
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            boxShadow: _hovering
                ? [
                    BoxShadow(
                      color: widget.feature.gradient[0].withOpacity(0.4),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                    ),
                  ]
                : [
                    BoxShadow(
                      color: widget.feature.gradient[0].withOpacity(0.25),
                      blurRadius: 8,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      widget.feature.icon,
                      color: Colors.white,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    widget.feature.label,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.feature.description,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 11,
                        ),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

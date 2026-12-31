import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/constants/app_constants.dart';
import '../../providers/onboarding_provider.dart';

/// First-launch walkthrough introducing ClutterX features and privacy.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  static const List<_OnboardingStep> _steps = <_OnboardingStep>[
    _OnboardingStep(
      icon: Icons.inventory_2_outlined,
      title: 'Less Clutter. More Space.',
      subtitle: 'Decide what stays and what goes, one item at a time.',
      highlights: <_OnboardingHighlight>[
        _OnboardingHighlight(
          icon: Icons.category_outlined,
          title: 'Six clear decisions',
          description:
              'Assign every item to Keep, Donate, Sell, Recycle, Store, or Trash.',
        ),
        _OnboardingHighlight(
          icon: Icons.dashboard_outlined,
          title: 'Focused dashboard',
          description:
              'Track total, active, and sorted items with a quick focus list.',
        ),
      ],
    ),
    _OnboardingStep(
      icon: Icons.search,
      title: 'Find & update items fast',
      subtitle: 'Built for everyday sorting across rooms and drawers.',
      highlights: <_OnboardingHighlight>[
        _OnboardingHighlight(
          icon: Icons.filter_list,
          title: 'Search & filter',
          description:
              'Filter by Active or Sorted status, browse by category, or search title, location, and notes.',
        ),
        _OnboardingHighlight(
          icon: Icons.edit_outlined,
          title: 'Tap to edit or resolve',
          description:
              'Tap any item card to update its details, check it off when sorted, or delete it.',
        ),
      ],
    ),
    _OnboardingStep(
      icon: Icons.lock_outline,
      title: 'Private by design',
      subtitle: 'Your household inventory stays on your device.',
      highlights: <_OnboardingHighlight>[
        _OnboardingHighlight(
          icon: Icons.smartphone_outlined,
          title: 'Local-first storage',
          description:
              'Items and theme preferences are saved locally on this device with no account or cloud tracking.',
        ),
        _OnboardingHighlight(
          icon: Icons.verified_user_outlined,
          title: 'No intrusive permissions',
          description:
              '${AppConstants.appName} does not request camera, location, or contacts permissions. You can restore samples or clear all data anytime in Settings.',
        ),
      ],
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _finishOnboarding() async {
    await ref.read(onboardingProvider.notifier).completeOnboarding();
    if (!mounted) return;
    context.go('/');
  }

  void _nextPage() {
    if (_currentPage < _steps.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    } else {
      _finishOnboarding();
    }
  }

  void _previousPage() {
    if (_currentPage > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 280),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final TextTheme textTheme = Theme.of(context).textTheme;
    final bool isLastPage = _currentPage == _steps.length - 1;

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: <Widget>[
          if (!isLastPage)
            TextButton(
              key: const ValueKey<String>('onboarding_skip_button'),
              onPressed: _finishOnboarding,
              child: const Text('Skip'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: <Widget>[
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                itemCount: _steps.length,
                onPageChanged: (int index) {
                  setState(() => _currentPage = index);
                },
                itemBuilder: (BuildContext context, int index) {
                  final _OnboardingStep step = _steps[index];
                  return ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: <Widget>[
                      Card(
                        color: colorScheme.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              CircleAvatar(
                                radius: 28,
                                backgroundColor: colorScheme.primary,
                                foregroundColor: colorScheme.onPrimary,
                                child: Icon(step.icon, size: 28),
                              ),
                              const SizedBox(height: 16),
                              Text(
                                step.title,
                                style: textTheme.headlineSmall?.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                step.subtitle,
                                style: textTheme.bodyLarge?.copyWith(
                                  color: colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      for (final _OnboardingHighlight item
                          in step.highlights) ...<Widget>[
                        Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: colorScheme.secondaryContainer,
                              foregroundColor:
                                  colorScheme.onSecondaryContainer,
                              child: Icon(item.icon),
                            ),
                            title: Text(
                              item.title,
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 4),
                              child: Text(item.description),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],
                    ],
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
              child: Column(
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List<Widget>.generate(_steps.length, (int index) {
                      final bool active = index == _currentPage;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: active
                              ? colorScheme.primary
                              : colorScheme.outlineVariant,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      if (_currentPage > 0)
                        OutlinedButton(
                          onPressed: _previousPage,
                          child: const Text('Back'),
                        )
                      else
                        const SizedBox.shrink(),
                      const Spacer(),
                      FilledButton.icon(
                        key: const ValueKey<String>('onboarding_next_button'),
                        onPressed: _nextPage,
                        icon: Icon(
                          isLastPage ? Icons.check : Icons.arrow_forward,
                        ),
                        label: Text(isLastPage ? 'Get started' : 'Next'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OnboardingStep {
  const _OnboardingStep({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.highlights,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<_OnboardingHighlight> highlights;
}

class _OnboardingHighlight {
  const _OnboardingHighlight({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}

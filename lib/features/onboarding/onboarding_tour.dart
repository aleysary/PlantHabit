import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/verdant_colors.dart';
import '../../core/theme/verdant_theme.dart';
import '../../core/widgets/plant_view.dart';
import '../../state/app_state.dart';

/// A short, swipeable walkthrough shown right after the user logs in or
/// registers. Each page grows the same plant one stage, so swiping through
/// the tour previews how habits make the garden grow.
class OnboardingTour extends StatefulWidget {
  const OnboardingTour({super.key});

  @override
  State<OnboardingTour> createState() => _OnboardingTourState();
}

class _TourStep {
  const _TourStep({
    required this.icon,
    required this.title,
    required this.body,
    required this.stage,
    required this.pot,
  });
  final IconData icon;
  final String title;
  final String body;
  final int stage;
  final String pot;
}

class _OnboardingTourState extends State<OnboardingTour> {
  final _controller = PageController();
  int _page = 0;

  List<_TourStep> _steps(String name) => [
        _TourStep(
          icon: Icons.waving_hand_rounded,
          title: 'Welcome, $name',
          body: 'Every habit you keep waters a plant. Here is how it works. It takes about 20 seconds.',
          stage: 1,
          pot: 'terracotta',
        ),
        const _TourStep(
          icon: Icons.add_rounded,
          title: 'Add a habit',
          body: 'Tap the + button at the bottom to pick a habit from the library or create your own, and set how often you want to do it.',
          stage: 2,
          pot: 'sage',
        ),
        const _TourStep(
          icon: Icons.wb_twilight_rounded,
          title: 'Check in on Today',
          body: 'The Today tab lists what is due. Tick a habit when you finish it. You can log each habit once a day.',
          stage: 3,
          pot: 'ivory',
        ),
        const _TourStep(
          icon: Icons.yard_rounded,
          title: 'Watch your garden grow',
          body: 'Each check-in helps your plant grow, from seed to full bloom. Visit the Garden tab and tap a plant to see it up close.',
          stage: 4,
          pot: 'midnight',
        ),
        const _TourStep(
          icon: Icons.insights_rounded,
          title: 'Track progress and earn badges',
          body: 'Progress shows your weekly goals and history. Hit milestones to earn badges, then share your garden from the You tab.',
          stage: 5,
          pot: 'terracotta',
        ),
      ];

  void _finish() {
    HapticFeedback.lightImpact();
    context.read<AppState>().finishTour();
  }

  void _next(int count) {
    if (_page >= count - 1) {
      _finish();
    } else {
      _controller.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.text;
    final name = context.select<AppState, String>((s) => s.user?.username ?? 'there');
    final steps = _steps(name);
    final last = _page == steps.length - 1;
    final bottomPad = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      backgroundColor: VerdantColors.ink,
      body: Column(
        children: [
          // Top bar: step counter + Skip
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 12, 0),
              child: Row(
                children: [
                  Text(
                    'STEP ${_page + 1} OF ${steps.length}',
                    style: t.labelSmall?.copyWith(color: VerdantColors.mistMuted, letterSpacing: 1.6, fontWeight: FontWeight.w800),
                  ),
                  const Spacer(),
                  AnimatedOpacity(
                    opacity: last ? 0 : 1,
                    duration: const Duration(milliseconds: 200),
                    child: TextButton(
                      onPressed: last ? null : _finish,
                      style: TextButton.styleFrom(foregroundColor: VerdantColors.mist),
                      child: const Text('Skip'),
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Plant illustration: grows one stage per page.
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              final h = c.maxHeight;
              final step = steps[_page];
              return Stack(
                alignment: Alignment.bottomCenter,
                children: [
                  Positioned(
                    bottom: h * 0.04,
                    child: Container(
                      width: h * 0.85,
                      height: h * 0.85,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(colors: [VerdantColors.fern.o(0.35), VerdantColors.ink.o(0)]),
                      ),
                    ),
                  ),
                  Positioned(
                    bottom: 0,
                    height: h * 0.85,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 420),
                      transitionBuilder: (child, anim) => FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(scale: Tween(begin: 0.92, end: 1.0).animate(anim), alignment: Alignment.bottomCenter, child: child),
                      ),
                      child: PlantView(
                        key: ValueKey(_page),
                        speciesId: 'monstera',
                        stage: step.stage,
                        potId: step.pot,
                        ambient: true,
                      ),
                    ),
                  ),
                ],
              );
            }),
          ),
          // Swipeable text card
          Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: context.colors.surface,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
            ),
            padding: EdgeInsets.fromLTRB(0, 24, 0, 20 + bottomPad),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: 190,
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: steps.length,
                    onPageChanged: (i) {
                      HapticFeedback.selectionClick();
                      setState(() => _page = i);
                    },
                    itemBuilder: (context, i) {
                      final s = steps[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 44,
                              height: 44,
                              decoration: BoxDecoration(color: context.v.highlight, borderRadius: BorderRadius.circular(14)),
                              child: Icon(s.icon, color: context.v.onHighlight),
                            ),
                            const SizedBox(height: 14),
                            Text(s.title, style: t.headlineSmall, maxLines: 2, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 8),
                            Text(s.body, style: t.bodyLarge?.copyWith(color: context.v.muted), maxLines: 4, overflow: TextOverflow.ellipsis),
                          ],
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      // Page dots (tappable)
                      for (var i = 0; i < steps.length; i++)
                        GestureDetector(
                          onTap: () => _controller.animateToPage(i, duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: const EdgeInsets.only(right: 6),
                            width: i == _page ? 22 : 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: i == _page ? context.v.text : context.v.line,
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      const Spacer(),
                      FilledButton(
                        // The app theme gives filled buttons an infinite
                        // minimum width; inside a Row that must be bounded.
                        style: FilledButton.styleFrom(minimumSize: const Size(140, 52)),
                        onPressed: () => _next(steps.length),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(last ? 'Start growing' : 'Next'),
                            const SizedBox(width: 8),
                            Icon(last ? Icons.check_rounded : Icons.arrow_forward_rounded, size: 18),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

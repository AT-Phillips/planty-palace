import 'package:flutter/material.dart';

import '../services/onboarding_preferences.dart';
import '../styles/app_theme.dart';
import '../utils/app_page_route.dart';
import '../utils/haptics.dart';
import 'main_shell.dart';

class _OnboardingPage {
  final IconData icon;
  final String title;
  final String message;

  const _OnboardingPage({
    required this.icon,
    required this.title,
    required this.message,
  });
}

const _pages = [
  _OnboardingPage(
    icon: Icons.local_florist_outlined,
    title: 'Add the plants you have',
    message:
        "Search by name, or take a photo if you're not sure what it is. "
        'Thicket fills in how to look after it.',
  ),
  _OnboardingPage(
    icon: Icons.water_drop_outlined,
    title: 'See what needs doing today',
    message:
        'One list of what to water and feed, and one reminder on the days '
        "there's something to do.",
  ),
  _OnboardingPage(
    icon: Icons.healing_outlined,
    title: 'Help when something looks wrong',
    message:
        "Yellow leaves, brown tips, tiny flies: look up what you see and "
        'what to do about it.',
  ),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await OnboardingPreferences.instance.setCompleted(true);
    if (!mounted) return;
    Navigator.pushReplacement(context, appRoute(const MainShell()));
  }

  void _next() {
    Haptics.selection();
    if (_page == _pages.length - 1) {
      _finish();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 300),
      curve: Curves.easeOut,
    );
  }

  Widget _buildPage(_OnboardingPage page) {
    final scheme = Theme.of(context).colorScheme;
    final fern = AppTheme.fernColor(context);

    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: fern.withValues(alpha: 0.13),
              shape: BoxShape.circle,
            ),
            child: Icon(page.icon, size: 52, color: fern),
          ),
          const SizedBox(height: 28),
          Text(
            page.title,
            style: AppTheme.plantNameStyle(context, size: 24),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          Text(
            page.message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 15,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fern = AppTheme.fernColor(context);
    final scheme = Theme.of(context).colorScheme;
    final isLastPage = _page == _pages.length - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: Alignment.topRight,
              child: Padding(
                padding: const EdgeInsets.only(right: 8, top: 4),
                child: TextButton(
                  onPressed: _finish,
                  child: const Text('Skip'),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (index) => setState(() => _page = index),
                children: _pages.map(_buildPage).toList(),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var i = 0; i < _pages.length; i++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _page ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      color: i == _page ? fern : scheme.surfaceContainerHighest,
                    ),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _next,
                  // Shape only - a bare TextStyle here would drop the app's
                  // font family; the label typography comes from the theme.
                  style: FilledButton.styleFrom(
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(isLastPage ? 'Get Started' : 'Next'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

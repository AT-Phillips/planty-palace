import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/onboarding_preferences.dart';
import '../styles/app_theme.dart';
import '../utils/app_page_route.dart';
import '../utils/haptics.dart';
import '../styles/thicket_icons.dart';
import '../widgets/foliage.dart';
import '../widgets/primitives.dart';
import '../widgets/species_photo.dart';
import '../widgets/symptom_drawing.dart';
import 'main_shell.dart';

/// The first run: three pages, each showing the part of the app it is about.
const _pages = <(String, String)>[
  (
    'Add the plants you have',
    "Search by name, or take a photo if you're not sure what it is. "
        'Thicket fills in how to look after it.',
  ),
  (
    'See what needs doing today',
    'One list of what to water and feed, and one reminder on the days '
        "there's something to do.",
  ),
  (
    'Help when something looks wrong',
    'Yellow leaves, brown tips, tiny flies: look up what you see and '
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
      duration: const Duration(milliseconds: 280),
      curve: Curves.easeOutCubic,
    );
  }

  Widget _picture(int page) => switch (page) {
    0 => const _PlantsPicture(),
    1 => const _TodayPicture(),
    _ => const _SymptomsPicture(),
  };

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarContrastEnforced: false,
        systemNavigationBarIconBrightness:
            p.isDark ? Brightness.light : Brightness.dark,
      ),
      child: Scaffold(
        body: Column(
          children: [
            // Only the pictures and words change from page to page; the panel
            // and buttons stay where they are.
            Expanded(
              child: Stack(
                children: [
                  Column(
                    children: [
                      Expanded(
                        flex: 60,
                        child: CanopyPanel(
                          padding: EdgeInsets.zero,
                          growth: 0.7,
                          borderRadius: const BorderRadius.only(
                            bottomRight: Radius.circular(96),
                          ),
                          child: const SizedBox.expand(),
                        ),
                      ),
                      const Spacer(flex: 40),
                    ],
                  ),
                  PageView.builder(
                    controller: _controller,
                    itemCount: _pages.length,
                    onPageChanged: (index) => setState(() => _page = index),
                    itemBuilder: (context, i) {
                      final (title, message) = _pages[i];
                      return Column(
                        children: [
                          Expanded(
                            flex: 60,
                            child: SafeArea(
                              bottom: false,
                              child: Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  28,
                                  52,
                                  28,
                                  28,
                                ),
                                child: Center(
                                  child: ExcludeSemantics(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: MediaQuery.withNoTextScaling(
                                        child: _picture(i),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            flex: 40,
                            child: SingleChildScrollView(
                              padding: const EdgeInsets.fromLTRB(28, 30, 28, 8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(
                                    title,
                                    style: AppTheme.plantNameStyle(
                                      context,
                                      size: 28,
                                    ).copyWith(height: 1.2),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    message,
                                    style: TextStyle(
                                      color: p.inkSoft,
                                      fontSize: 16,
                                      height: 1.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  if (_page < _pages.length - 1)
                    SafeArea(
                      child: Align(
                        alignment: Alignment.topRight,
                        child: Padding(
                          padding: const EdgeInsets.only(right: 10, top: 2),
                          child: TextButton(
                            onPressed: _finish,
                            style: TextButton.styleFrom(
                              foregroundColor: p.onCanopy,
                            ),
                            child: const Text('Skip'),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            SafeArea(
              top: false,
              minimum: const EdgeInsets.only(bottom: 20),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(28, 8, 24, 0),
                child: Row(
                  children: [
                    for (var i = 0; i < _pages.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 3),
                        child: _PageLeaf(on: i <= _page),
                      ),
                    const Spacer(),
                    FilledButton(
                      onPressed: _next,
                      child: Text(
                        _page == _pages.length - 1 ? 'Get started' : 'Next',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// How far through, as a leaf per page.
class _PageLeaf extends StatelessWidget {
  final bool on;

  const _PageLeaf({required this.on});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: 15,
      height: 24,
      child: TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: on ? p.fern : p.line),
        duration: const Duration(milliseconds: 200),
        builder: (_, color, _) => CustomPaint(painter: _LeafDot(color!)),
      ),
    );
  }
}

class _LeafDot extends CustomPainter {
  final Color color;

  _LeafDot(this.color);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
    leafPath(Offset(size.width / 2, size.height), size.height, width: 0.72),
    Paint()..color = color,
  );

  @override
  bool shouldRepaint(_LeafDot old) => old.color != color;
}

class _PlantsPicture extends StatelessWidget {
  const _PlantsPicture();

  @override
  Widget build(BuildContext context) {
    Widget photo(String name, double side) => ClipRRect(
      borderRadius: AppRadius.leaf(side),
      child: SizedBox.square(
        dimension: side,
        child: SpeciesPicture(name: name),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        photo('Monstera deliciosa', 196),
        const SizedBox(width: 12),
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            photo('Dracaena trifasciata', 116),
            const SizedBox(height: 12),
            photo('Goeppertia orbifolia', 116),
          ],
        ),
      ],
    );
  }
}

class _TodayPicture extends StatelessWidget {
  const _TodayPicture();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    Widget job(String species, String name, String what, {bool done = false}) =>
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: AppRadius.leaf(50),
                child: SizedBox.square(
                  dimension: 50,
                  child: SpeciesPicture(name: species),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: AppTheme.plantNameStyle(
                        context,
                        size: 18,
                      ).copyWith(color: p.onCanopy),
                    ),
                    Text(
                      what,
                      style: TextStyle(fontSize: 13.5, color: p.onCanopySoft),
                    ),
                  ],
                ),
              ),
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: done ? p.onCanopy : null,
                  border: Border.all(color: p.onCanopySoft, width: 1.6),
                ),
                child:
                    done
                        ? Icon(ThicketIcons.check, size: 18, color: p.canopy)
                        : null,
              ),
            ],
          ),
        );

    return SizedBox(
      width: 320,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 220,
            child: Sprig(done: 2, total: 3, color: p.onCanopy, height: 60),
          ),
          const SizedBox(height: 18),
          job('Epipremnum aureum', 'Pothos', 'Water', done: true),
          job('Ficus lyrata', 'Fiddle-leaf fig', 'Water', done: true),
          job('Spathiphyllum wallisii', 'Peace lily', 'Feed'),
        ],
      ),
    );
  }
}

class _SymptomsPicture extends StatelessWidget {
  const _SymptomsPicture();

  @override
  Widget build(BuildContext context) {
    Widget tile(Symptom symptom) => Container(
      width: 138,
      height: 138,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.palette.onCanopy,
        borderRadius: AppRadius.leaf(138),
      ),
      child: SymptomDrawing(symptom),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            tile(Symptom.yellow),
            const SizedBox(width: 12),
            tile(Symptom.drooping),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            tile(Symptom.spots),
            const SizedBox(width: 12),
            tile(Symptom.crispy),
          ],
        ),
      ],
    );
  }
}

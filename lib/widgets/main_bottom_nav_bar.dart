import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import '../utils/haptics.dart';

/// The tab bar: Today, Plants, the central Add button, Diagnose and Explore.
/// Add is an action, not a tab, so it never changes [selectedIndex].
///
/// Deliberately a "dark anchor" bar - [Palette.nav] is a dark tone in *both*
/// light and dark themes, so the bar stays a fixed, brand-consistent anchor
/// rather than flipping light when the rest of the app does.
class MainBottomNavBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onTap;
  final int dueCount;
  final VoidCallback onAdd;

  const MainBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onTap,
    required this.onAdd,
    this.dueCount = 0,
  });

  void _tap(int index) {
    Haptics.selection();
    onTap(index);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;

    // The bar has a fixed height, like the system's own, so its labels keep
    // their size when the phone's text is enlarged.
    return MediaQuery.withNoTextScaling(
      child: Container(
        decoration: BoxDecoration(
          color: p.nav,
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 12,
              offset: Offset(0, -2),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _NavItem(
                  icon: Icons.check_circle_outline_rounded,
                  label: 'Today',
                  selected: selectedIndex == 0,
                  badge: dueCount,
                  onTap: () => _tap(0),
                ),
                _NavItem(
                  icon: Icons.local_florist_outlined,
                  label: 'Plants',
                  selected: selectedIndex == 1,
                  onTap: () => _tap(1),
                ),
                _AddNavItem(onTap: onAdd),
                _NavItem(
                  icon: Icons.healing_outlined,
                  label: 'Diagnose',
                  selected: selectedIndex == 2,
                  onTap: () => _tap(2),
                ),
                _NavItem(
                  icon: Icons.search_rounded,
                  label: 'Explore',
                  selected: selectedIndex == 3,
                  onTap: () => _tap(3),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Tasks waiting, shown on the icon. Hidden when zero.
  final int badge;

  const _NavItem({
    this.badge = 0,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // The bar is always dark, so the inactive tone comes from [Palette.navInk]
    // (a light neutral) rather than any theme-relative color, which would be
    // unreadable here in light mode.
    final color = selected ? p.fern : p.navInk.withValues(alpha: 0.65);

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // A soft fern-tinted rounded square behind the active icon -
              // the mockup's way of marking the current tab without a
              // heavy pill or an underline.
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color:
                      selected
                          ? p.fern.withValues(alpha: 0.16)
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Badge(
                  isLabelVisible: badge > 0,
                  label: Text('$badge'),
                  backgroundColor: p.coral,
                  textColor: Colors.white,
                  child: Icon(icon, color: color, size: 21),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.1,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The Add button: a solid disc, inside the bar so it never covers what is on
/// the page above.
class _AddNavItem extends StatelessWidget {
  final VoidCallback onTap;

  const _AddNavItem({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Expanded(
      child: Semantics(
        button: true,
        label: 'Add a plant',
        child: GestureDetector(
          onTap: () {
            Haptics.light();
            onTap();
          },
          behavior: HitTestBehavior.opaque,
          child: Center(
            child: Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: p.fern, shape: BoxShape.circle),
              child: const Icon(
                Icons.add_rounded,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

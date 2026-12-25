import 'package:flutter/material.dart';

import '../styles/app_theme.dart';
import '../styles/thicket_icons.dart';
import '../utils/haptics.dart';

/// The tab bar: Today, Plants, the central Add button, Diagnose and Explore.
/// Add is an action, not a tab, so it never changes [selectedIndex].
///
/// The same deep green as the panel at the top of Today, in light and dark
/// mode alike, so the two frame the page between them.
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
        decoration: BoxDecoration(color: p.canopy),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 62,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                _NavItem(
                  icon: ThicketIcons.today,
                  label: 'Today',
                  selected: selectedIndex == 0,
                  badge: dueCount,
                  onTap: () => _tap(0),
                ),
                _NavItem(
                  icon: ThicketIcons.plants,
                  label: 'Plants',
                  selected: selectedIndex == 1,
                  onTap: () => _tap(1),
                ),
                _AddNavItem(onTap: onAdd),
                _NavItem(
                  icon: ThicketIcons.diagnose,
                  label: 'Diagnose',
                  selected: selectedIndex == 2,
                  onTap: () => _tap(2),
                ),
                _NavItem(
                  icon: ThicketIcons.explore,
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
    final color = selected ? p.onCanopy : p.onCanopySoft;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The current tab sits on a leaf.
              AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: p.canopyLeaf.withValues(alpha: selected ? 1 : 0),
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(4),
                    bottomRight: Radius.circular(16),
                    bottomLeft: Radius.circular(4),
                  ),
                ),
                child: Badge(
                  isLabelVisible: badge > 0,
                  label: Text('$badge'),
                  backgroundColor: p.coral,
                  textColor: p.onAccent,
                  child: Icon(icon, color: color, size: 24),
                ),
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  color: color,
                  fontSize: 11,
                  height: 1.2,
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
              decoration: BoxDecoration(
                color: p.onCanopy,
                shape: BoxShape.circle,
              ),
              child: Icon(ThicketIcons.add, color: p.canopy, size: 28),
            ),
          ),
        ),
      ),
    );
  }
}

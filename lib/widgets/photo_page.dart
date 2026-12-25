import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../styles/app_theme.dart';
import '../styles/thicket_icons.dart';
import 'primitives.dart';

/// A page about one plant: its picture across the top, and the rest on a panel
/// that overlaps it with a leaf-cut corner.
///
/// The buttons stay in reach over the picture. Once the picture has scrolled
/// away, a plain bar with the plant's name takes its place.
class PhotoPage extends StatefulWidget {
  final Widget photo;
  final String title;
  final Widget? subtitle;

  /// A quiet line over the photo's lower edge, such as its credit.
  final String? caption;
  final List<Widget> actions;
  final List<Widget> children;
  final Widget? bottomBar;

  const PhotoPage({
    super.key,
    required this.photo,
    required this.title,
    this.subtitle,
    this.caption,
    this.actions = const [],
    required this.children,
    this.bottomBar,
  });

  @override
  State<PhotoPage> createState() => _PhotoPageState();
}

class _PhotoPageState extends State<PhotoPage> {
  static const _overlap = 44.0;
  static const _bar = 56.0;

  bool _past = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final size = MediaQuery.sizeOf(context);
    final top = MediaQuery.paddingOf(context).top;
    final photoHeight = (size.height * 0.42).clamp(240.0, 400.0);
    final dark = Theme.of(context).brightness == Brightness.dark;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value:
          _past && !dark
              ? SystemUiOverlayStyle.dark
              : SystemUiOverlayStyle.light,
      child: Scaffold(
        bottomNavigationBar: widget.bottomBar,
        body: Stack(
          children: [
            NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.depth != 0 || n.metrics.axis != Axis.vertical) {
                  return false;
                }
                final past =
                    n.metrics.pixels > photoHeight - _overlap - top - _bar;
                if (past != _past) setState(() => _past = past);
                return false;
              },
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  Stack(
                    children: [
                      SizedBox(
                        height: photoHeight,
                        width: double.infinity,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            widget.photo,
                            // Keeps the clock and battery readable.
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment(0, -0.4),
                                  colors: [
                                    Color(0x73000000),
                                    Color(0x00000000),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        width: double.infinity,
                        margin: EdgeInsets.only(top: photoHeight - _overlap),
                        padding: const EdgeInsets.fromLTRB(
                          Gap.screen + 4,
                          26,
                          Gap.screen,
                          0,
                        ),
                        decoration: BoxDecoration(
                          color: p.ground,
                          borderRadius: const BorderRadius.only(
                            topLeft: Radius.circular(60),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(left: 14),
                              child: Text(
                                widget.title,
                                style: AppTheme.plantNameStyle(
                                  context,
                                  size: 30,
                                ).copyWith(height: 1.15, letterSpacing: -0.4),
                              ),
                            ),
                            if (widget.subtitle != null)
                              Padding(
                                padding: const EdgeInsets.only(
                                  left: 14,
                                  top: 5,
                                ),
                                child: widget.subtitle!,
                              ),
                          ],
                        ),
                      ),
                      if (widget.caption != null)
                        Positioned(
                          top: photoHeight - _overlap - 28,
                          right: 14,
                          left: 80,
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: const Color(0x8C000000),
                                borderRadius: AppRadius.leaf(22),
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 3,
                                ),
                                child: Text(
                                  widget.caption!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      Gap.screen,
                      22,
                      Gap.screen,
                      32,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: widget.children,
                    ),
                  ),
                ],
              ),
            ),
            _topBar(p, top),
          ],
        ),
      ),
    );
  }

  Widget _topBar(Palette p, double top) {
    return Stack(
      children: [
        IgnorePointer(
          child: AnimatedOpacity(
            opacity: _past ? 1 : 0,
            duration: const Duration(milliseconds: 160),
            child: Container(
              height: top + _bar,
              padding: EdgeInsets.fromLTRB(
                64,
                top,
                widget.actions.isEmpty ? 24 : 64,
                0,
              ),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: p.ground,
                border: Border(bottom: BorderSide(color: p.hairline)),
              ),
              child: ExcludeSemantics(
                child: Text(
                  widget.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTheme.plantNameStyle(context, size: 18),
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(12, top + 6, 12, 0),
          child: Row(
            children: [
              if (Navigator.canPop(context))
                RoundButton(
                  icon: ThicketIcons.back,
                  tooltip: 'Back',
                  onTap: () => Navigator.maybePop(context),
                ),
              const Spacer(),
              ...widget.actions,
            ],
          ),
        ),
      ],
    );
  }
}

/// A round button that stays readable on top of a photo.
class RoundButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color? color;

  const RoundButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        child: Material(
          color: p.ground.withValues(alpha: 0.94),
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(icon, size: 22, color: color ?? p.ink),
            ),
          ),
        ),
      ),
    );
  }
}

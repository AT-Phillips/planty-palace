import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Scrolling that stays put: content that fits on screen doesn't move at all,
/// and longer content stops dead at its first and last item instead of being
/// pulled past them. Flicks keep the long iPhone-style glide.
class AppScrollBehavior extends ScrollBehavior {
  const AppScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) =>
      const FirmScrollPhysics();

  /// No stretch or glow at the ends either.
  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

class FirmScrollPhysics extends ClampingScrollPhysics {
  const FirmScrollPhysics({super.parent});

  @override
  FirmScrollPhysics applyTo(ScrollPhysics? ancestor) =>
      FirmScrollPhysics(parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(
    ScrollMetrics position,
    double velocity,
  ) {
    final tolerance = toleranceFor(position);
    if (position.outOfRange ||
        velocity.abs() < tolerance.velocity ||
        (velocity > 0 && position.pixels >= position.maxScrollExtent) ||
        (velocity < 0 && position.pixels <= position.minScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    // The drag coefficient iOS lists use. The clamped boundary ends the glide
    // when it reaches either end.
    return FrictionSimulation(
      0.135,
      position.pixels,
      velocity,
      tolerance: tolerance,
    );
  }
}

import 'package:material_ui/material_ui.dart';

/// Shared Material You (M3 Expressive) motion curves and durations.
/// All animations built with these helpers are strictly finite so
/// widget tests settle deterministically with `pumpAndSettle()`.
class AppMotion {
  const AppMotion._();

  static const Curve emphasized = Cubic(0.2, 0.0, 0.0, 1.0);
  static const Curve emphasizedDecelerate = Cubic(0.05, 0.7, 0.1, 1.0);
  static const Curve emphasizedAccelerate = Cubic(0.3, 0.0, 0.8, 0.15);

  static const Duration fast = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 280);
  static const Duration emphasizedDuration = Duration(milliseconds: 340);
}

/// Material 3 Shared-Axis X route transition with subtle scale and fade.
Route<T> buildMaterialYouRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 320),
    reverseTransitionDuration: const Duration(milliseconds: 240),
    pageBuilder: (context, animation, secondaryAnimation) => page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: AppMotion.emphasizedDecelerate,
        reverseCurve: AppMotion.emphasizedAccelerate,
      );
      final slide = Tween<Offset>(
        begin: const Offset(0.07, 0),
        end: Offset.zero,
      ).animate(curved);
      final scale = Tween<double>(begin: 0.97, end: 1.0).animate(curved);
      final fade = Tween<double>(begin: 0.0, end: 1.0).animate(curved);

      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: slide,
          child: ScaleTransition(scale: scale, child: child),
        ),
      );
    },
  );
}

/// Tactile press-down scale feedback that does not participate in the
/// GestureArena so child InkWells and buttons keep full tap semantics.
class TactilePressScale extends StatefulWidget {
  const TactilePressScale({
    super.key,
    required this.child,
    this.pressedScale = 0.94,
    this.enabled = true,
  });

  final Widget child;
  final double pressedScale;
  final bool enabled;

  @override
  State<TactilePressScale> createState() => _TactilePressScaleState();
}

class _TactilePressScaleState extends State<TactilePressScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    if (!mounted) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: widget.enabled ? (_) => _setPressed(true) : null,
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: (widget.enabled && _pressed) ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Smoothly expands/collapses conditional content with height + fade + tiny slide.
class SmoothExpand extends StatelessWidget {
  const SmoothExpand({
    super.key,
    required this.show,
    required this.child,
    this.duration = AppMotion.medium,
  });

  final bool show;
  final Widget child;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return AnimatedSize(
      duration: duration,
      curve: AppMotion.emphasizedDecelerate,
      alignment: Alignment.topCenter,
      clipBehavior: Clip.hardEdge,
      child: AnimatedSwitcher(
        duration: AppMotion.fast,
        switchInCurve: AppMotion.emphasizedDecelerate,
        switchOutCurve: AppMotion.emphasizedAccelerate,
        transitionBuilder: (widget, animation) {
          final slide = Tween<Offset>(
            begin: const Offset(0, -0.04),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: slide, child: widget),
          );
        },
        child: show
            ? KeyedSubtree(key: const ValueKey<bool>(true), child: child)
            : const SizedBox.shrink(key: ValueKey<bool>(false)),
      ),
    );
  }
}

/// Finite staggered entrance animation for list items and cards.
class StaggeredEntrance extends StatelessWidget {
  const StaggeredEntrance({
    super.key,
    required this.index,
    required this.child,
  });

  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final clampedIndex = index.clamp(0, 6);
    final duration = Duration(milliseconds: 240 + (clampedIndex * 45));
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: duration,
      curve: AppMotion.emphasizedDecelerate,
      child: child,
      builder: (context, value, widget) {
        return Opacity(
          opacity: value,
          child: Transform.translate(
            offset: Offset(0, 10 * (1.0 - value)),
            child: widget,
          ),
        );
      },
    );
  }
}

/// Segment descriptor for [SlidingPillBar].
class SlidingPillSegment {
  const SlidingPillSegment({
    required this.label,
    required this.onTap,
    this.connectedDot = false,
  });

  final String label;
  final bool connectedDot;
  final VoidCallback onTap;
}

/// Material You pill switcher with a physically sliding active thumb.
class SlidingPillBar extends StatelessWidget {
  const SlidingPillBar({
    super.key,
    required this.segments,
    required this.selectedIndex,
    this.enabled = true,
  });

  final List<SlidingPillSegment> segments;
  final int selectedIndex;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final count = segments.length;
    if (count == 0) return const SizedBox.shrink();
    final safeIndex = selectedIndex.clamp(0, count - 1);
    final alignX = count == 1 ? 0.0 : -1.0 + (2.0 * safeIndex / (count - 1));

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(999),
      ),
      child: SizedBox(
        height: 36,
        child: Stack(
          children: <Widget>[
            AnimatedAlign(
              alignment: Alignment(alignX, 0),
              duration: const Duration(milliseconds: 300),
              curve: AppMotion.emphasizedDecelerate,
              child: FractionallySizedBox(
                widthFactor: 1 / count,
                child: AnimatedContainer(
                  duration: AppMotion.medium,
                  curve: AppMotion.emphasized,
                  height: 36,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
            Row(
              children: <Widget>[
                for (var i = 0; i < count; i++)
                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: enabled ? segments[i].onTap : null,
                        child: SizedBox(
                          height: 36,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              AnimatedSize(
                                duration: AppMotion.fast,
                                curve: AppMotion.emphasizedDecelerate,
                                child: segments[i].connectedDot
                                    ? Padding(
                                        padding: const EdgeInsets.only(
                                          right: 6,
                                        ),
                                        child: AnimatedScale(
                                          scale: 1.0,
                                          duration: AppMotion.fast,
                                          curve: AppMotion.emphasizedDecelerate,
                                          child: Container(
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: scheme.primary,
                                            ),
                                          ),
                                        ),
                                      )
                                    : const SizedBox.shrink(),
                              ),
                              Flexible(
                                child: AnimatedDefaultTextStyle(
                                  duration: const Duration(milliseconds: 220),
                                  curve: AppMotion.emphasized,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: DefaultTextStyle.of(context).style
                                      .merge(
                                        TextStyle(
                                          fontSize: 13,
                                          fontWeight: i == safeIndex
                                              ? FontWeight.w700
                                              : FontWeight.w500,
                                          color: i == safeIndex
                                              ? scheme.onPrimaryContainer
                                              : scheme.onSurfaceVariant,
                                        ),
                                      ),
                                  child: Text(segments[i].label),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

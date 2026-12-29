import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/workspace_models.dart';
import '../theme/gowhere_theme.dart';

class SlidingPillOption<T> {
  const SlidingPillOption({
    required this.value,
    required this.label,
    this.icon,
  });

  final T value;
  final String label;
  final IconData? icon;
}

class SlidingPillToggle<T> extends StatelessWidget {
  const SlidingPillToggle({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
    this.height = 44,
    this.compact = false,
  });

  final List<SlidingPillOption<T>> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final double height;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final selectedIndex = options
        .indexWhere((option) => option.value == selected)
        .clamp(0, options.length - 1);
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 100);

    final inset = compact ? 3.0 : 0.0;
    return SizedBox(
      height: height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = (constraints.maxWidth - 6) / options.length;
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned.fill(
                top: inset,
                bottom: inset,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: GoWhereColors.sand,
                    borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                    border: Border.all(color: GoWhereColors.hairline),
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: duration,
                curve: Curves.easeOutCubic,
                left: 3 + segmentWidth * selectedIndex,
                top: inset + 3,
                bottom: inset + 3,
                width: segmentWidth,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: GoWhereColors.card,
                    borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                    border: Border.all(
                      color: GoWhereColors.hairline,
                      width: 0.75,
                    ),
                  ),
                ),
              ),
              Row(
                children: [
                  for (var i = 0; i < options.length; i += 1)
                    Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () {
                          final next = options[i].value;
                          if (next == selected) return;
                          HapticFeedback.selectionClick();
                          onChanged(next);
                        },
                        child: Center(
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (options[i].icon != null) ...[
                                Icon(
                                  options[i].icon,
                                  size: 16,
                                  color: i == selectedIndex
                                      ? GoWhereColors.primary
                                      : GoWhereColors.muted,
                                ),
                                const SizedBox(width: 6),
                              ],
                              Flexible(
                                child: Text(
                                  options[i].label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: i == selectedIndex
                                        ? GoWhereColors.primary
                                        : GoWhereColors.muted,
                                    fontSize: 13.5,
                                    fontWeight: i == selectedIndex
                                        ? FontWeight.w700
                                        : FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class DashedDivider extends StatelessWidget {
  const DashedDivider({
    super.key,
    this.color = GoWhereColors.hairline,
    this.dashWidth = 5,
    this.dashGap = 4,
    this.height = 1,
  });

  final Color color;
  final double dashWidth;
  final double dashGap;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      height: height,
      child: CustomPaint(
        painter: _DashedLinePainter(
          color: color,
          dashWidth: dashWidth,
          dashGap: dashGap,
          strokeWidth: height,
        ),
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter({
    required this.color,
    required this.dashWidth,
    required this.dashGap,
    required this.strokeWidth,
  });

  final Color color;
  final double dashWidth;
  final double dashGap;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..style = PaintingStyle.stroke;
    final y = size.height / 2;
    var x = 0.0;
    while (x < size.width) {
      final endX = (x + dashWidth).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, y), Offset(endX, y), paint);
      x += dashWidth + dashGap;
    }
  }

  @override
  bool shouldRepaint(_DashedLinePainter oldDelegate) {
    return oldDelegate.color != color ||
        oldDelegate.dashWidth != dashWidth ||
        oldDelegate.dashGap != dashGap ||
        oldDelegate.strokeWidth != strokeWidth;
  }
}

class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.pressedScale = 0.985,
  });

  final Widget child;
  final double pressedScale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: !disableAnimations && _pressed ? widget.pressedScale : 1.0,
        duration: disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 110),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

String dishVerdictLabel(String verdict) => switch (verdict) {
  'loved' => 'Loved',
  'skip' => 'Skip',
  _ => 'Liked',
};

class DishVerdictPill extends StatelessWidget {
  const DishVerdictPill({super.key, required this.dish});

  final VisitDish dish;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = switch (dish.verdict) {
      'loved' => (GoWhereColors.sageTint, GoWhereColors.onSageTint),
      'skip' => (GoWhereColors.redTint, GoWhereColors.onRedTint),
      _ => (GoWhereColors.amberTint, GoWhereColors.onAmberTint),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(GoWhereRadii.pill),
      ),
      child: Text(
        '${dish.name} · ${dishVerdictLabel(dish.verdict)}',
        style: TextStyle(
          color: foreground,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/gowhere_theme.dart';
import 'crow_mascot.dart';

class FloatingNavDock extends StatelessWidget {
  const FloatingNavDock({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.onAddPressed,
    this.showCrowPeek = false,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback? onAddPressed;
  final bool showCrowPeek;

  static const List<_DockItemSpec> _items = [
    _DockItemSpec(
      label: 'Board',
      icon: Icons.view_agenda_outlined,
      selectedIcon: Icons.view_agenda_rounded,
    ),
    _DockItemSpec(
      label: 'Map',
      icon: Icons.map_outlined,
      selectedIcon: Icons.map_rounded,
    ),
    _DockItemSpec(
      label: 'Diary',
      icon: Icons.receipt_long_outlined,
      selectedIcon: Icons.receipt_long_rounded,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final duration = disableAnimations
        ? Duration.zero
        : const Duration(milliseconds: 100);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (showCrowPeek &&
                selectedIndex == 0 &&
                !disableAnimations &&
                ModalRoute.isCurrentOf(context) == true)
              const Positioned(
                left: 22,
                bottom: 54,
                child: IgnorePointer(
                  child: CrowMascot(
                    size: 70,
                    mood: CrowMood.peeking,
                    interactive: false,
                  ),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: Container(
                    height: 54,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    decoration: BoxDecoration(
                      color: GoWhereColors.card,
                      borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                      border: Border.all(color: GoWhereColors.hairline),
                      boxShadow: GoWhereTheme.ambientShadow,
                    ),
                    child: Row(
                      children: [
                        for (var i = 0; i < _items.length; i++)
                          Expanded(
                            child: _DockDestination(
                              spec: _items[i],
                              selected: selectedIndex == i,
                              duration: duration,
                              onTap: () {
                                if (selectedIndex == i) return;
                                HapticFeedback.selectionClick();
                                onSelect(i);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                DecoratedBox(
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: GoWhereTheme.ambientShadow,
                  ),
                  child: Material(
                    color: onAddPressed == null
                        ? GoWhereColors.primaryDisabled
                        : GoWhereColors.primary,
                    shape: const CircleBorder(),
                    child: InkWell(
                      customBorder: const CircleBorder(),
                      onTap: onAddPressed == null
                          ? null
                          : () {
                              HapticFeedback.lightImpact();
                              onAddPressed!();
                            },
                      child: const SizedBox.square(
                        dimension: 52,
                        child: Tooltip(
                          message: 'Add spot',
                          child: Icon(Icons.add_rounded, color: Colors.white),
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

class _DockDestination extends StatelessWidget {
  const _DockDestination({
    required this.spec,
    required this.selected,
    required this.duration,
    required this.onTap,
  });

  final _DockItemSpec spec;
  final bool selected;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final labelSize = MediaQuery.textScalerOf(context).scale(12);
    final showIcon = MediaQuery.sizeOf(context).width >= 200 + 9 * labelSize;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 5),
          decoration: BoxDecoration(
            color: selected ? GoWhereColors.mist : Colors.transparent,
            borderRadius: BorderRadius.circular(GoWhereRadii.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (showIcon) ...[
                Icon(
                  selected ? spec.selectedIcon : spec.icon,
                  size: 16,
                  color: selected ? GoWhereColors.primary : GoWhereColors.muted,
                ),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  spec.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: selected
                        ? GoWhereColors.primary
                        : GoWhereColors.muted,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DockItemSpec {
  const _DockItemSpec({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

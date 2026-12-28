import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/gowhere_theme.dart';

class FloatingNavDock extends StatelessWidget {
  const FloatingNavDock({
    super.key,
    required this.selectedIndex,
    required this.onSelect,
    required this.onAddPressed,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback? onAddPressed;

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
    final duration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 180);

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Container(
          height: 60,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: GoWhereColors.card,
            borderRadius: BorderRadius.circular(GoWhereRadii.pill),
            border: Border.all(color: GoWhereColors.hairline),
            boxShadow: const [
              BoxShadow(
                color: Color(0x1A1C2029),
                blurRadius: 20,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i += 1)
                Expanded(
                  child: _DockDestination(
                    spec: _items[i],
                    selected: selectedIndex == i,
                    duration: duration,
                    onTap: () {
                      if (selectedIndex != i) {
                        HapticFeedback.selectionClick();
                        onSelect(i);
                      }
                    },
                  ),
                ),
              const SizedBox(width: 6),
              Material(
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
                  child: const SizedBox(
                    width: 44,
                    height: 44,
                    child: Tooltip(
                      message: 'Add spot',
                      child: Icon(
                        Icons.add_rounded,
                        color: Colors.white,
                        size: 24,
                      ),
                    ),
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
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Center(
        child: AnimatedContainer(
          duration: duration,
          curve: Curves.easeOutCubic,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: selected ? GoWhereColors.mist : Colors.transparent,
            borderRadius: BorderRadius.circular(GoWhereRadii.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? spec.selectedIcon : spec.icon,
                size: 20,
                color: selected ? GoWhereColors.primary : GoWhereColors.muted,
              ),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  spec.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color:
                        selected ? GoWhereColors.primary : GoWhereColors.muted,
                    fontSize: 12.5,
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

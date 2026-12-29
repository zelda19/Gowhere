import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../models/workspace_models.dart';
import '../theme/gowhere_theme.dart';

class OutingFloatingPill extends StatelessWidget {
  const OutingFloatingPill({
    super.key,
    required this.outing,
    required this.goingCount,
    required this.remainingVotes,
    required this.winnerPlaceName,
    required this.isLiveListenable,
    required this.onTap,
  });

  final Outing outing;
  final int goingCount;
  final int remainingVotes;
  final String? winnerPlaceName;
  final ValueListenable<bool>? isLiveListenable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isLocked = outing.status == 'locked';
    final headline = isLocked
        ? 'Winner: ${winnerPlaceName ?? outing.title}'
        : outing.title;
    final summary = isLocked
        ? headline
        : '$headline · $goingCount going · $remainingVotes left';
    final pillRadius = BorderRadius.circular(GoWhereRadii.pill);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: pillRadius,
        boxShadow: GoWhereTheme.ambientShadow,
      ),
      child: Material(
        color: GoWhereColors.card,
        shape: StadiumBorder(side: BorderSide(color: GoWhereColors.hairline)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: SizedBox(
              height: 44,
              child: Row(
                children: [
                  _LiveDot(
                    isLiveListenable: isLiveListenable,
                    isLocked: isLocked,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      summary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    isLocked ? 'View →' : 'Decide →',
                    style: const TextStyle(
                      color: GoWhereColors.primaryActive,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LiveDot extends StatelessWidget {
  const _LiveDot({required this.isLiveListenable, required this.isLocked});

  final ValueListenable<bool>? isLiveListenable;
  final bool isLocked;

  @override
  Widget build(BuildContext context) {
    if (isLocked) {
      return const Icon(
        Icons.verified_rounded,
        size: 15,
        color: GoWhereColors.primary,
      );
    }
    if (isLiveListenable == null) {
      return const Icon(Icons.circle, size: 8, color: GoWhereColors.sage);
    }
    return ValueListenableBuilder<bool>(
      valueListenable: isLiveListenable!,
      builder: (context, isLive, _) => Semantics(
        label: isLive ? 'Live updates connected' : 'Live updates reconnecting',
        child: Icon(
          Icons.circle,
          size: 8,
          color: isLive ? GoWhereColors.sage : GoWhereColors.muted,
        ),
      ),
    );
  }
}

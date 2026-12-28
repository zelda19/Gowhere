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
    final meta = isLocked
        ? 'Poll locked · tap to view'
        : '$goingCount going · $remainingVotes left';

    return Material(
      color: isLocked ? GoWhereColors.mist : GoWhereColors.ink,
      borderRadius: BorderRadius.circular(GoWhereRadii.pill),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(GoWhereRadii.pill),
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Container(
          height: 46,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(GoWhereRadii.pill),
            border: Border.all(
              color: isLocked
                  ? GoWhereColors.primary
                  : GoWhereColors.ink.withValues(alpha: 0.9),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x221C2029),
                blurRadius: 16,
                offset: Offset(0, 6),
              ),
            ],
          ),
          child: Row(
            children: [
              _LiveDot(isLiveListenable: isLiveListenable, isLocked: isLocked),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  headline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isLocked ? GoWhereColors.ink : Colors.white,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isLocked
                      ? GoWhereColors.primary
                      : Colors.white.withValues(alpha: 0.8),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: isLocked ? GoWhereColors.primary : Colors.white70,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LiveDot extends StatelessWidget {
  const _LiveDot({
    required this.isLiveListenable,
    required this.isLocked,
  });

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
      return const Icon(
        Icons.circle,
        size: 8,
        color: GoWhereColors.sage,
      );
    }
    return ValueListenableBuilder<bool>(
      valueListenable: isLiveListenable!,
      builder: (context, isLive, _) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: (isLive ? GoWhereColors.sage : Colors.white)
                .withValues(alpha: isLive ? 0.22 : 0.14),
            borderRadius: BorderRadius.circular(GoWhereRadii.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.circle,
                size: 6,
                color: isLive ? const Color(0xFF4ADE80) : Colors.white70,
              ),
              const SizedBox(width: 4),
              Text(
                isLive ? 'Live' : 'Poll',
                style: TextStyle(
                  color: isLive ? const Color(0xFF4ADE80) : Colors.white70,
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

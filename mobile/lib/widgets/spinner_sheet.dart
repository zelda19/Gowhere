import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../theme/gowhere_theme.dart';
import 'crow_mascot.dart';
import 'share_card_sheet.dart';

Future<Place?> showSpinnerSheet({
  required BuildContext context,
  required List<Place> candidates,
}) {
  return showModalBottomSheet<Place>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    sheetAnimationStyle: GoWhereTheme.sheetAnimation(context),
    backgroundColor: GoWhereColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(GoWhereRadii.sheet),
      ),
    ),
    builder: (ctx) => SafeArea(
      top: false,
      child: SingleChildScrollView(
        child: _SpinnerSheetBody(candidates: candidates),
      ),
    ),
  );
}

class _SpinnerSheetBody extends StatefulWidget {
  const _SpinnerSheetBody({required this.candidates});

  final List<Place> candidates;

  @override
  State<_SpinnerSheetBody> createState() => _SpinnerSheetBodyState();
}

class _SpinnerSheetBodyState extends State<_SpinnerSheetBody> {
  final math.Random _random = math.Random();
  Timer? _timer;
  int _index = 0;
  bool _spinning = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_started) {
      _started = true;
      _startSpin();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startSpin() {
    _timer?.cancel();
    final pool = widget.candidates;
    if (pool.isEmpty) return;

    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    if (disableAnimations || pool.length == 1) {
      setState(() {
        _index = _random.nextInt(pool.length);
        _spinning = false;
      });
      HapticFeedback.mediumImpact();
      return;
    }

    setState(() => _spinning = true);
    const totalSteps = 14;
    var step = 0;

    void scheduleNext() {
      step += 1;
      if (!mounted) return;
      setState(() {
        _index = (_index + 1 + _random.nextInt(pool.length)) % pool.length;
      });

      if (step >= totalSteps) {
        setState(() => _spinning = false);
        HapticFeedback.mediumImpact();
        return;
      }

      HapticFeedback.selectionClick();
      final delayMs = 55 + ((step * step) * 0.85).round();
      _timer = Timer(Duration(milliseconds: delayMs), scheduleNext);
    }

    _timer = Timer(const Duration(milliseconds: 60), scheduleNext);
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final current = widget.candidates[_index % widget.candidates.length];
    final budgetText = budgetLabels[current.budgetTier] ?? 'Budget';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: GoWhereColors.hairline,
                borderRadius: BorderRadius.circular(GoWhereRadii.pill),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Center(
            child: CrowMascot(
              size: 160,
              pose: _spinning ? CrowPose.sitting : CrowPose.standing,
              mood: !_spinning
                  ? CrowMood.happy
                  : current.boardMode == BoardMode.trip
                  ? CrowMood.looking
                  : CrowMood.thinking,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _spinning ? 'Picking for you...' : 'Tonight is...',
            textAlign: TextAlign.center,
            style: textTheme.titleMedium?.copyWith(color: GoWhereColors.muted),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: GoWhereColors.mist,
              borderRadius: BorderRadius.circular(GoWhereRadii.card),
              border: Border.all(
                color: _spinning
                    ? GoWhereColors.hairline
                    : GoWhereColors.primary,
                width: _spinning ? 1 : 1.5,
              ),
            ),
            child: Column(
              children: [
                Text(
                  current.name,
                  textAlign: TextAlign.center,
                  style: textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Chip(label: Text(budgetText)),
                    if (current.estCostPhp != null)
                      Chip(label: Text('~${current.estCostPhp} PHP/person')),
                  ],
                ),
                if (current.tags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    current.tags.join(' · '),
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium,
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _spinning ? null : _startSpin,
                  child: const Text('Spin again'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton(
                  onPressed: _spinning
                      ? null
                      : () => Navigator.of(context).pop(current),
                  child: const Text('View spot'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          TextButton.icon(
            onPressed: _spinning
                ? null
                : () => showShareCardSheet(
                    context: context,
                    sheet: ShareCardSheet.winner(place: current),
                  ),
            icon: const Icon(Icons.ios_share_rounded, size: 18),
            label: const Text('Share card'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }
}

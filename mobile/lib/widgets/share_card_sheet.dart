import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../theme/gowhere_theme.dart';
import '../utils/diary_stats.dart';
import 'editorial_ui.dart';
import 'place_card.dart';

const String _shareFooter = 'gowhere-six.vercel.app';

Future<void> showShareCardSheet({
  required BuildContext context,
  required ShareCardSheet sheet,
}) {
  return showModalBottomSheet<void>(
    context: context,
    sheetAnimationStyle: GoWhereTheme.sheetAnimation(context),
    isScrollControlled: true,
    backgroundColor: GoWhereColors.canvas,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(GoWhereRadii.sheet),
      ),
    ),
    builder: (ctx) => sheet,
  );
}

enum _ShareCardVariant { winner, billOut }

class ShareCardSheet extends StatefulWidget {
  const ShareCardSheet.winner({
    super.key,
    required Place this.place,
  })  : _variant = _ShareCardVariant.winner,
        mode = null,
        visitedCount = 0,
        avgText = '',
        wantToTryCount = 0,
        topSpots = const [];

  const ShareCardSheet.billOut({
    super.key,
    required BoardMode this.mode,
    required this.visitedCount,
    required this.avgText,
    required this.wantToTryCount,
    required this.topSpots,
  })  : _variant = _ShareCardVariant.billOut,
        place = null;

  final _ShareCardVariant _variant;
  final Place? place;
  final BoardMode? mode;
  final int visitedCount;
  final String avgText;
  final int wantToTryCount;
  final List<DiaryEntry> topSpots;

  @override
  State<ShareCardSheet> createState() => _ShareCardSheetState();
}

class _ShareCardSheetState extends State<ShareCardSheet> {
  final GlobalKey _boundaryKey = GlobalKey();
  bool _sharing = false;
  String? _error;

  String get _shareText => switch (widget._variant) {
        _ShareCardVariant.winner =>
          "We're going to ${widget.place!.name}! Decided on CroWhere.",
        _ShareCardVariant.billOut =>
          'My ${widget.mode!.label.toLowerCase()} diary on CroWhere.',
      };

  Future<void> _share() async {
    final boundary = _boundaryKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) return;
    setState(() {
      _sharing = true;
      _error = null;
    });
    try {
      final image = await boundary.toImage(pixelRatio: 3.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      if (bytes == null) {
        throw const FileSystemException('Could not encode card image.');
      }
      final file = File('${Directory.systemTemp.path}/gowhere_card.png');
      await file.writeAsBytes(bytes.buffer.asUint8List(), flush: true);
      HapticFeedback.lightImpact();
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], text: _shareText),
      );
    } on FileSystemException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } on PlatformException catch (e) {
      if (mounted) setState(() => _error = e.message ?? 'Could not share.');
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.9,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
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
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Share card',
                      style: textTheme.headlineMedium?.copyWith(fontSize: 22),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Center(
                child: RepaintBoundary(
                  key: _boundaryKey,
                  child: SizedBox(
                    width: 320,
                    child: widget._variant == _ShareCardVariant.winner
                        ? _WinnerCard(place: widget.place!)
                        : _BillOutCard(
                            mode: widget.mode!,
                            visitedCount: widget.visitedCount,
                            avgText: widget.avgText,
                            wantToTryCount: widget.wantToTryCount,
                            topSpots: widget.topSpots.take(3).toList(),
                          ),
                  ),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: GoWhereColors.error,
                    fontSize: 13,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _sharing ? null : _share,
                icon: _sharing
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Icon(Icons.ios_share_rounded, size: 18),
                label: const Text('Share card'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CardShell extends StatelessWidget {
  const _CardShell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: GoWhereColors.card,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GoWhereColors.hairline),
        boxShadow: const [
          BoxShadow(
            color: Color(0x141C2029),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _MonoLabel extends StatelessWidget {
  const _MonoLabel(this.text, {this.color = GoWhereColors.muted});

  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: TextStyle(
        fontFamily: 'monospace',
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.4,
        color: color,
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return const Column(
      children: [
        DashedDivider(),
        SizedBox(height: 10),
        Center(child: _MonoLabel(_shareFooter)),
      ],
    );
  }
}

class _WinnerCard extends StatelessWidget {
  const _WinnerCard({required this.place});

  final Place place;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasPhoto = place.imageUrl != null && place.imageUrl!.isNotEmpty;

    return _CardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              _MonoLabel('CROWHERE', color: GoWhereColors.primary),
              Spacer(),
              Icon(Icons.location_on_rounded,
                  size: 16, color: GoWhereColors.primary),
            ],
          ),
          const SizedBox(height: 14),
          const _MonoLabel("WE'RE GOING TO"),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: hasPhoto
                  ? Image.network(
                      place.imageUrl!,
                      fit: BoxFit.cover,
                      cacheWidth: 900,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) =>
                          MonogramStamp(name: place.name, mode: place.boardMode),
                    )
                  : MonogramStamp(name: place.name, mode: place.boardMode),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            place.name,
            style: textTheme.headlineMedium?.copyWith(fontSize: 26),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: GoWhereColors.sand,
                  borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                ),
                child: Text(
                  budgetLabels[place.budgetTier] ?? 'Budget',
                  style: const TextStyle(
                    color: GoWhereColors.ink,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              if (place.tags.isNotEmpty)
                Text(
                  place.tags.take(3).join(' · '),
                  style: textTheme.bodySmall,
                ),
            ],
          ),
          const SizedBox(height: 16),
          const _Footer(),
        ],
      ),
    );
  }
}

class _BillOutCard extends StatelessWidget {
  const _BillOutCard({
    required this.mode,
    required this.visitedCount,
    required this.avgText,
    required this.wantToTryCount,
    required this.topSpots,
  });

  final BoardMode mode;
  final int visitedCount;
  final String avgText;
  final int wantToTryCount;
  final List<DiaryEntry> topSpots;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    Widget stat(String value, String label, Color color) {
      return Expanded(
        child: Column(
          children: [
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.headlineMedium?.copyWith(
                fontSize: 26,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(label, style: textTheme.bodySmall),
          ],
        ),
      );
    }

    return _CardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: _MonoLabel(
              'BILL OUT · ${mode.label.toUpperCase()} DIARY',
              color: GoWhereColors.ink,
            ),
          ),
          const SizedBox(height: 12),
          const DashedDivider(),
          const SizedBox(height: 14),
          Row(
            children: [
              stat('$visitedCount', 'Visited', GoWhereColors.sage),
              stat(avgText, 'Avg ★', GoWhereColors.star),
              stat('$wantToTryCount', 'Want to try', GoWhereColors.primary),
            ],
          ),
          const SizedBox(height: 14),
          const DashedDivider(),
          const SizedBox(height: 10),
          if (topSpots.isEmpty)
            Text(
              'No rated spots yet.',
              textAlign: TextAlign.center,
              style: textTheme.bodySmall,
            )
          else
            for (var i = 0; i < topSpots.length; i += 1)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    _MonoLabel('${i + 1}.', color: GoWhereColors.ink),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        topSpots[i].place.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleLarge?.copyWith(fontSize: 15),
                      ),
                    ),
                    Text(
                      '★ ${topSpots[i].visit.rating ?? '-'}',
                      style: const TextStyle(
                        color: GoWhereColors.star,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
          const SizedBox(height: 12),
          const _Footer(),
        ],
      ),
    );
  }
}

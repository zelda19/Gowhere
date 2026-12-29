import 'dart:async';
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
import '../utils/external_url_policy.dart';
import 'editorial_ui.dart';
import 'place_card.dart';

const String _shareFooter = 'gowhere-six.vercel.app';
const String _tempDirPrefix = 'gowhere_card_';

Future<void> _pruneStaleTempShareDirs() async {
  try {
    final cutoff = DateTime.now().subtract(const Duration(minutes: 5));
    await for (final entity in Directory.systemTemp.list()) {
      if (entity is Directory &&
          entity.path
              .split(Platform.pathSeparator)
              .last
              .startsWith(_tempDirPrefix)) {
        final stat = await entity.stat();
        if (stat.modified.isBefore(cutoff)) {
          await entity.delete(recursive: true);
        }
      }
    }
  } catch (_) {
    // Non-fatal temp cleanup.
  }
}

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
  const ShareCardSheet.winner({super.key, required Place this.place})
    : _variant = _ShareCardVariant.winner,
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
  }) : _variant = _ShareCardVariant.billOut,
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
  String? _savedPath;

  String get _shareText => switch (widget._variant) {
    _ShareCardVariant.winner =>
      "We're going to ${widget.place!.name}! Decided on GoWhere.",
    _ShareCardVariant.billOut =>
      'My ${widget.mode!.label.toLowerCase()} diary on GoWhere.',
  };

  Future<Uint8List> _renderPngBytes() async {
    final boundary = _boundaryKey.currentContext?.findRenderObject();
    if (boundary is! RenderRepaintBoundary) {
      throw const FileSystemException('Could not capture card preview.');
    }
    final image = await boundary.toImage(pixelRatio: 3.0);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (bytes == null) {
      throw const FileSystemException('Could not encode card image.');
    }
    return bytes.buffer.asUint8List();
  }

  Future<void> _share() async {
    setState(() {
      _sharing = true;
      _error = null;
      _savedPath = null;
    });

    Directory? tempDir;
    try {
      unawaited(_pruneStaleTempShareDirs());
      final pngBytes = await _renderPngBytes();
      tempDir = await Directory.systemTemp.createTemp(_tempDirPrefix);
      final file = File(
        '${tempDir.path}/gowhere_${DateTime.now().microsecondsSinceEpoch}.png',
      );
      await file.writeAsBytes(pngBytes, flush: true);
      HapticFeedback.lightImpact();

      final result = await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path)], text: _shareText),
      );
      if (result.status == ShareResultStatus.dismissed &&
          tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
        tempDir = null;
      }
    } on FileSystemException {
      if (mounted) {
        setState(() => _error = 'Could not prepare image for sharing.');
      }
    } on PlatformException {
      if (mounted) setState(() => _error = 'Could not open share sheet.');
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not share card right now.');
    } finally {
      if (tempDir != null) {
        final dirToDelete = tempDir;
        if (Platform.isAndroid) {
          // Allow Android sharesheet FileProvider to finish reading before removal.
          Future<void>.delayed(const Duration(seconds: 60), () {
            if (dirToDelete.existsSync()) {
              unawaited(dirToDelete.delete(recursive: true));
            }
          });
        } else {
          unawaited(dirToDelete.delete(recursive: true));
        }
      }
      if (mounted) setState(() => _sharing = false);
    }
  }

  Future<void> _savePngLinux() async {
    setState(() {
      _sharing = true;
      _error = null;
      _savedPath = null;
    });
    try {
      final pngBytes = await _renderPngBytes();
      final home = Platform.environment['HOME'];
      if (home == null || home.isEmpty) {
        throw const FileSystemException('Home directory unavailable.');
      }
      final picturesDir = Directory('$home/Pictures');
      final targetDir = picturesDir.existsSync()
          ? picturesDir
          : Directory('$home/Downloads').existsSync()
          ? Directory('$home/Downloads')
          : Directory(home);
      final fileName =
          'gowhere_card_${DateTime.now().millisecondsSinceEpoch}.png';
      final file = File('${targetDir.path}/$fileName');
      await file.writeAsBytes(pngBytes, flush: true);
      if (mounted) setState(() => _savedPath = file.path);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save PNG image.');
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
              if (_savedPath != null) ...[
                const SizedBox(height: 10),
                Text(
                  'Saved to $_savedPath',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: GoWhereColors.onSageTint,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              if (Platform.isLinux)
                ElevatedButton.icon(
                  onPressed: _sharing ? null : _savePngLinux,
                  icon: _sharing
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.download_rounded, size: 18),
                  label: const Text('Save PNG'),
                )
              else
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
    final safeImage = ExternalUrlPolicy.validateImageUrl(place.imageUrl);

    return _CardShell(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Row(
            children: [
              _MonoLabel('GOWHERE', color: GoWhereColors.primary),
              Spacer(),
              Icon(
                Icons.location_on_rounded,
                size: 16,
                color: GoWhereColors.primary,
              ),
            ],
          ),
          const SizedBox(height: 14),
          const _MonoLabel("WE'RE GOING TO"),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: AspectRatio(
              aspectRatio: 4 / 3,
              child: safeImage != null
                  ? Image.network(
                      safeImage.toString(),
                      fit: BoxFit.cover,
                      cacheWidth: 900,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => MonogramStamp(
                        name: place.name,
                        mode: place.boardMode,
                      ),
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
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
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

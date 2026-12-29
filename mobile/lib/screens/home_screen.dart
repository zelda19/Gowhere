import 'package:material_ui/material_ui.dart';

import '../models/workspace_models.dart';
import '../services/gowhere_api.dart';
import '../services/local_store.dart';
import '../theme/gowhere_theme.dart';
import '../utils/share_intent.dart';
import '../widgets/crow_mascot.dart';
import '../widgets/editorial_ui.dart';
import 'workspace_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.api, required this.localStore});

  final GoWhereApi api;
  final LocalStore localStore;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final TextEditingController _boardNameController = TextEditingController();
  final TextEditingController _memberNameController = TextEditingController();
  final TextEditingController _joinController = TextEditingController();
  final ShareIntentBridge _shareIntentBridge = ShareIntentBridge();
  final _scroll = ScrollController();

  List<RecentBoard> _recentBoards = const [];
  bool _joinSelected = false;
  bool _creating = false;
  String? _createError;
  String? _joinError;

  @override
  void initState() {
    super.initState();
    _initHome();
  }

  Future<void> _initHome() async {
    await _loadRecentBoards();
    _shareIntentBridge.listen(_handleSharedText);
    final initial = await _shareIntentBridge.getInitialSharedText();
    if (initial != null && mounted) {
      await _handleSharedText(initial);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _shareIntentBridge.dispose();
    _boardNameController.dispose();
    _memberNameController.dispose();
    _joinController.dispose();
    super.dispose();
  }

  Future<void> _handleSharedText(String raw) async {
    final draft = parseSharedText(raw);
    if (!mounted) return;

    if (draft.shareCode != null) {
      await _openWorkspace(draft.shareCode!);
      return;
    }

    if (!draft.hasSpotData) return;

    final boards = await widget.localStore.readRecentBoards();
    if (!mounted) return;
    if (boards.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Create or open a board first to save shared spots.'),
        ),
      );
      return;
    }

    if (boards.length == 1) {
      await _openWorkspace(boards.first.shareCode, initialSharedSpot: draft);
      return;
    }

    final picked = await showModalBottomSheet<RecentBoard>(
      context: context,
      sheetAnimationStyle: GoWhereTheme.sheetAnimation(context),
      backgroundColor: GoWhereColors.card,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(GoWhereRadii.sheet),
        ),
      ),
      builder: (ctx) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Save shared spot to...',
                style: Theme.of(ctx).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              for (final board in boards)
                ListTile(
                  title: Text(board.name),
                  subtitle: Text(board.shareCode),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(ctx).pop(board),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) {
      await _openWorkspace(picked.shareCode, initialSharedSpot: draft);
    }
  }

  Future<void> _loadRecentBoards() async {
    final boards = await widget.localStore.readRecentBoards();
    if (!mounted) return;
    setState(() => _recentBoards = boards);
  }

  Future<void> _forgetBoard(RecentBoard board) async {
    await widget.localStore.forgetBoard(board.shareCode);
    await _loadRecentBoards();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Removed ${board.name} from this device.')),
    );
  }

  Future<void> _createBoard() async {
    final boardName = _boardNameController.text.trim();
    final memberName = _memberNameController.text.trim();

    if (boardName.isEmpty || memberName.isEmpty) {
      setState(() {
        _createError = 'Enter both a board name and your name.';
      });
      return;
    }

    setState(() {
      _creating = true;
      _createError = null;
    });

    try {
      final result = await widget.api.createWorkspace(
        name: boardName,
        displayName: memberName,
      );
      await widget.localStore.writeSession(
        result.workspace.shareCode,
        StoredMemberSession(
          workspaceId: result.workspace.id,
          memberId: result.member.id,
        ),
      );
      await widget.localStore.upsertRecentBoard(
        RecentBoard(
          shareCode: result.workspace.shareCode,
          name: result.workspace.name,
          memberName: result.member.displayName,
          visitedAt: DateTime.now().toIso8601String(),
        ),
      );
      if (!mounted) return;
      _boardNameController.clear();
      _memberNameController.clear();
      await _openWorkspace(result.workspace.shareCode);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _createError = e.message);
    } finally {
      if (mounted) {
        setState(() => _creating = false);
      }
    }
  }

  Future<void> _joinBoard() async {
    final code = extractShareCode(_joinController.text);
    if (code == null) {
      setState(() {
        _joinError = 'Paste a valid /w/ link or share code.';
      });
      return;
    }
    setState(() => _joinError = null);
    _joinController.clear();
    await _openWorkspace(code);
  }

  Future<void> _openWorkspace(
    String shareCode, {
    SharedSpotDraft? initialSharedSpot,
  }) async {
    final page = WorkspaceScreen(
      shareCode: shareCode,
      api: widget.api,
      localStore: widget.localStore,
      initialSharedSpot: initialSharedSpot,
    );
    await Navigator.of(context).push(
      MediaQuery.disableAnimationsOf(context)
          ? PageRouteBuilder<void>(
              pageBuilder: (_, _, _) => page,
              transitionDuration: Duration.zero,
              reverseTransitionDuration: Duration.zero,
            )
          : MaterialPageRoute<void>(builder: (_) => page),
    );
    await _loadRecentBoards();
  }

  InputDecoration _inputDecoration(String label, String hint) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      filled: true,
      fillColor: GoWhereColors.canvas,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GoWhereRadii.button),
        borderSide: const BorderSide(color: GoWhereColors.hairline),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GoWhereRadii.button),
        borderSide: const BorderSide(color: GoWhereColors.hairline),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(GoWhereRadii.button),
        borderSide: const BorderSide(color: GoWhereColors.primary, width: 1.5),
      ),
    );
  }

  String? _relativeTime(String timestamp) {
    final visitedAt = DateTime.tryParse(timestamp);
    if (visitedAt == null) return null;
    final elapsed = DateTime.now().difference(visitedAt);
    if (elapsed.inDays > 0) return '${elapsed.inDays}d ago';
    if (elapsed.inHours > 0) return '${elapsed.inHours}h ago';
    if (elapsed.inMinutes > 0) return '${elapsed.inMinutes}m ago';
    return 'Just now';
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final hasRecent = _recentBoards.isNotEmpty;
    final screen = MediaQuery.sizeOf(context);
    final compact =
        screen.height < 720 ||
        screen.width < 350 ||
        MediaQuery.textScalerOf(context).scale(16) > 20;
    // Reserve room for the header, board form and phone insets.
    final crowSize = compact
        ? 160.0
        : (screen.height - 548).clamp(176.0, 224.0);
    final topPadding = compact ? 12.0 : 24.0;
    final error = _joinSelected ? _joinError : _createError;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            controller: _scroll,
            padding: EdgeInsets.fromLTRB(16, topPadding, 16, compact ? 16 : 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: GoWhereColors.mist,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: const CrowMarkIcon(size: 36),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text('CroWhere', style: text.headlineMedium),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: GoWhereColors.sand,
                          borderRadius: BorderRadius.circular(
                            GoWhereRadii.pill,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          child: Text('No login needed', style: text.bodySmall),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: ListenableBuilder(
                      listenable: _scroll,
                      builder: (context, child) => TickerMode(
                        enabled:
                            !_scroll.hasClients ||
                            _scroll.offset < topPadding + 56 + crowSize,
                        child: child!,
                      ),
                      child: CrowMascot(size: crowSize, togglePoseOnTap: true),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    hasRecent
                        ? 'Pick up where you left off.'
                        : "Can't decide where to go?",
                    style: text.headlineLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    hasRecent
                        ? 'Shared boards and solo diaries, ready in one tap.'
                        : 'Save spots for yourself or share a board with friends.',
                    style: text.bodyMedium,
                  ),
                  if (hasRecent) ...[
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('Recent boards', style: text.titleMedium),
                        Text(
                          '${_recentBoards.length} active',
                          style: GoWhereTheme.monoStyle(),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final board in _recentBoards) ...[
                      Card(
                        clipBehavior: Clip.antiAlias,
                        child: ListTile(
                          minTileHeight: 64,
                          onTap: () => _openWorkspace(board.shareCode),
                          title: Text(board.name, style: text.titleMedium),
                          subtitle: Text(
                            [
                              if (board.memberName.isNotEmpty)
                                'as ${board.memberName}',
                              ?_relativeTime(board.visitedAt),
                            ].join(' · '),
                            style: text.bodySmall,
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                tooltip: 'Remove board',
                                onPressed: () => _forgetBoard(board),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 20,
                                  color: GoWhereColors.muted,
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                  const SizedBox(height: 20),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SlidingPillToggle<bool>(
                            height: 52,
                            options: const [
                              SlidingPillOption(
                                value: false,
                                label: 'Create Board',
                              ),
                              SlidingPillOption(
                                value: true,
                                label: 'Join Code',
                              ),
                            ],
                            selected: _joinSelected,
                            onChanged: (join) =>
                                setState(() => _joinSelected = join),
                          ),
                          const SizedBox(height: 16),
                          if (_joinSelected)
                            TextField(
                              key: const ValueKey('join-code'),
                              controller: _joinController,
                              textInputAction: TextInputAction.go,
                              onSubmitted: (_) => _joinBoard(),
                              decoration: _inputDecoration(
                                'Board link or code',
                                'Paste /w/... link or share code',
                              ),
                            )
                          else ...[
                            TextField(
                              key: const ValueKey('board-name'),
                              controller: _boardNameController,
                              textInputAction: TextInputAction.next,
                              decoration: _inputDecoration(
                                'Board name',
                                'e.g. Weekend Food Spots',
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _memberNameController,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) {
                                if (!_creating) _createBoard();
                              },
                              decoration: _inputDecoration(
                                'Your name',
                                'Your name',
                              ),
                            ),
                          ],
                          if (error != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              error,
                              style: text.bodySmall?.copyWith(
                                color: GoWhereColors.error,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              shape: const StadiumBorder(),
                            ),
                            onPressed: _joinSelected
                                ? _joinBoard
                                : (_creating ? null : _createBoard),
                            child: !_joinSelected && _creating
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : Text(
                                    _joinSelected
                                        ? 'Open Board'
                                        : 'Create & Open Board',
                                  ),
                          ),
                        ],
                      ),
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

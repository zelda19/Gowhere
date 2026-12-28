import 'package:material_ui/material_ui.dart';

import '../models/workspace_models.dart';
import '../services/gowhere_api.dart';
import '../services/local_store.dart';
import '../theme/gowhere_theme.dart';
import '../utils/share_intent.dart';
import 'workspace_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.api,
    required this.localStore,
  });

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

  List<RecentBoard> _recentBoards = const [];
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
      await _openWorkspace(
        boards.first.shareCode,
        initialSharedSpot: draft,
      );
      return;
    }

    final picked = await showModalBottomSheet<RecentBoard>(
      context: context,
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
      await _openWorkspace(
        picked.shareCode,
        initialSharedSpot: draft,
      );
    }
  }

  Future<void> _loadRecentBoards() async {
    final boards = await widget.localStore.readRecentBoards();
    if (!mounted) return;
    setState(() => _recentBoards = boards);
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
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => WorkspaceScreen(
          shareCode: shareCode,
          api: widget.api,
          localStore: widget.localStore,
          initialSharedSpot: initialSharedSpot,
        ),
      ),
    );
    await _loadRecentBoards();
  }

  InputDecoration _inputDecoration(String hint) {
    return InputDecoration(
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

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          color: GoWhereColors.mist,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.location_on_rounded,
                          color: GoWhereColors.primary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text('GoWhere', style: textTheme.headlineMedium),
                    ],
                  ),
                  const SizedBox(height: 18),
                  Text(
                    "Can't decide where to go?",
                    style: textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Share a link, pick your name, filter what matters, and go.',
                    style: textTheme.bodyMedium?.copyWith(
                      fontSize: 15,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 22),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Create Board', style: textTheme.titleLarge),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _boardNameController,
                            textInputAction: TextInputAction.next,
                            decoration: _inputDecoration(
                              'e.g. Weekend Food Spots',
                            ),
                          ),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _memberNameController,
                            textInputAction: TextInputAction.done,
                            onSubmitted: (_) =>
                                _creating ? null : _createBoard(),
                            decoration: _inputDecoration('Your name'),
                          ),
                          if (_createError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _createError!,
                              style: const TextStyle(
                                color: GoWhereColors.error,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                          ElevatedButton(
                            onPressed: _creating ? null : _createBoard,
                            child: _creating
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text('Create Board'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Join a Board', style: textTheme.titleLarge),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _joinController,
                            textInputAction: TextInputAction.go,
                            onSubmitted: (_) => _joinBoard(),
                            decoration: _inputDecoration(
                              'Paste /w/... link or share code',
                            ),
                          ),
                          if (_joinError != null) ...[
                            const SizedBox(height: 8),
                            Text(
                              _joinError!,
                              style: const TextStyle(
                                color: GoWhereColors.error,
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: _joinBoard,
                            child: const Text('Open Board'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_recentBoards.isNotEmpty) ...[
                    const SizedBox(height: 22),
                    Text('Recent Boards', style: textTheme.titleLarge),
                    const SizedBox(height: 10),
                    for (final board in _recentBoards) ...[
                      Card(
                        child: ListTile(
                          minTileHeight: 56,
                          onTap: () => _openWorkspace(board.shareCode),
                          title: Text(
                            board.name,
                            style: textTheme.titleMedium,
                          ),
                          subtitle: Text(
                            board.memberName.isNotEmpty
                                ? 'as ${board.memberName} · ${board.shareCode}'
                                : board.shareCode,
                            style: textTheme.bodySmall,
                          ),
                          trailing: const Icon(
                            Icons.chevron_right_rounded,
                            color: GoWhereColors.muted,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

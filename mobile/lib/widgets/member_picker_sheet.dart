import 'package:material_ui/material_ui.dart';

import '../config/constants.dart';
import '../models/workspace_models.dart';
import '../services/gowhere_api.dart';
import '../theme/gowhere_theme.dart';

Color parseAvatarColor(String? hex, String seed) {
  if (hex != null && hex.startsWith('#') && hex.length == 7) {
    final value = int.tryParse(hex.substring(1), radix: 16);
    if (value != null) {
      return Color(0xFF000000 | value);
    }
  }
  var hash = 0;
  for (final code in seed.codeUnits) {
    hash = (hash * 31 + code) & 0x7FFFFFFF;
  }
  return avatarColors[hash % avatarColors.length];
}

Future<AuthSessionResult?> showMemberPickerSheet({
  required BuildContext context,
  required String shareCode,
  required List<Member> members,
  required GoWhereApi api,
  Member? activeMember,
  required bool canClose,
}) {
  return showModalBottomSheet<AuthSessionResult>(
    context: context,
    sheetAnimationStyle: GoWhereTheme.sheetAnimation(context),
    isScrollControlled: true,
    isDismissible: canClose,
    enableDrag: canClose,
    backgroundColor: GoWhereColors.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(GoWhereRadii.sheet),
      ),
    ),
    builder: (ctx) => _MemberPickerSheetBody(
      shareCode: shareCode,
      members: members,
      api: api,
      activeMember: activeMember,
      canClose: canClose,
    ),
  );
}

class _MemberPickerSheetBody extends StatefulWidget {
  const _MemberPickerSheetBody({
    required this.shareCode,
    required this.members,
    required this.api,
    required this.activeMember,
    required this.canClose,
  });

  final String shareCode;
  final List<Member> members;
  final GoWhereApi api;
  final Member? activeMember;
  final bool canClose;

  @override
  State<_MemberPickerSheetBody> createState() => _MemberPickerSheetBodyState();
}

class _MemberPickerSheetBodyState extends State<_MemberPickerSheetBody> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _recoveryController = TextEditingController();
  Member? _claimTarget;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _recoveryController.dispose();
    super.dispose();
  }

  Future<void> _joinAsNewMember() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Please enter your name.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final result = await widget.api.joinWorkspace(
        shareCode: widget.shareCode,
        displayName: name,
      );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }

  Future<void> _claimMember(Member member, {required bool legacyClaim}) async {
    final code = _recoveryController.text.trim();
    if (!legacyClaim && code.isEmpty) {
      setState(() => _error = 'Enter your recovery code.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final result = await widget.api.claimMember(
        shareCode: widget.shareCode,
        memberId: member.id,
        recoveryCode: legacyClaim ? null : code,
        legacyClaim: legacyClaim,
      );
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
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
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final claimTarget = _claimTarget;

    return PopScope(
      canPop: widget.canClose,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + bottomInset),
        child: SingleChildScrollView(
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
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Who are you?',
                      style: textTheme.headlineMedium,
                    ),
                  ),
                  if (widget.canClose)
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                      tooltip: 'Close',
                    )
                  else
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Back'),
                    ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                'Reclaim your profile with a recovery code or join as someone new.',
                style: textTheme.bodyMedium,
              ),
              if (widget.members.isNotEmpty) ...[
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: widget.members.map((member) {
                    final isCurrent = member.id == widget.activeMember?.id;
                    final isTargeted = member.id == claimTarget?.id;
                    final color = parseAvatarColor(
                      member.avatarColor,
                      member.displayName,
                    );
                    final initial = member.displayName.isNotEmpty
                        ? member.displayName.characters.first.toUpperCase()
                        : '?';

                    return InkWell(
                      onTap: () {
                        if (isCurrent && widget.canClose) {
                          Navigator.of(context).pop();
                          return;
                        }
                        setState(() {
                          _claimTarget = member;
                          _recoveryController.clear();
                          _error = null;
                        });
                      },
                      borderRadius: BorderRadius.circular(GoWhereRadii.pill),
                      child: Container(
                        constraints: const BoxConstraints(minHeight: 44),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: (isCurrent || isTargeted)
                              ? GoWhereColors.mist
                              : GoWhereColors.sand,
                          borderRadius: BorderRadius.circular(
                            GoWhereRadii.pill,
                          ),
                          border: Border.all(
                            color: (isCurrent || isTargeted)
                                ? GoWhereColors.primary
                                : GoWhereColors.hairline,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            CircleAvatar(
                              radius: 13,
                              backgroundColor: color,
                              child: Text(
                                initial,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              member.displayName,
                              style: const TextStyle(
                                color: GoWhereColors.ink,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
              if (claimTarget != null) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: GoWhereColors.canvas,
                    borderRadius: BorderRadius.circular(GoWhereRadii.card),
                    border: Border.all(color: GoWhereColors.hairline),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Sign in as ${claimTarget.displayName}',
                        style: textTheme.titleMedium,
                      ),
                      const SizedBox(height: 6),
                      if (claimTarget.hasCredential == false) ...[
                        Text(
                          'This profile predates recovery codes. Claim it once to protect it on this device.',
                          style: textTheme.bodySmall,
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          onPressed: _submitting
                              ? null
                              : () => _claimMember(
                                  claimTarget,
                                  legacyClaim: true,
                                ),
                          child: Text('Claim ${claimTarget.displayName}'),
                        ),
                      ] else ...[
                        TextField(
                          controller: _recoveryController,
                          textCapitalization: TextCapitalization.characters,
                          decoration: _inputDecoration('XXXX-XXXX-XXXX-XXXX'),
                          style: const TextStyle(fontFamily: 'monospace'),
                        ),
                        const SizedBox(height: 10),
                        ElevatedButton(
                          onPressed: _submitting
                              ? null
                              : () => _claimMember(
                                  claimTarget,
                                  legacyClaim: false,
                                ),
                          child: const Text('Verify & Sign In'),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 20),
              const Divider(height: 1),
              const SizedBox(height: 16),
              Text('Join as new member', style: textTheme.titleMedium),
              const SizedBox(height: 8),
              TextField(
                controller: _nameController,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submitting ? null : _joinAsNewMember(),
                decoration: _inputDecoration('Your display name'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(
                    color: GoWhereColors.error,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _submitting ? null : _joinAsNewMember,
                child: _submitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Join Board'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

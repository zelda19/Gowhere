import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/photo_service.dart';
import '../theme/gowhere_theme.dart';
import '../utils/external_url_policy.dart';

/// Deferred photo picker: shows a local memory preview immediately and never
/// uploads until the parent form confirms Save.
class PhotoUploadField extends StatefulWidget {
  const PhotoUploadField({
    super.key,
    required this.controller,
    this.pendingPhoto,
    this.onPendingPhotoChanged,
    this.label = 'Photo',
    this.enabled = true,
  });

  final TextEditingController controller;
  final PendingPhoto? pendingPhoto;
  final ValueChanged<PendingPhoto?>? onPendingPhotoChanged;
  final String label;
  final bool enabled;

  @override
  State<PhotoUploadField> createState() => _PhotoUploadFieldState();
}

class _PhotoUploadFieldState extends State<PhotoUploadField> {
  final ImagePicker _picker = ImagePicker();
  bool _picking = false;
  bool _showUrlInput = false;

  Future<void> _pickPhoto(ImageSource source) async {
    if (_picking || !widget.enabled) return;
    setState(() => _picking = true);

    XFile? file;
    try {
      file = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        maxHeight: 1600,
        imageQuality: 82,
      );
    } on PlatformException {
      if (!mounted) return;
      setState(() => _picking = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            source == ImageSource.camera
                ? 'Camera permission denied or unavailable.'
                : 'Gallery permission denied or unavailable.',
          ),
        ),
      );
      return;
    } catch (_) {
      if (!mounted) return;
      setState(() => _picking = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open photo picker.')),
      );
      return;
    }

    if (file == null || !mounted) {
      if (mounted) setState(() => _picking = false);
      return;
    }

    final bytes = await file.readAsBytes();
    if (!mounted) return;
    setState(() => _picking = false);

    if (bytes.length > maxPhotoBytes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo must be at most 2 MB.')),
      );
      return;
    }

    final staged = PendingPhoto.fromBytes(
      bytes: bytes,
      filename: file.name.isNotEmpty ? file.name : 'photo.jpg',
    );
    if (staged == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a JPEG, PNG, or WebP photo.')),
      );
      return;
    }

    widget.onPendingPhotoChanged?.call(staged);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final pending = widget.pendingPhoto;
    final rawUrl = widget.controller.text.trim();
    final safeUri = ExternalUrlPolicy.validateImageUrl(rawUrl);
    final hasPreview = pending != null || safeUri != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(widget.label, style: textTheme.titleMedium)),
            TextButton(
              onPressed: widget.enabled
                  ? () => setState(() => _showUrlInput = !_showUrlInput)
                  : null,
              child: Text(_showUrlInput ? 'Hide URL' : 'Paste URL'),
            ),
          ],
        ),
        if (hasPreview) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(GoWhereRadii.card),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: pending != null
                  ? Image.memory(
                      pending.bytes,
                      fit: BoxFit.cover,
                      cacheWidth: 900,
                      gaplessPlayback: true,
                    )
                  : Image.network(
                      safeUri!.toString(),
                      fit: BoxFit.cover,
                      cacheWidth: 900,
                      gaplessPlayback: true,
                      errorBuilder: (_, _, _) => const ColoredBox(
                        color: GoWhereColors.sand,
                        child: Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: GoWhereColors.muted,
                          ),
                        ),
                      ),
                    ),
            ),
          ),
          if (pending != null) ...[
            const SizedBox(height: 4),
            Text(
              'Uploads when you tap Save',
              style: textTheme.bodySmall?.copyWith(color: GoWhereColors.muted),
            ),
          ],
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
              onPressed: !widget.enabled || _picking
                  ? null
                  : () => _pickPhoto(ImageSource.camera),
              icon: _picking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.photo_camera_outlined, size: 18),
              label: const Text('Camera'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(0, 42)),
              onPressed: !widget.enabled || _picking
                  ? null
                  : () => _pickPhoto(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Gallery'),
            ),
            if (hasPreview || rawUrl.isNotEmpty)
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: GoWhereColors.error,
                  minimumSize: const Size(0, 42),
                ),
                onPressed: !widget.enabled || _picking
                    ? null
                    : () {
                        widget.onPendingPhotoChanged?.call(null);
                        widget.controller.clear();
                        setState(() {});
                      },
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Remove'),
              ),
          ],
        ),
        if (_showUrlInput) ...[
          const SizedBox(height: 8),
          TextField(
            controller: widget.controller,
            keyboardType: TextInputType.url,
            enabled: widget.enabled,
            onChanged: (_) {
              if (widget.pendingPhoto != null) {
                widget.onPendingPhotoChanged?.call(null);
              }
              setState(() {});
            },
            decoration: InputDecoration(
              hintText: 'https://...',
              errorText: rawUrl.isNotEmpty && safeUri == null
                  ? 'Use a valid HTTPS image URL.'
                  : null,
              filled: true,
              fillColor: GoWhereColors.canvas,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(GoWhereRadii.button),
                borderSide: const BorderSide(color: GoWhereColors.hairline),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

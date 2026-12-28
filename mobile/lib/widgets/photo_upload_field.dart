import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../services/gowhere_api.dart';
import '../theme/gowhere_theme.dart';

const int _maxPhotoBytes = 2 * 1024 * 1024;

String _mimeForFilename(String name) {
  final lower = name.toLowerCase();
  if (lower.endsWith('.png')) return 'image/png';
  if (lower.endsWith('.webp')) return 'image/webp';
  return 'image/jpeg';
}

String _mimeFromBytes(Uint8List bytes, String fallbackName) {
  if (bytes.length >= 8 &&
      bytes[0] == 137 &&
      bytes[1] == 80 &&
      bytes[2] == 78 &&
      bytes[3] == 71) {
    return 'image/png';
  }
  if (bytes.length >= 12 &&
      bytes[0] == 82 &&
      bytes[1] == 73 &&
      bytes[2] == 70 &&
      bytes[3] == 70 &&
      bytes[8] == 87 &&
      bytes[9] == 69 &&
      bytes[10] == 66 &&
      bytes[11] == 80) {
    return 'image/webp';
  }
  if (bytes.length >= 3 &&
      bytes[0] == 255 &&
      bytes[1] == 216 &&
      bytes[2] == 255) {
    return 'image/jpeg';
  }
  return _mimeForFilename(fallbackName);
}

class PhotoUploadField extends StatefulWidget {
  const PhotoUploadField({
    super.key,
    required this.shareCode,
    required this.memberId,
    required this.api,
    required this.controller,
    this.label = 'Photo',
  });

  final String shareCode;
  final String memberId;
  final GoWhereApi api;
  final TextEditingController controller;
  final String label;

  @override
  State<PhotoUploadField> createState() => _PhotoUploadFieldState();
}

class _PhotoUploadFieldState extends State<PhotoUploadField> {
  final ImagePicker _picker = ImagePicker();
  bool _uploading = false;
  bool _showUrlInput = false;

  Future<void> _pickAndUpload(ImageSource source) async {
    if (_uploading) return;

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
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open photo picker.')),
      );
      return;
    }

    if (file == null || !mounted) return;

    final bytes = await file.readAsBytes();
    if (!mounted) return;

    if (bytes.length > _maxPhotoBytes) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Photo must be at most 2 MB.')),
      );
      return;
    }

    final mimeType = _mimeFromBytes(bytes, file.name);
    setState(() => _uploading = true);

    try {
      final url = await widget.api.uploadPhoto(
        shareCode: widget.shareCode,
        memberId: widget.memberId,
        bytes: bytes,
        filename: file.name.isNotEmpty ? file.name : 'photo.jpg',
        mimeType: mimeType,
      );
      if (!mounted) return;
      widget.controller.text = url;
      setState(() {});
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final url = widget.controller.text.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(widget.label, style: textTheme.titleMedium)),
            TextButton(
              onPressed: () => setState(() => _showUrlInput = !_showUrlInput),
              child: Text(_showUrlInput ? 'Hide URL' : 'Paste URL'),
            ),
          ],
        ),
        if (url.isNotEmpty) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(GoWhereRadii.card),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: Image.network(
                url,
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
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 42),
              ),
              onPressed: _uploading
                  ? null
                  : () => _pickAndUpload(ImageSource.camera),
              icon: _uploading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.photo_camera_outlined, size: 18),
              label: const Text('Camera'),
            ),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 42),
              ),
              onPressed: _uploading
                  ? null
                  : () => _pickAndUpload(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Gallery'),
            ),
            if (url.isNotEmpty)
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: GoWhereColors.error,
                  minimumSize: const Size(0, 42),
                ),
                onPressed: _uploading
                    ? null
                    : () {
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
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: 'https://...',
              filled: true,
              fillColor: GoWhereColors.canvas,
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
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

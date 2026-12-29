import 'dart:typed_data';

import 'gowhere_api.dart';

const int maxPhotoBytes = 2 * 1024 * 1024;

class PendingPhoto {
  const PendingPhoto({
    required this.bytes,
    required this.filename,
    required this.mimeType,
  });

  final Uint8List bytes;
  final String filename;
  final String mimeType;

  static String? detectMime(Uint8List bytes) {
    if (bytes.length >= 8 &&
        bytes[0] == 137 &&
        bytes[1] == 80 &&
        bytes[2] == 78 &&
        bytes[3] == 71 &&
        bytes[4] == 13 &&
        bytes[5] == 10 &&
        bytes[6] == 26 &&
        bytes[7] == 10) {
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
    return null;
  }

  static PendingPhoto? fromBytes({
    required Uint8List bytes,
    required String filename,
  }) {
    if (bytes.isEmpty || bytes.length > maxPhotoBytes) return null;
    final mime = detectMime(bytes);
    if (mime == null) return null;
    final ext = switch (mime) {
      'image/png' => 'png',
      'image/webp' => 'webp',
      _ => 'jpg',
    };
    final safeName = filename.trim().isEmpty ? 'photo.$ext' : filename.trim();
    return PendingPhoto(bytes: bytes, filename: safeName, mimeType: mime);
  }
}

class PhotoService {
  const PhotoService(this._api);

  final GoWhereApi _api;

  Future<({String signedUrl, String storageRef})> upload(
    String shareCode,
    PendingPhoto photo, {
    String? sessionToken,
  }) {
    return _api.uploadPhoto(
      shareCode: shareCode,
      sessionToken: sessionToken,
      bytes: photo.bytes,
      filename: photo.filename,
      mimeType: photo.mimeType,
    );
  }

  Future<void> cleanupOrphan(
    String shareCode,
    String storageRef, {
    String? sessionToken,
  }) async {
    try {
      await _api.deleteUploadedPhoto(
        shareCode: shareCode,
        storageRef: storageRef,
        sessionToken: sessionToken,
      );
    } catch (_) {
      // Best-effort cleanup so failed saves don't mask original error.
    }
  }
}

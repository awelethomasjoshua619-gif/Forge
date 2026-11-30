import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import '../core/supabase/supabase_config.dart';

class StorageService {
  StorageService._();
  static final instance = StorageService._();

  static const int _maxFileSizeBytes = 5 * 1024 * 1024; // 5MB

  final _picker = ImagePicker();

  Future<XFile?> pickImage({ImageSource source = ImageSource.gallery}) async {
    return _picker.pickImage(
      source: source,
      maxWidth: 1600,
      maxHeight: 1600,
      imageQuality: 85,
    );
  }

  Future<XFile?> pickVideo({
    ImageSource source = ImageSource.gallery,
    Duration? maxDuration,
  }) async {
    return _picker.pickVideo(
      source: source,
      maxDuration: maxDuration ?? const Duration(minutes: 2),
    );
  }

  /// Compresses image and validates size is <= 5MB.
  Future<Uint8List> _processImage(XFile file) async {
    final compressed = await FlutterImageCompress.compressWithFile(
      file.path,
      quality: 80,
      minWidth: 1080,
      minHeight: 1080,
    );
    final bytes = compressed ?? await file.readAsBytes();

    if (bytes.lengthInBytes > _maxFileSizeBytes) {
      throw ArgumentError('Image too large. Maximum size is 5MB.');
    }

    return bytes;
  }

  /// Retries upload call up to 2 times on SocketException or StorageException
  /// with a 1-second delay between attempts.
  Future<T> _retryUpload<T>(Future<T> Function() uploadFn) async {
    int attempts = 0;
    while (true) {
      attempts++;
      try {
        return await uploadFn();
      } on SocketException catch (_) {
        if (attempts >= 2) rethrow;
        await Future<void>.delayed(const Duration(seconds: 1));
      } on StorageException catch (_) {
        if (attempts >= 2) rethrow;
        await Future<void>.delayed(const Duration(seconds: 1));
      }
    }
  }

  /// Shared helper to upload profile image bytes (avatar or cover) and update profile column.
  Future<String?> _uploadProfileImageBytes(
    Uint8List rawBytes, {
    required String prefix,
    required String column,
    String ext = '.jpg',
    bool ignoreMissingColumn = false,
    void Function(double progress)? onProgress,
  }) async {
    if (!SupabaseConfig.isInitialized) return null;
    final client = SupabaseConfig.client;
    final user = client.auth.currentUser;
    if (user == null) return null;

    onProgress?.call(0.1);

    final compressed = await FlutterImageCompress.compressWithList(
      rawBytes,
      quality: 85,
      minWidth: 1080,
      minHeight: 1080,
      format: ext == '.png' ? CompressFormat.png : CompressFormat.jpeg,
    );
    final bytes = compressed.isNotEmpty ? compressed : rawBytes;
    if (bytes.lengthInBytes > _maxFileSizeBytes) {
      throw ArgumentError('Image too large. Maximum size is 5MB.');
    }

    final fileName = '${user.id}/${prefix}_${DateTime.now().millisecondsSinceEpoch}$ext';

    String? bucketUsed;
    String? finalUrl;

    for (final candidate in ['forge-avatars', 'avatars', 'profiles', 'public']) {
      try {
        await client.storage.from(candidate).uploadBinary(
              fileName,
              bytes,
              fileOptions: const FileOptions(upsert: true),
            );
        bucketUsed = candidate;
        break;
      } catch (_) {
        // Continue to next bucket
      }
    }

    if (bucketUsed != null) {
      try {
        finalUrl = await client.storage
            .from(bucketUsed)
            .createSignedUrl(fileName, 60 * 60 * 24 * 365);
      } catch (_) {
        finalUrl = client.storage.from(bucketUsed).getPublicUrl(fileName);
      }
    } else {
      final base64Str = base64Encode(bytes);
      final mime = ext == '.png' ? 'image/png' : 'image/jpeg';
      finalUrl = 'data:$mime;base64,$base64Str';
    }

    try {
      await client
          .from('profiles')
          .update({column: finalUrl})
          .eq('id', user.id);
    } catch (_) {
      if (!ignoreMissingColumn) rethrow;
    }

    onProgress?.call(1.0);
    return finalUrl;
  }

  /// Uploads avatar image to Supabase or creates base64 fallback and updates the user profile
  Future<String?> uploadAvatar(
    XFile file, {
    void Function(double progress)? onProgress,
  }) async {
    final bytes = await _processImage(file);
    final ext = p.extension(file.path).isNotEmpty ? p.extension(file.path) : '.jpg';
    return _uploadProfileImageBytes(
      bytes,
      prefix: 'avatar',
      column: 'avatar_url',
      ext: ext,
      onProgress: onProgress,
    );
  }

  /// Uploads pre-edited/cropped avatar bytes.
  Future<String?> uploadAvatarBytes(
    Uint8List bytes, {
    void Function(double progress)? onProgress,
  }) {
    return _uploadProfileImageBytes(
      bytes,
      prefix: 'avatar',
      column: 'avatar_url',
      ext: '.jpg',
      onProgress: onProgress,
    );
  }

  /// Uploads profile banner/cover image to Supabase or base64 fallback and updates profile
  Future<String?> uploadCover(
    XFile file, {
    void Function(double progress)? onProgress,
  }) async {
    final bytes = await _processImage(file);
    final ext = p.extension(file.path).isNotEmpty ? p.extension(file.path) : '.jpg';
    return _uploadProfileImageBytes(
      bytes,
      prefix: 'cover',
      column: 'cover_url',
      ext: ext,
      ignoreMissingColumn: true,
      onProgress: onProgress,
    );
  }

  /// Uploads pre-edited/cropped banner bytes.
  Future<String?> uploadCoverBytes(
    Uint8List bytes, {
    void Function(double progress)? onProgress,
  }) {
    return _uploadProfileImageBytes(
      bytes,
      prefix: 'cover',
      column: 'cover_url',
      ext: '.jpg',
      ignoreMissingColumn: true,
      onProgress: onProgress,
    );
  }

  /// Removes the current user's avatar image from their profile.
  Future<void> removeAvatar() async {
    if (!SupabaseConfig.isInitialized) return;
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) return;
    await SupabaseConfig.client
        .from('profiles')
        .update({'avatar_url': null})
        .eq('id', user.id);
  }

  /// Removes the current user's banner/cover image from their profile.
  Future<void> removeCover() async {
    if (!SupabaseConfig.isInitialized) return;
    final user = SupabaseConfig.client.auth.currentUser;
    if (user == null) return;
    try {
      await SupabaseConfig.client
          .from('profiles')
          .update({'cover_url': null})
          .eq('id', user.id);
    } catch (_) {
      // Ignore if cover_url column is missing
    }
  }

  /// Uploads post media (photo or video) to Supabase storage with robust multi-bucket fallback
  Future<String?> uploadPostMedia(
    XFile file, {
    bool isVideo = false,
    void Function(double progress)? onProgress,
  }) async {
    if (!SupabaseConfig.isInitialized) return file.path;
    final client = SupabaseConfig.client;
    final user = client.auth.currentUser;
    final userId = user?.id ?? 'anon';

    onProgress?.call(0.1);

    final ext = p.extension(file.path).isNotEmpty
        ? p.extension(file.path).toLowerCase()
        : (isVideo ? '.mp4' : '.jpg');
    final isVid = isVideo || ext == '.mp4' || ext == '.mov' || ext == '.m4v';

    Uint8List bytes;
    if (isVid) {
      bytes = await file.readAsBytes();
      if (bytes.lengthInBytes > 30 * 1024 * 1024) {
        throw ArgumentError('Video is too large. Maximum size is 30MB.');
      }
    } else {
      bytes = await _processImage(file);
    }

    final fileName = '$userId/post_${const Uuid().v4()}$ext';
    final contentType = isVid ? 'video/mp4' : (ext == '.png' ? 'image/png' : 'image/jpeg');

    String? bucketUsed;
    String? finalUrl;

    for (final candidate in ['forge-post-media', 'forge-media', 'posts', 'public']) {
      try {
        await client.storage.from(candidate).uploadBinary(
              fileName,
              bytes,
              fileOptions: FileOptions(upsert: true, contentType: contentType),
            );
        bucketUsed = candidate;
        break;
      } catch (_) {}
    }

    if (bucketUsed != null) {
      try {
        finalUrl = client.storage.from(bucketUsed).getPublicUrl(fileName);
      } catch (_) {
        finalUrl = await client.storage
            .from(bucketUsed)
            .createSignedUrl(fileName, 60 * 60 * 24 * 365);
      }
    } else {
      // Offline / fallback: base64 or local file path
      if (isVid) {
        if (bytes.lengthInBytes < 4 * 1024 * 1024) {
          final b64 = base64Encode(bytes);
          finalUrl = 'data:video/mp4;base64,$b64';
        } else {
          finalUrl = file.path;
        }
      } else {
        final b64 = base64Encode(bytes);
        finalUrl = 'data:$contentType;base64,$b64';
      }
    }

    onProgress?.call(1.0);
    return finalUrl;
  }

  /// Uploads audio recording (m4a/aac) to 'forge-post-media' bucket
  Future<String?> uploadAudio(File file) async {
    if (!SupabaseConfig.isInitialized) return file.path;
    final client = SupabaseConfig.client;
    final user = client.auth.currentUser;
    final userId = user?.id ?? 'anon';

    final bytes = await file.readAsBytes();
    final ext = p.extension(file.path).isNotEmpty ? p.extension(file.path) : '.m4a';
    final fileName = '$userId/audio_${const Uuid().v4()}$ext';

    try {
      await _retryUpload(() async {
        await client.storage.from('forge-post-media').uploadBinary(
              fileName,
              bytes,
              fileOptions: const FileOptions(
                upsert: true,
                contentType: 'audio/m4a',
              ),
            );
      });
      final signedUrl = await client.storage
          .from('forge-post-media')
          .createSignedUrl(fileName, 60 * 60 * 24 * 365);
      return signedUrl;
    } catch (_) {
      // Return local file path so playback still works offline
      return file.path;
    }
  }
}

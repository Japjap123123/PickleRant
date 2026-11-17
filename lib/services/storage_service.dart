import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

class StorageService {
  static const String avatarsBucket = 'avatars';
  static const String rantImagesBucket = 'rant-images';

  final SupabaseClient? _client;
  final Uuid _uuid = const Uuid();

  StorageService({SupabaseClient? client}) : _client = _resolveClient(client);

  static SupabaseClient? _resolveClient(SupabaseClient? client) => client;

  SupabaseClient get _supabase => _client ?? Supabase.instance.client;

  /// Uploads a compressed avatar XFile into `avatars/<userId>/<filename>` and returns its public URL.
  Future<String> uploadAvatar({
    required String userId,
    required XFile file,
  }) async {
    return await _uploadFile(
      bucket: avatarsBucket,
      userId: userId,
      file: file,
      prefix: 'avatar',
    );
  }

  /// Uploads a compressed rant image XFile into `rant-images/<userId>/<filename>` and returns its public URL.
  Future<String> uploadRantImage({
    required String userId,
    required XFile file,
  }) async {
    return await _uploadFile(
      bucket: rantImagesBucket,
      userId: userId,
      file: file,
      prefix: 'rant',
    );
  }

  Future<String> _uploadFile({
    required String bucket,
    required String userId,
    required XFile file,
    required String prefix,
  }) async {
    final bytes = await file.readAsBytes();
    final ext = _extractExtension(file.name, file.path);
    final contentType = _mimeTypeForExtension(ext);
    final objectPath = '$userId/${prefix}_${DateTime.now().millisecondsSinceEpoch}_${_uuid.v4().substring(0, 8)}.$ext';

    await _supabase.storage.from(bucket).uploadBinary(
          objectPath,
          bytes,
          fileOptions: FileOptions(
            contentType: contentType,
            upsert: true,
          ),
        );

    return _supabase.storage.from(bucket).getPublicUrl(objectPath);
  }

  /// Deletes an uploaded file from the given bucket if the URL belongs to that bucket.
  Future<void> deleteByPublicUrl({
    required String bucket,
    required String publicUrl,
  }) async {
    final marker = '/storage/v1/object/public/$bucket/';
    final idx = publicUrl.indexOf(marker);
    if (idx == -1) return;

    final objectPath = Uri.decodeFull(publicUrl.substring(idx + marker.length));
    if (objectPath.isEmpty) return;

    try {
      await _supabase.storage.from(bucket).remove([objectPath]);
    } catch (_) {}
  }

  String _extractExtension(String name, String path) {
    final source = name.isNotEmpty ? name : path;
    final dotIdx = source.lastIndexOf('.');
    if (dotIdx != -1 && dotIdx < source.length - 1) {
      final rawExt = source.substring(dotIdx + 1).toLowerCase();
      if (const ['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(rawExt)) {
        return rawExt == 'jpeg' ? 'jpg' : rawExt;
      }
    }
    return 'jpg';
  }

  String _mimeTypeForExtension(String ext) {
    switch (ext) {
      case 'png':
        return 'image/png';
      case 'webp':
        return 'image/webp';
      case 'gif':
        return 'image/gif';
      case 'jpg':
      case 'jpeg':
      default:
        return 'image/jpeg';
    }
  }
}

import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

abstract class StorageRepository {
  /// Sube (o reemplaza) una imagen y devuelve la ruta dentro del bucket.
  Future<String> uploadImage({
    required String bucket,
    required String path,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  });

  /// Para buckets públicos (avatares, logos).
  String publicUrl(String bucket, String path);

  /// Para buckets privados (QR, evidencias). Caduca en [seconds].
  Future<String> signedUrl(String bucket, String path, {int seconds = 3600});
}

class SupabaseStorageRepository implements StorageRepository {
  final SupabaseClient _client;

  SupabaseStorageRepository(this._client);

  @override
  Future<String> uploadImage({
    required String bucket,
    required String path,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    await _client.storage.from(bucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(upsert: true, contentType: contentType),
        );
    return path;
  }

  @override
  String publicUrl(String bucket, String path) {
    return _client.storage.from(bucket).getPublicUrl(path);
  }

  @override
  Future<String> signedUrl(
    String bucket,
    String path, {
    int seconds = 3600,
  }) {
    return _client.storage.from(bucket).createSignedUrl(path, seconds);
  }
}

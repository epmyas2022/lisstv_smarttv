import 'package:dio/dio.dart';
import 'package:http/http.dart' as http;
import 'package:lisstv_smarttv/core/network/pocketbase_client.dart';
import 'package:lisstv_smarttv/features/auth/domain/entities/auth_user.dart';
import 'package:lisstv_smarttv/features/profile/domain/entities/avatar_item.dart';
import 'package:lisstv_smarttv/features/profile/domain/repositories/profile_repository.dart';

class PocketBaseProfileRepository implements ProfileRepository {
  PocketBaseProfileRepository(this._client, {Dio? dio}) : _dio = dio ?? Dio();

  final PocketBaseClient _client;
  final Dio _dio;

  @override
  Future<List<AvatarItem>> fetchPredefinedAvatars() async {
    await _client.initialize();
    final records = await _client.pb
        .collection('avatars')
        .getFullList(sort: 'category,name');

    return records.map((record) {
      final rawImage = record.getStringValue('image').trim();
      final rawAvatar = record.getStringValue('avatar').trim();
      final rawUrl = record.getStringValue('url').trim();
      final candidate = rawImage.isNotEmpty
          ? rawImage
          : (rawAvatar.isNotEmpty ? rawAvatar : rawUrl);

      String resolvedUrl = '';
      if (candidate.startsWith('http://') || candidate.startsWith('https://')) {
        resolvedUrl = candidate;
      } else if (candidate.isNotEmpty) {
        resolvedUrl = _client.pb.files.getUrl(record, candidate).toString();
      }

      return AvatarItem(
        id: record.id,
        name: record.getStringValue('name'),
        category: record.getStringValue('category'),
        imageUrl: resolvedUrl,
      );
    }).where((a) => a.imageUrl.isNotEmpty).toList(growable: false);
  }

  @override
  Future<AuthUser> updateAvatarFromUrl(String avatarUrl) async {
    await _client.initialize();
    final userId = _client.userId;
    if (userId == null) {
      throw StateError('No active user session');
    }

    final response = await _dio.get<List<int>>(
      avatarUrl,
      options: Options(responseType: ResponseType.bytes),
    );
    final bytes = response.data ?? const <int>[];

    final updated = await _client.pb.collection('users').update(
      userId,
      files: [
        http.MultipartFile.fromBytes('avatar', bytes, filename: 'avatar.jpg'),
      ],
    );

    final avatarFile = updated.getStringValue('avatar');
    final newUrl = avatarFile.isNotEmpty
        ? _client.pb.files.getUrl(updated, avatarFile).toString()
        : null;

    return AuthUser(
      id: updated.id,
      email: updated.getStringValue('email'),
      name: updated.getStringValue('name').isNotEmpty
          ? updated.getStringValue('name')
          : updated.getStringValue('email').split('@').first,
      avatarUrl: newUrl,
    );
  }
}

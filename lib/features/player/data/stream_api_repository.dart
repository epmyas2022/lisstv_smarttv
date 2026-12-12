import 'package:lisstv_smarttv/core/network/api_client.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/alternate_provider.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/playback_request.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/stream_source.dart';
import 'package:lisstv_smarttv/features/player/domain/repositories/stream_repository.dart';

class StreamApiRepository implements StreamRepository {
  StreamApiRepository(this._api);

  final ApiClient _api;

  @override
  Future<StreamSource> resolveStream(
    PlaybackRequest request, {
    bool resolveEpisodeFromDetail = false,
    int? season,
    int? episode,
  }) async {
    final mergedContext = <String, dynamic>{
      ...?request.context,
      if (request.provider != null && request.provider!.isNotEmpty)
        'provider': request.provider,
    };

    final body = <String, dynamic>{
      'link': request.normalizedLink,
      if (request.provider != null && request.provider!.isNotEmpty)
        'provider': request.provider,
      'season': ?season,
      'episode': ?episode,
      if (resolveEpisodeFromDetail) 'resolveEpisodeFromDetail': true,
      if (mergedContext.isNotEmpty) 'detailContext': mergedContext,
      if (mergedContext.isNotEmpty) 'params': mergedContext,
    };

    final json = await _api.postJson('/api/v1/stream', body: body);
    return StreamSource.fromJson(json);
  }

  @override
  Future<AlternateProvidersResponse> findAlternatives({
    required String title,
    String? type,
    String? excludeProvider,
    int? season,
    int? episode,
  }) async {
    final query = <String, dynamic>{
      'title': title,
      if (type != null && type.isNotEmpty) 'type': type,
      if (excludeProvider != null && excludeProvider.isNotEmpty)
        'excludeProvider': excludeProvider,
      if (season != null) 'season': season.toString(),
      if (episode != null) 'episode': episode.toString(),
    };

    final json = await _api.getJson('/api/v1/alternatives', query: query);
    return AlternateProvidersResponse.fromJson(json);
  }
}

import 'package:lisstv_smarttv/core/network/api_client.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/playback_request.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/stream_source.dart';
import 'package:lisstv_smarttv/features/player/domain/repositories/stream_repository.dart';

class StreamApiRepository implements StreamRepository {
  StreamApiRepository(this._api);

  final ApiClient _api;

  @override
  Future<StreamSource> resolveStream(PlaybackRequest request) async {
    final mergedContext = <String, dynamic>{
      ...?request.context,
      if (request.provider != null && request.provider!.isNotEmpty)
        'provider': request.provider,
    };

    final body = <String, dynamic>{
      'link': request.normalizedLink,
      if (request.provider != null && request.provider!.isNotEmpty)
        'provider': request.provider,
      if (mergedContext.isNotEmpty) 'detailContext': mergedContext,
      if (mergedContext.isNotEmpty) 'params': mergedContext,
    };

    final json = await _api.postJson('/api/v1/stream', body: body);
    return StreamSource.fromJson(json);
  }
}

import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/network/api_client.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_stream_source.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/repositories/live_tv_repository.dart';

class LiveTvApiRepository implements LiveTvRepository {
  LiveTvApiRepository(
    this._api, {
    String baseUrl = AppConfig.apiBaseUrl,
  }) : _baseUrl = baseUrl;

  final ApiClient _api;
  final String _baseUrl;

  @override
  Future<LiveCatalog> getChannels({String? group, String? search}) async {
    final query = <String, dynamic>{};
    if (group != null && group.trim().isNotEmpty) {
      query['group'] = group.trim();
    }
    if (search != null && search.trim().isNotEmpty) {
      query['search'] = search.trim();
    }

    final json = await _api.getJson(
      '/api/v1/live/channels',
      query: query.isEmpty ? null : query,
    );
    return LiveCatalog.fromJson(json, baseUrl: _baseUrl);
  }

  @override
  Future<LiveStreamSource> resolveStream(String channelId) async {
    final json = await _api.postJson(
      '/api/v1/live/stream',
      body: {
        'channelId': channelId,
        'mode': 'native',
      },
    );
    return LiveStreamSource.fromJson(json, baseUrl: _baseUrl);
  }
}

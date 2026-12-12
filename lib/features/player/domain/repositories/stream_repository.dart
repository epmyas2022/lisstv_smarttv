import 'package:lisstv_smarttv/features/player/domain/entities/alternate_provider.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/playback_request.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/stream_source.dart';

abstract class StreamRepository {
  Future<StreamSource> resolveStream(
    PlaybackRequest request, {
    bool resolveEpisodeFromDetail = false,
    int? season,
    int? episode,
  });

  Future<AlternateProvidersResponse> findAlternatives({
    required String title,
    String? type,
    String? excludeProvider,
    int? season,
    int? episode,
  });
}

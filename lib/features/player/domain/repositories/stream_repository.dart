import 'package:lisstv_smarttv/features/player/domain/entities/playback_request.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/stream_source.dart';

abstract class StreamRepository {
  Future<StreamSource> resolveStream(PlaybackRequest request);
}

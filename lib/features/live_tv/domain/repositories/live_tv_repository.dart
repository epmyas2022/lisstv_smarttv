import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_stream_source.dart';

abstract class LiveTvRepository {
  Future<LiveCatalog> getChannels({String? group, String? search});

  Future<LiveStreamSource> resolveStream(String channelId);
}

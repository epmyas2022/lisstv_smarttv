import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';

enum LiveStreamHint {
  hls,
  mpegts,
  auto;

  static LiveStreamHint fromRaw(Object? raw) {
    final normalized = raw?.toString().trim().toLowerCase();
    return switch (normalized) {
      'hls' => LiveStreamHint.hls,
      'mpegts' => LiveStreamHint.mpegts,
      _ => LiveStreamHint.auto,
    };
  }
}

class LiveChannelSignal {
  const LiveChannelSignal({
    required this.id,
    required this.playbackUrl,
    required this.streamHint,
  });

  final String id;
  final String playbackUrl;
  final LiveStreamHint streamHint;

  factory LiveChannelSignal.fromJson(
    Map<String, dynamic> json, {
    String baseUrl = AppConfig.apiBaseUrl,
  }) {
    return LiveChannelSignal(
      id: (json['id'] as String? ?? '').trim(),
      playbackUrl: UrlResolver.resolve(
        json['playbackUrl'] as String?,
        baseUrl: baseUrl,
      ),
      streamHint: LiveStreamHint.fromRaw(json['streamHint']),
    );
  }
}

class LiveChannel {
  const LiveChannel({
    required this.id,
    required this.number,
    required this.name,
    required this.group,
    required this.logo,
    required this.streamHint,
    required this.playbackUrl,
    this.sources = const [],
  });

  final String id;
  final int number;
  final String name;
  final String group;
  final String logo;
  final LiveStreamHint streamHint;
  final String playbackUrl;
  final List<LiveChannelSignal> sources;

  String get formattedNumber => number.toString().padLeft(2, '0');

  List<LiveChannelSignal> get effectiveSources {
    if (sources.isNotEmpty) return sources;
    return [
      LiveChannelSignal(
        id: id,
        playbackUrl: playbackUrl,
        streamHint: streamHint,
      ),
    ];
  }

  factory LiveChannel.fromJson(
    Map<String, dynamic> json, {
    String baseUrl = AppConfig.apiBaseUrl,
  }) {
    final rawNumber = json['number'];
    final number = rawNumber is int
        ? rawNumber
        : int.tryParse(rawNumber?.toString() ?? '') ?? 0;

    final id = (json['id'] as String? ?? '').trim();
    final streamHint = LiveStreamHint.fromRaw(json['streamHint']);
    final playbackUrl = UrlResolver.resolve(
      json['playbackUrl'] as String?,
      baseUrl: baseUrl,
    );

    final rawSources = json['sources'] as List<dynamic>? ?? const [];
    final parsedSources = rawSources
        .whereType<Map<String, dynamic>>()
        .map((item) => LiveChannelSignal.fromJson(item, baseUrl: baseUrl))
        .where((s) => s.id.isNotEmpty)
        .toList(growable: false);

    return LiveChannel(
      id: id,
      number: number,
      name: (json['name'] as String? ?? '').trim(),
      group: (json['group'] as String? ?? 'General').trim(),
      logo: UrlResolver.resolve(json['logo'] as String?, baseUrl: baseUrl),
      streamHint: streamHint,
      playbackUrl: playbackUrl,
      sources: parsedSources.isNotEmpty
          ? parsedSources
          : [
              LiveChannelSignal(
                id: id,
                playbackUrl: playbackUrl,
                streamHint: streamHint,
              ),
            ],
    );
  }
}

class LiveCatalog {
  const LiveCatalog({
    required this.total,
    required this.categories,
    required this.channels,
  });

  final int total;
  final List<String> categories;
  final List<LiveChannel> channels;

  factory LiveCatalog.fromJson(
    Map<String, dynamic> json, {
    String baseUrl = AppConfig.apiBaseUrl,
  }) {
    final rawChannels = json['channels'] as List<dynamic>? ?? const [];
    final channels = rawChannels
        .whereType<Map<String, dynamic>>()
        .map((item) => LiveChannel.fromJson(item, baseUrl: baseUrl))
        .where((ch) => ch.id.isNotEmpty)
        .toList(growable: false);

    final rawCategories = json['categories'] as List<dynamic>? ?? const [];
    final categories = rawCategories
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);

    final rawTotal = json['total'];
    final total = rawTotal is int ? rawTotal : channels.length;

    return LiveCatalog(
      total: total,
      categories: categories,
      channels: channels,
    );
  }
}

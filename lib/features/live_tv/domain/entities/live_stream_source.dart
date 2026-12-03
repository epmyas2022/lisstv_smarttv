import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';

enum LiveStreamFormat {
  hls,
  mpegts;

  static LiveStreamFormat fromRaw(Object? raw) {
    final normalized = raw?.toString().trim().toLowerCase();
    return normalized == 'mpegts'
        ? LiveStreamFormat.mpegts
        : LiveStreamFormat.hls;
  }
}

class LiveStreamSource {
  const LiveStreamSource({
    required this.channelId,
    required this.number,
    required this.name,
    required this.group,
    required this.logo,
    required this.format,
    required this.mimeType,
    required this.url,
    required this.relativeUrl,
    this.expiresAt,
  });

  final String channelId;
  final int number;
  final String name;
  final String group;
  final String logo;
  final LiveStreamFormat format;
  final String mimeType;
  final String url;
  final String relativeUrl;
  final DateTime? expiresAt;

  factory LiveStreamSource.fromJson(
    Map<String, dynamic> json, {
    String baseUrl = AppConfig.apiBaseUrl,
  }) {
    final rawNumber = json['number'];
    final number = rawNumber is int
        ? rawNumber
        : int.tryParse(rawNumber?.toString() ?? '') ?? 0;

    final rawUrl = (json['url'] as String? ?? '').trim();
    final rawRelativeUrl = (json['relativeUrl'] as String? ?? '').trim();
    final resolvedUrl = UrlResolver.resolve(
      rawUrl.isNotEmpty ? rawUrl : rawRelativeUrl,
      baseUrl: baseUrl,
    );

    final rawExpires = json['expiresAt'] as String?;

    return LiveStreamSource(
      channelId: (json['channelId'] as String? ?? '').trim(),
      number: number,
      name: (json['name'] as String? ?? '').trim(),
      group: (json['group'] as String? ?? '').trim(),
      logo: UrlResolver.resolve(json['logo'] as String?, baseUrl: baseUrl),
      format: LiveStreamFormat.fromRaw(json['format']),
      mimeType: (json['mimeType'] as String? ?? '').trim(),
      url: resolvedUrl,
      relativeUrl: rawRelativeUrl,
      expiresAt: rawExpires != null ? DateTime.tryParse(rawExpires) : null,
    );
  }
}

import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/watch_next_program.dart';

class ContinueWatchingItem {
  const ContinueWatchingItem({
    required this.title,
    required this.image,
    required this.link,
    required this.currentTime,
    required this.duration,
    this.startTime = 0,
    this.backgroundImage,
    this.provider,
    this.context,
    this.next,
  });

  final String title;
  final String image;
  final String link;
  final double startTime;
  final double currentTime;
  final double duration;
  final String? backgroundImage;
  final String? provider;
  final Map<String, dynamic>? context;
  final ContinueWatchingItem? next;

  bool get isSerie => link.toLowerCase().contains('serie');
  String get normalizedLink => MediaFormatters.normalizeLink(link);
  double get progress => duration > 0 ? (currentTime / duration).clamp(0.0, 1.0) : 0.0;
  double get remainingSeconds => (duration - currentTime).clamp(0.0, double.infinity);

  ContinueWatchingItem copyWith({
    String? title,
    String? image,
    String? link,
    double? startTime,
    double? currentTime,
    double? duration,
    String? backgroundImage,
    String? provider,
    Map<String, dynamic>? context,
    ContinueWatchingItem? next,
  }) {
    return ContinueWatchingItem(
      title: title ?? this.title,
      image: image ?? this.image,
      link: link ?? this.link,
      startTime: startTime ?? this.startTime,
      currentTime: currentTime ?? this.currentTime,
      duration: duration ?? this.duration,
      backgroundImage: backgroundImage ?? this.backgroundImage,
      provider: provider ?? this.provider,
      context: context ?? this.context,
      next: next ?? this.next,
    );
  }

  WatchNextProgram toWatchNextProgram({WatchNextKind? kindOverride}) {
    final art = UrlResolver.resolve(
      (backgroundImage != null && backgroundImage!.isNotEmpty)
          ? backgroundImage
          : image,
    );
    final kind = kindOverride ??
        (currentTime <= 0 ? WatchNextKind.nextEpisode : WatchNextKind.continueWatching);

    return WatchNextProgram(
      internalId: normalizedLink,
      title: MediaFormatters.cleanTitle(title).isNotEmpty
          ? MediaFormatters.cleanTitle(title)
          : normalizedLink,
      description: duration > 0
          ? MediaFormatters.formatRemaining(remainingSeconds)
          : 'Siguiente episodio',
      posterArtUri: art,
      isSerie: isSerie,
      kind: kind,
      positionMs: (currentTime * 1000).round(),
      durationMs: (duration * 1000).round(),
      intentUri: WatchNextProgram.buildPlayDeepLink(
        link: normalizedLink,
        provider: provider,
        startTimeSeconds: currentTime.floor(),
        title: title,
        image: UrlResolver.resolve(image),
        backgroundImage: art,
      ),
    );
  }

  factory ContinueWatchingItem.fromJson(Map<String, dynamic> json) {
    final rawNext = json['next'];
    final rawContext = json['context'];
    return ContinueWatchingItem(
      title: (json['title'] ?? '').toString(),
      image: UrlResolver.resolve(json['image']?.toString()),
      backgroundImage: json['backgroundImage'] != null
          ? UrlResolver.resolve(json['backgroundImage'].toString())
          : null,
      link: MediaFormatters.normalizeLink((json['link'] ?? '').toString()),
      startTime: (json['startTime'] as num?)?.toDouble() ?? 0,
      currentTime: (json['currentTime'] as num?)?.toDouble() ?? 0,
      duration: (json['duration'] as num?)?.toDouble() ?? 0,
      provider: json['provider']?.toString(),
      context: rawContext is Map<String, dynamic> ? rawContext : null,
      next: rawNext is Map<String, dynamic>
          ? ContinueWatchingItem.fromJson(rawNext)
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'image': image,
      if (backgroundImage != null && backgroundImage!.isNotEmpty)
        'backgroundImage': backgroundImage,
      'link': normalizedLink,
      'startTime': startTime,
      'currentTime': currentTime,
      'duration': duration,
      if (provider != null && provider!.isNotEmpty) 'provider': provider,
      if (context != null) 'context': context,
      if (next != null) 'next': next!.toJson(),
    };
  }
}

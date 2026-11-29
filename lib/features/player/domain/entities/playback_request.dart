import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';

class PlaybackRequest {
  const PlaybackRequest({
    required this.link,
    this.title,
    this.image,
    this.backgroundImage,
    this.provider,
    this.context,
    this.startTime = 0,
    this.next,
  });

  final String link;
  final String? title;
  final String? image;
  final String? backgroundImage;
  final String? provider;
  final Map<String, dynamic>? context;
  final double startTime;
  final ContinueWatchingItem? next;

  String get normalizedLink => MediaFormatters.normalizeLink(link);

  factory PlaybackRequest.fromContinueWatching(ContinueWatchingItem item) {
    return PlaybackRequest(
      link: item.normalizedLink,
      title: item.title,
      image: item.image,
      backgroundImage: item.backgroundImage,
      provider: item.provider,
      context: item.context,
      startTime: item.currentTime,
      next: item.next,
    );
  }

  factory PlaybackRequest.fromDeepLink(Uri uri) {
    final params = uri.queryParameters;
    return PlaybackRequest(
      link: MediaFormatters.normalizeLink(params['link'] ?? ''),
      provider: params['provider'],
      startTime: double.tryParse(params['startTime'] ?? '0') ?? 0,
      title: params['title'],
      image: params['image'],
      backgroundImage: params['bg'],
    );
  }

  ContinueWatchingItem toContinueWatchingItem({
    double? currentTime,
    double? duration,
  }) {
    return ContinueWatchingItem(
      title: title ?? normalizedLink,
      image: image ?? '',
      backgroundImage: backgroundImage,
      link: normalizedLink,
      startTime: startTime,
      currentTime: currentTime ?? startTime,
      duration: duration ?? 0,
      provider: provider,
      context: context,
      next: next,
    );
  }

  PlaybackRequest copyWith({
    String? link,
    String? title,
    String? image,
    String? backgroundImage,
    String? provider,
    Map<String, dynamic>? context,
    double? startTime,
    ContinueWatchingItem? next,
  }) {
    return PlaybackRequest(
      link: link ?? this.link,
      title: title ?? this.title,
      image: image ?? this.image,
      backgroundImage: backgroundImage ?? this.backgroundImage,
      provider: provider ?? this.provider,
      context: context ?? this.context,
      startTime: startTime ?? this.startTime,
      next: next ?? this.next,
    );
  }
}

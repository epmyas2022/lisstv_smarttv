import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/season.dart';

class Episode {
  const Episode({
    required this.link,
    required this.title,
    required this.image,
    required this.numberEpisode,
    required this.caption,
    this.context,
  });

  final String link;
  final String title;
  final String image;
  final String numberEpisode;
  final String caption;
  final Map<String, dynamic>? context;

  factory Episode.fromJson(Map<String, dynamic> json) {
    final rawContext = json['context'];
    return Episode(
      link: MediaFormatters.normalizeLink((json['link'] ?? '').toString()),
      title: (json['title'] ?? '').toString(),
      image: UrlResolver.resolve(json['image']?.toString()),
      numberEpisode: (json['numberEpisode'] ?? '1').toString(),
      caption: (json['caption'] ?? '').toString(),
      context: rawContext is Map<String, dynamic> ? rawContext : null,
    );
  }
}

ContinueWatchingItem? buildNextEpisodeChain({
  required String seriesTitle,
  required List<Season> seasons,
  required Episode current,
  String? provider,
  String? backgroundImage,
}) {
  final allEpisodes = [for (final s in seasons) ...s.episodes];
  final idx = allEpisodes.indexWhere((e) => e.link == current.link);
  if (idx < 0 || idx + 1 >= allEpisodes.length) return null;

  ContinueWatchingItem? buildFrom(int index) {
    if (index >= allEpisodes.length) return null;
    final ep = allEpisodes[index];
    final epProvider = (ep.context?['provider'] as String?) ?? provider;
    return ContinueWatchingItem(
      title: '$seriesTitle - ${ep.title}',
      image: ep.image,
      backgroundImage: backgroundImage,
      link: ep.link,
      currentTime: 0,
      duration: 0,
      provider: epProvider,
      context: ep.context,
      next: buildFrom(index + 1),
    );
  }

  return buildFrom(idx + 1);
}

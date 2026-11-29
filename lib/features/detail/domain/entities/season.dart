import 'package:lisstv_smarttv/features/detail/domain/entities/episode.dart';

class Season {
  const Season({
    required this.season,
    required this.episodes,
  });

  final String season;
  final List<Episode> episodes;

  factory Season.fromJson(Map<String, dynamic> json) {
    final rawEpisodes = json['episodes'];
    return Season(
      season: (json['season'] ?? '1').toString(),
      episodes: rawEpisodes is List
          ? rawEpisodes
              .whereType<Map<String, dynamic>>()
              .map(Episode.fromJson)
              .toList(growable: false)
          : const <Episode>[],
    );
  }
}

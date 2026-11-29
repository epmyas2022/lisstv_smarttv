import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/season.dart';

class MediaDetail {
  const MediaDetail({
    required this.link,
    required this.title,
    required this.image,
    this.backgroundImage,
    this.rating,
    this.year,
    this.duration,
    this.tags = const [],
    this.caption,
    this.type,
    this.provider,
    this.context,
    this.seasons = const [],
  });

  final String link;
  final String title;
  final String image;
  final String? backgroundImage;
  final String? rating;
  final String? year;
  final String? duration;
  final List<String> tags;
  final String? caption;
  final String? type;
  final String? provider;
  final Map<String, dynamic>? context;
  final List<Season> seasons;

  bool get isSerie =>
      type == 'serie' || seasons.isNotEmpty || link.toLowerCase().contains('serie');

  factory MediaDetail.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    final rawSeasons = json['episodes'];
    final rawContext = json['context'];

    return MediaDetail(
      link: MediaFormatters.normalizeLink((json['link'] ?? '').toString()),
      title: (json['title'] ?? '').toString(),
      image: UrlResolver.resolve(json['image']?.toString()),
      backgroundImage: json['backgroundImage'] != null
          ? UrlResolver.resolve(json['backgroundImage'].toString())
          : null,
      rating: json['rating']?.toString(),
      year: json['year']?.toString(),
      duration: json['duration']?.toString(),
      tags: rawTags is List
          ? rawTags.map((e) => e.toString()).toList(growable: false)
          : const [],
      caption: json['caption']?.toString(),
      type: json['type']?.toString(),
      provider: json['provider']?.toString(),
      context: rawContext is Map<String, dynamic> ? rawContext : null,
      seasons: rawSeasons is List
          ? rawSeasons
              .whereType<Map<String, dynamic>>()
              .map(Season.fromJson)
              .toList(growable: false)
          : const [],
    );
  }
}

import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';

class MediaItem {
  const MediaItem({
    required this.link,
    required this.image,
    required this.title,
    this.id,
    this.rating = '',
    this.year = '',
    this.type,
    this.provider,
    this.context,
  });

  final String? id;
  final String link;
  final String image;
  final String rating;
  final String title;
  final String year;
  final String? type;
  final String? provider;
  final Map<String, dynamic>? context;

  bool get isSerie => type == 'serie' || link.toLowerCase().contains('serie');

  factory MediaItem.fromJson(Map<String, dynamic> json, {String? fallbackProvider}) {
    final rawContext = json['context'];
    return MediaItem(
      id: json['id']?.toString(),
      link: MediaFormatters.normalizeLink((json['link'] ?? '').toString()),
      image: UrlResolver.resolve(json['image']?.toString()),
      rating: (json['rating'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      year: (json['year'] ?? '').toString(),
      type: json['type']?.toString(),
      provider: json['provider']?.toString() ?? fallbackProvider,
      context: rawContext is Map<String, dynamic> ? rawContext : null,
    );
  }
}

import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';

class FavoriteItem {
  const FavoriteItem({
    required this.link,
    required this.title,
    required this.image,
    this.rating,
    this.year,
    this.backgroundImage,
    this.duration,
    this.caption,
    this.tags,
    this.type,
    this.provider,
  });

  final String link;
  final String title;
  final String image;
  final String? rating;
  final String? year;
  final String? backgroundImage;
  final String? duration;
  final String? caption;
  final List<String>? tags;
  final String? type;
  final String? provider;

  String get normalizedLink => MediaFormatters.normalizeLink(link);

  factory FavoriteItem.fromJson(Map<String, dynamic> json) {
    final rawTags = json['tags'];
    return FavoriteItem(
      link: MediaFormatters.normalizeLink((json['link'] ?? '').toString()),
      title: (json['title'] ?? '').toString(),
      image: UrlResolver.resolve(json['image']?.toString()),
      rating: json['rating']?.toString(),
      year: json['year']?.toString(),
      backgroundImage: json['backgroundImage'] != null
          ? UrlResolver.resolve(json['backgroundImage'].toString())
          : null,
      duration: json['duration']?.toString(),
      caption: json['caption']?.toString(),
      tags: rawTags is List
          ? rawTags.map((e) => e.toString()).toList(growable: false)
          : null,
      type: json['type']?.toString(),
      provider: json['provider']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'link': normalizedLink,
      'title': title,
      'image': image,
      if (rating != null) 'rating': rating,
      if (year != null) 'year': year,
      if (backgroundImage != null) 'backgroundImage': backgroundImage,
      if (duration != null) 'duration': duration,
      if (caption != null) 'caption': caption,
      if (tags != null) 'tags': tags,
      if (type != null) 'type': type,
      if (provider != null) 'provider': provider,
    };
  }
}

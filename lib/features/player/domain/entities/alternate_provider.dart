class AlternateProviderItem {
  const AlternateProviderItem({
    required this.provider,
    required this.providerName,
    required this.title,
    required this.link,
    this.image,
    this.year,
    this.type,
    this.context,
  });

  final String provider;
  final String providerName;
  final String title;
  final String link;
  final String? image;
  final String? year;
  final String? type;
  final Map<String, dynamic>? context;

  factory AlternateProviderItem.fromJson(Map<String, dynamic> json) {
    final rawContext = json['context'];
    return AlternateProviderItem(
      provider: (json['provider'] as String? ?? '').trim(),
      providerName: (json['providerName'] as String? ?? '').trim(),
      title: (json['title'] as String? ?? '').trim(),
      link: (json['link'] as String? ?? '').trim(),
      image: (json['image'] as String?)?.trim(),
      year: (json['year'] as String?)?.trim(),
      type: (json['type'] as String?)?.trim(),
      context: rawContext is Map
          ? Map<String, dynamic>.from(rawContext)
          : null,
    );
  }
}

class AlternateProvidersResponse {
  const AlternateProvidersResponse({
    required this.query,
    required this.alternatives,
  });

  final String query;
  final List<AlternateProviderItem> alternatives;

  factory AlternateProvidersResponse.fromJson(Map<String, dynamic> json) {
    final rawList = json['alternatives'];
    final items = <AlternateProviderItem>[];
    if (rawList is List) {
      for (final entry in rawList) {
        if (entry is Map) {
          final parsed = AlternateProviderItem.fromJson(
            Map<String, dynamic>.from(entry),
          );
          if (parsed.provider.isNotEmpty && parsed.link.isNotEmpty) {
            items.add(parsed);
          }
        }
      }
    }
    return AlternateProvidersResponse(
      query: (json['query'] as String? ?? '').trim(),
      alternatives: items,
    );
  }
}

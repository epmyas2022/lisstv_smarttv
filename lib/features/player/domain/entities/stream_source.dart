import 'package:lisstv_smarttv/core/utils/url_resolver.dart';

class StreamSource {
  const StreamSource({
    this.url,
    this.fallbackUrl,
    this.headers = const {},
    this.directSegments = false,
    this.referer,
  });

  final String? url;
  final String? fallbackUrl;
  final Map<String, String> headers;
  final bool directSegments;
  final String? referer;

  Map<String, String> get effectiveHeaders {
    final map = <String, String>{...headers};
    final hasReferer = map.keys.any((k) => k.toLowerCase() == 'referer');
    if (!hasReferer && referer != null && referer!.trim().isNotEmpty) {
      map['Referer'] = referer!.trim();
    }
    return map;
  }

  String? get primaryUrl {
    final resolved = UrlResolver.resolve(url);
    return resolved.isNotEmpty ? resolved : null;
  }

  String? get resolvedFallbackUrl {
    final resolved = UrlResolver.resolve(fallbackUrl);
    return resolved.isNotEmpty ? resolved : null;
  }

  factory StreamSource.fromJson(Map<String, dynamic> json) {
    final rawHeaders = json['headers'];
    final headers = <String, String>{};
    if (rawHeaders is Map) {
      for (final entry in rawHeaders.entries) {
        final key = entry.key.toString();
        final value = entry.value?.toString().trim() ?? '';
        if (key.isNotEmpty && value.isNotEmpty) {
          headers[key] = value;
        }
      }
    }
    return StreamSource(
      url: json['url']?.toString(),
      fallbackUrl: json['fallbackUrl']?.toString(),
      headers: headers,
      directSegments: json['directSegments'] == true,
      referer: json['referer']?.toString(),
    );
  }
}

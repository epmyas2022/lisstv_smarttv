import 'package:lisstv_smarttv/core/utils/media_formatters.dart';

enum WatchNextKind { continueWatching, nextEpisode }

class WatchNextProgram {
  const WatchNextProgram({
    required this.internalId,
    required this.title,
    required this.description,
    required this.posterArtUri,
    required this.isSerie,
    required this.kind,
    required this.positionMs,
    required this.durationMs,
    required this.intentUri,
  });

  final String internalId;
  final String title;
  final String description;
  final String posterArtUri;
  final bool isSerie;
  final WatchNextKind kind;
  final int positionMs;
  final int durationMs;
  final Uri intentUri;

  static Uri buildPlayDeepLink({
    required String link,
    String? provider,
    int startTimeSeconds = 0,
    String? title,
    String? image,
    String? backgroundImage,
  }) {
    final normalized = MediaFormatters.normalizeLink(link);
    final query = <String, String>{
      'link': normalized,
      if (provider != null && provider.isNotEmpty) 'provider': provider,
      'startTime': '${startTimeSeconds < 0 ? 0 : startTimeSeconds}',
      if (title != null && title.isNotEmpty) 'title': title,
      if (image != null && image.isNotEmpty) 'image': image,
      if (backgroundImage != null && backgroundImage.isNotEmpty)
        'bg': backgroundImage,
    };
    return Uri(scheme: 'lisstv', host: 'play', queryParameters: query);
  }

  Map<String, Object?> toMap() {
    return {
      'internalId': MediaFormatters.normalizeLink(internalId),
      'title': title,
      'description': description,
      'posterArtUri': posterArtUri,
      'isSerie': isSerie,
      'kind': kind == WatchNextKind.nextEpisode ? 'next' : 'continue',
      'positionMs': positionMs < 0 ? 0 : positionMs,
      'durationMs': durationMs < 0 ? 0 : durationMs,
      'intentUri': intentUri.toString(),
    };
  }
}

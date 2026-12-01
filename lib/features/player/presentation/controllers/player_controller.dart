import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/core/network/network_providers.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/episode.dart';
import 'package:lisstv_smarttv/features/detail/domain/repositories/detail_repository.dart';
import 'package:lisstv_smarttv/features/detail/presentation/controllers/detail_controller.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/continue_watching_repository.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/continue_watching_controller.dart';
import 'package:lisstv_smarttv/features/player/data/stream_api_repository.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/playback_request.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/stream_source.dart';
import 'package:lisstv_smarttv/features/player/domain/repositories/stream_repository.dart';

final streamRepositoryProvider = Provider<StreamRepository>(
  (ref) => StreamApiRepository(ref.watch(apiClientProvider)),
);

String? resolvePlaybackProvider({
  String? primary,
  String? fallback,
  Map<String, dynamic>? primaryContext,
  Map<String, dynamic>? fallbackContext,
}) {
  final candidates = <Object?>[
    primary,
    fallback,
    primaryContext?['provider'],
    fallbackContext?['provider'],
  ];
  for (final candidate in candidates) {
    if (candidate is String) {
      final trimmed = candidate.trim();
      if (trimmed.isNotEmpty) return trimmed;
    }
  }
  return null;
}

bool shouldUseLocalHlsProxy({
  required String url,
  StreamSource? source,
  String? provider,
}) {
  if (source?.directSegments == true) return false;
  if (provider?.trim().toLowerCase() == 'gnula') return false;
  final uri = Uri.tryParse(url);
  if (uri != null) {
    final hasDirectSegmentsParam = uri.queryParameters.entries.any(
      (entry) =>
          entry.key.toLowerCase() == 'directsegments' &&
          entry.value.toLowerCase() == 'true',
    );
    if (hasDirectSegmentsParam) return false;
  } else if (url.toLowerCase().contains('directsegments=true')) {
    return false;
  }
  return true;
}

class ResolvedPlaybackSession {
  const ResolvedPlaybackSession({
    required this.request,
    required this.source,
  });

  final PlaybackRequest request;
  final StreamSource source;
}

class PlaybackSessionResolver {
  PlaybackSessionResolver({
    required this.streamRepo,
    required this.continueRepo,
    required this.detailRepo,
  });

  final StreamRepository streamRepo;
  final ContinueWatchingRepository continueRepo;
  final DetailRepository detailRepo;

  Future<ResolvedPlaybackSession> resolve(
    PlaybackRequest initialRequest, {
    bool needsHydration = false,
  }) async {
    var hydrated = initialRequest;

    if (needsHydration) {
      hydrated = await _hydrateRequest(initialRequest);
    }

    final source = await streamRepo.resolveStream(hydrated);
    return ResolvedPlaybackSession(request: hydrated, source: source);
  }

  Future<PlaybackRequest> _hydrateRequest(PlaybackRequest request) async {
    final targetLink = request.normalizedLink;
    try {
      final list = await continueRepo.fetchAll();
      final match = list
          .where((item) => item.normalizedLink == targetLink)
          .firstOrNull;
      if (match != null) {
        return PlaybackRequest.fromContinueWatching(match);
      }
    } catch (_) {
      // Fall through to detail hydration if PocketBase lookup fails.
    }

    try {
      final baseLink = targetLink.split('#').first;
      final detail = await detailRepo.getDetail(
        baseLink,
        provider: request.provider,
      );
      final hashMatch = RegExp(r'#s(\d+)-e(\d+)', caseSensitive: false)
          .firstMatch(targetLink);

      Episode? matchedEpisode;
      for (final season in detail.seasons) {
        for (final ep in season.episodes) {
          if (ep.link == targetLink) {
            matchedEpisode = ep;
            break;
          }
          if (hashMatch != null &&
              season.season == hashMatch.group(1) &&
              ep.numberEpisode == hashMatch.group(2)) {
            matchedEpisode = ep;
            break;
          }
        }
        if (matchedEpisode != null) break;
      }

      if (matchedEpisode != null) {
        final nextChain = buildNextEpisodeChain(
          seriesTitle: detail.title,
          seasons: detail.seasons,
          current: matchedEpisode,
          provider: detail.provider ?? request.provider,
          backgroundImage: detail.backgroundImage,
        );
        final mergedEpContext = <String, dynamic>{
          ...?detail.context,
          ...?matchedEpisode.context,
          ...?request.context,
        };
        return request.copyWith(
          title: '${detail.title} - ${matchedEpisode.title}',
          image: matchedEpisode.image.isNotEmpty
              ? matchedEpisode.image
              : (detail.image.isNotEmpty ? detail.image : request.image),
          backgroundImage: detail.backgroundImage ?? request.backgroundImage,
          provider: (matchedEpisode.context?['provider'] as String?) ??
              detail.provider ??
              request.provider,
          context: mergedEpContext.isNotEmpty ? mergedEpContext : null,
          next: nextChain,
        );
      }

      final mergedContext = <String, dynamic>{
        ...?detail.context,
        ...?request.context,
        if (hashMatch != null) ...{
          'season': int.tryParse(hashMatch.group(1) ?? ''),
          'episode': int.tryParse(hashMatch.group(2) ?? ''),
        },
      };
      return request.copyWith(
        title: detail.title.isNotEmpty ? detail.title : request.title,
        image: detail.image.isNotEmpty ? detail.image : request.image,
        backgroundImage: detail.backgroundImage ?? request.backgroundImage,
        provider: detail.provider ?? request.provider,
        context: mergedContext.isNotEmpty ? mergedContext : null,
      );
    } catch (_) {
      return request;
    }
  }
}

final playbackSessionResolverProvider = Provider<PlaybackSessionResolver>(
  (ref) => PlaybackSessionResolver(
    streamRepo: ref.watch(streamRepositoryProvider),
    continueRepo: ref.watch(continueWatchingRepositoryProvider),
    detailRepo: ref.watch(detailRepositoryProvider),
  ),
);

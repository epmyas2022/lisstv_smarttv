import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/core/network/network_providers.dart';
import 'package:lisstv_smarttv/features/detail/data/detail_api_repository.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/media_detail.dart';
import 'package:lisstv_smarttv/features/detail/domain/repositories/detail_repository.dart';

class DetailQuery {
  const DetailQuery({required this.link, this.provider});

  final String link;
  final String? provider;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DetailQuery && link == other.link && provider == other.provider;

  @override
  int get hashCode => Object.hash(link, provider);
}

final detailRepositoryProvider = Provider<DetailRepository>(
  (ref) => DetailApiRepository(ref.watch(apiClientProvider)),
);

final detailControllerProvider =
    FutureProvider.family<MediaDetail, DetailQuery>((ref, query) {
      return ref
          .watch(detailRepositoryProvider)
          .getDetail(query.link, provider: query.provider);
    });

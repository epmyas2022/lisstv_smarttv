import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/network/api_client.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/catalog_page.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/media_item.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/provider_info.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/catalog_repository.dart';

class CatalogApiRepository implements CatalogRepository {
  CatalogApiRepository(this._api);

  final ApiClient _api;

  @override
  Future<ProvidersResult> getProviders() async {
    final json = await _api.getJson('/api/v1/providers');
    final rawList = json['providers'];
    final providers = rawList is List
        ? rawList
            .whereType<Map<String, dynamic>>()
            .map(ProviderInfo.fromJson)
            .toList(growable: false)
        : const <ProviderInfo>[];

    return ProvidersResult(
      activeProvider:
          (json['activeProvider'] as String?) ?? AppConfig.defaultProviderId,
      providers: providers,
    );
  }

  @override
  Future<CatalogPage> getCatalog({
    String? provider,
    String? filter,
    String? search,
    int page = 1,
  }) async {
    final query = <String, dynamic>{
      'page': page,
      if (provider != null && provider.isNotEmpty) 'provider': provider,
      if (filter != null && filter.isNotEmpty) 'filter': filter,
      if (search != null && search.isNotEmpty) 'search': search,
    };

    final json = await _api.getJson('/api/v1/catalog', query: query);
    final resolvedProvider =
        (json['provider'] as String?) ?? provider ?? AppConfig.defaultProviderId;
    final rawItems = json['items'];
    final items = rawItems is List
        ? rawItems
            .whereType<Map<String, dynamic>>()
            .map((e) => MediaItem.fromJson(e, fallbackProvider: resolvedProvider))
            .toList(growable: false)
        : const <MediaItem>[];

    final lastPage = (json['lastPageNumber'] as num?)?.toInt() ?? 1;
    final hasMore = json['hasMore'] is bool
        ? json['hasMore'] as bool
        : page < lastPage;

    return CatalogPage(
      provider: resolvedProvider,
      lastPageNumber: lastPage,
      hasMore: hasMore,
      items: items,
    );
  }
}

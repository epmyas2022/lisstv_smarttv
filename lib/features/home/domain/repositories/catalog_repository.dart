import 'package:lisstv_smarttv/features/home/domain/entities/catalog_page.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/provider_info.dart';

abstract class CatalogRepository {
  Future<ProvidersResult> getProviders();

  Future<CatalogPage> getCatalog({
    String? provider,
    String? filter,
    String? search,
    int page = 1,
  });
}

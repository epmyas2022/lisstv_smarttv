import 'package:lisstv_smarttv/core/network/api_client.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/features/detail/domain/entities/media_detail.dart';
import 'package:lisstv_smarttv/features/detail/domain/repositories/detail_repository.dart';

class DetailApiRepository implements DetailRepository {
  DetailApiRepository(this._api);

  final ApiClient _api;

  @override
  Future<MediaDetail> getDetail(String link, {String? provider}) async {
    final normalized = MediaFormatters.normalizeLink(link);
    final json = await _api.getJson(
      '/api/v1/detail',
      query: {
        'link': normalized,
        if (provider != null && provider.isNotEmpty) 'provider': provider,
      },
    );
    return MediaDetail.fromJson(json);
  }
}

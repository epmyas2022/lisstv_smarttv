import 'package:lisstv_smarttv/features/detail/domain/entities/media_detail.dart';

abstract class DetailRepository {
  Future<MediaDetail> getDetail(String link, {String? provider});
}

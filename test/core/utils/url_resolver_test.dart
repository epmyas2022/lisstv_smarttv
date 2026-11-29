import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';

void main() {
  group('UrlResolver.resolve', () {
    test('resolves relative proxy URLs without double slashes', () {
      expect(
        UrlResolver.resolve(
          '/api/image?url=abc',
          baseUrl: 'https://lisstv.isaacdev.site/',
        ),
        'https://lisstv.isaacdev.site/api/image?url=abc',
      );
      expect(
        UrlResolver.resolve(
          'api/video/m3u8?url=xyz',
          baseUrl: 'https://lisstv.isaacdev.site',
        ),
        'https://lisstv.isaacdev.site/api/video/m3u8?url=xyz',
      );
    });

    test('preserves absolute http/https URLs and handles null or blank', () {
      expect(
        UrlResolver.resolve('https://image.tmdb.org/t/p/original/abc.jpg'),
        'https://image.tmdb.org/t/p/original/abc.jpg',
      );
      expect(UrlResolver.resolve('   '), '');
      expect(UrlResolver.resolve(null), '');
    });
  });
}

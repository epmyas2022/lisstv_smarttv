import 'package:flutter_test/flutter_test.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';

void main() {
  group('MediaFormatters', () {
    test('cleans duplicated titles, extracts year, strips star, normalizes link', () {
      expect(MediaFormatters.cleanTitle('BatmanBatman'), 'Batman');
      expect(MediaFormatters.cleanTitle('  Dune  '), 'Dune');
      expect(MediaFormatters.cleanYear('Estreno 2026 HD'), '2026');
      expect(MediaFormatters.cleanRating('★ 8.4 '), '8.4');
      expect(
        MediaFormatters.normalizeLink('/pelicula/dune/player/'),
        '/pelicula/dune',
      );
      expect(MediaFormatters.normalizeLink('/serie/dark/player'), '/serie/dark');
    });

    test('formats playback time and remaining duration', () {
      expect(MediaFormatters.formatTime(125), '2:05');
      expect(MediaFormatters.formatTime(3665), '61:05');
      expect(MediaFormatters.formatRemaining(20), '< 1 min');
      expect(MediaFormatters.formatRemaining(60), '1 min restante');
      expect(MediaFormatters.formatRemaining(1200), '20 min restantes');
      expect(MediaFormatters.formatRemaining(3700), '1h 2m restantes');
    });

    test('formats estimated finish clock time', () {
      final base = DateTime(2026, 12, 2, 21, 15, 0);
      expect(
        MediaFormatters.formatEndsAt(1800, now: base),
        'Termina a las 21:45',
      );
      expect(
        MediaFormatters.formatEndsAt(10800, now: base),
        'Termina a las 00:15',
      );
      expect(MediaFormatters.formatEndsAt(0, now: base), '');
      expect(MediaFormatters.formatEndsAt(-10, now: base), '');
    });
  });
}

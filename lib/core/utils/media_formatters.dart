class MediaFormatters {
  const MediaFormatters._();

  static final RegExp _yearPattern = RegExp(r'\b(19\d\d|20\d\d)\b');
  static final RegExp _playerSuffix = RegExp(r'/player/?$', caseSensitive: false);

  static String cleanTitle(String? title) {
    if (title == null) return '';
    final trimmed = title.trim();
    if (trimmed.length >= 6 && trimmed.length.isEven) {
      final half = trimmed.length ~/ 2;
      final firstHalf = trimmed.substring(0, half);
      final secondHalf = trimmed.substring(half);
      if (firstHalf == secondHalf) return firstHalf;
    }
    return trimmed;
  }

  static String cleanYear(String? year) {
    if (year == null) return '';
    final trimmed = year.trim();
    if (trimmed.isEmpty) return '';
    final match = _yearPattern.firstMatch(trimmed);
    if (match != null) return match.group(0)!;
    return trimmed.length > 4 ? trimmed.substring(0, 4) : trimmed;
  }

  static String cleanRating(String? rating) {
    if (rating == null) return '';
    return rating.replaceAll('★', '').trim();
  }

  static String normalizeLink(String link) {
    return link.trim().replaceAll(_playerSuffix, '');
  }

  static String formatTime(double seconds) {
    if (!seconds.isFinite || seconds < 0) return '0:00';
    final total = seconds.floor();
    final minutes = total ~/ 60;
    final remSeconds = total % 60;
    return '$minutes:${remSeconds.toString().padLeft(2, '0')}';
  }

  static String formatRemaining(double seconds) {
    if (!seconds.isFinite || seconds <= 0) return 'Completado';
    final minutes = (seconds / 60).round();
    if (minutes < 1) return '< 1 min';
    if (minutes == 1) return '1 min restante';
    if (minutes < 60) return '$minutes min restantes';
    final hours = minutes ~/ 60;
    final rem = minutes % 60;
    return rem > 0 ? '${hours}h ${rem}m restantes' : '${hours}h restantes';
  }

  static String formatEndsAt(double remainingSeconds, {DateTime? now}) {
    if (!remainingSeconds.isFinite || remainingSeconds <= 0) return '';
    final end = (now ?? DateTime.now())
        .add(Duration(seconds: remainingSeconds.round()));
    final hh = end.hour.toString().padLeft(2, '0');
    final mm = end.minute.toString().padLeft(2, '0');
    return 'Termina a las $hh:$mm';
  }
}

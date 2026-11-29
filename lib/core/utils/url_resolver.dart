import 'package:lisstv_smarttv/app/config/app_config.dart';

class UrlResolver {
  const UrlResolver._();

  static String resolve(
    String? rawUrl, {
    String baseUrl = AppConfig.apiBaseUrl,
  }) {
    if (rawUrl == null) return '';
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty) return '';

    final lower = trimmed.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://')) {
      return trimmed;
    }

    final cleanBase = baseUrl.trim().replaceAll(RegExp(r'/+$'), '');
    final cleanPath = trimmed.startsWith('/') ? trimmed : '/$trimmed';
    return '$cleanBase$cleanPath';
  }
}

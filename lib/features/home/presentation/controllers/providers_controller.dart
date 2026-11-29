import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/network/network_providers.dart';
import 'package:lisstv_smarttv/features/home/data/catalog_api_repository.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/provider_info.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/catalog_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => CatalogApiRepository(ref.watch(apiClientProvider)),
);

class ProvidersState {
  const ProvidersState({
    required this.activeProviderId,
    required this.providers,
  });

  final String activeProviderId;
  final List<ProviderInfo> providers;

  ProviderInfo? get activeProvider {
    for (final p in providers) {
      if (p.id == activeProviderId) return p;
    }
    return providers.isNotEmpty ? providers.first : null;
  }

  bool get supportsMovies => activeProvider?.supportsMovies ?? true;
  bool get supportsSeries => activeProvider?.supportsSeries ?? true;
}

final providersControllerProvider =
    AsyncNotifierProvider<ProvidersController, ProvidersState>(
      ProvidersController.new,
    );

class ProvidersController extends AsyncNotifier<ProvidersState> {
  static const _prefKey = 'liss_active_provider';

  @override
  Future<ProvidersState> build() async {
    final result = await ref.read(catalogRepositoryProvider).getProviders();
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_prefKey);

    final validSaved = saved != null &&
        result.providers.any((p) => p.id == saved && p.enabled);

    final active = validSaved
        ? saved
        : (result.providers.any((p) => p.id == result.activeProvider && p.enabled)
            ? result.activeProvider
            : result.providers
                    .where((p) => p.enabled)
                    .map((p) => p.id)
                    .firstOrNull ??
                AppConfig.defaultProviderId);

    return ProvidersState(activeProviderId: active, providers: result.providers);
  }

  Future<void> selectProvider(String providerId) async {
    final current = state.valueOrNull;
    if (current == null || current.activeProviderId == providerId) return;
    final target = current.providers.where((p) => p.id == providerId && p.enabled);
    if (target.isEmpty) return;

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefKey, providerId);
    state = AsyncData(
      ProvidersState(
        activeProviderId: providerId,
        providers: current.providers,
      ),
    );
  }
}

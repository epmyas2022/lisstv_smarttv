import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/core/network/network_providers.dart';
import 'package:lisstv_smarttv/core/utils/media_formatters.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/home/data/pocketbase_continue_watching_repository.dart';
import 'package:lisstv_smarttv/features/home/domain/entities/continue_watching_item.dart';
import 'package:lisstv_smarttv/features/home/domain/repositories/continue_watching_repository.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_providers.dart';

final continueWatchingRepositoryProvider = Provider<ContinueWatchingRepository>(
  (ref) => PocketBaseContinueWatchingRepository(
    ref.watch(pocketBaseClientProvider),
  ),
);

final continueWatchingControllerProvider = AsyncNotifierProvider<
    ContinueWatchingController, List<ContinueWatchingItem>>(
  ContinueWatchingController.new,
);

class ContinueWatchingController
    extends AsyncNotifier<List<ContinueWatchingItem>> {
  @override
  Future<List<ContinueWatchingItem>> build() async {
    final userId = ref.watch(
      authControllerProvider.select((a) => a.valueOrNull?.id),
    );
    if (userId == null) return const [];

    final items = await ref.read(continueWatchingRepositoryProvider).fetchAll();
    await ref.read(tvLauncherBridgeProvider).syncWatchNextList(
          items.map((item) => item.toWatchNextProgram()).toList(growable: false),
        );
    return items;
  }

  Future<void> refresh() async {
    final items = await ref.read(continueWatchingRepositoryProvider).fetchAll();
    state = AsyncData(items);
    await ref.read(tvLauncherBridgeProvider).syncWatchNextList(
          items.map((item) => item.toWatchNextProgram()).toList(growable: false),
        );
  }

  Future<void> remove(String link) async {
    final normalized = MediaFormatters.normalizeLink(link);
    final current = state.valueOrNull ?? const [];
    state = AsyncData(
      current.where((item) => item.normalizedLink != normalized).toList(),
    );
    await ref.read(continueWatchingRepositoryProvider).remove(normalized);
    await ref.read(tvLauncherBridgeProvider).removeWatchNext(normalized);
  }
}

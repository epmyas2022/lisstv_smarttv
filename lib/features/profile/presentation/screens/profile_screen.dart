import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/profile/presentation/controllers/profile_controller.dart';
import 'package:lisstv_smarttv/features/profile/presentation/widgets/avatar_picker_grid.dart';
import 'package:lisstv_smarttv/features/profile/presentation/widgets/playback_preferences_section.dart';
import 'package:lisstv_smarttv/features/profile/presentation/widgets/profile_header_card.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key, required this.onBack});

  final VoidCallback onBack;

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _updating = false;
  String? _statusMessage;

  Future<void> _selectAvatar(String url) async {
    setState(() {
      _updating = true;
      _statusMessage = null;
    });
    try {
      await ref.read(profileActionsProvider).selectAvatar(url);
      if (mounted) {
        setState(() => _statusMessage = 'Avatar actualizado correctamente.');
      }
    } catch (_) {
      if (mounted) {
        setState(() => _statusMessage = 'No se pudo actualizar el avatar.');
      }
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    final avatarsAsync = ref.watch(avatarsProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: user == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                horizontal: AppConfig.tvOverscanHorizontal,
                vertical: AppConfig.tvOverscanVertical + 12,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProfileHeaderCard(
                    user: user,
                    onBack: widget.onBack,
                    onLogout: () =>
                        ref.read(authControllerProvider.notifier).logout(),
                  ),
                  const SizedBox(height: 28),
                  const PlaybackPreferencesSection(),
                  const SizedBox(height: 32),
                  Text(
                    'Elegir avatar',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  if (_statusMessage != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _statusMessage!,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 14,
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  avatarsAsync.when(
                    loading: () => const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    error: (_, _) => const Text(
                      'No se pudieron cargar los avatares.',
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                    data: (avatars) => AvatarPickerGrid(
                      avatars: avatars,
                      updating: _updating,
                      onSelectAvatar: (item) => _selectAvatar(item.imageUrl),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

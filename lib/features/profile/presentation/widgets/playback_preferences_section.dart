import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/playback_preferences_controller.dart';
import 'package:material_ui/material_ui.dart';

class PlaybackPreferencesSection extends ConsumerWidget {
  const PlaybackPreferencesSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(playbackPreferencesProvider).valueOrNull ??
        const PlaybackPreferences();
    final notifier = ref.read(playbackPreferencesProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 22,
              decoration: BoxDecoration(
                color: AppColors.brand,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'Preferencias de reproducción',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.surfaceBorder),
          ),
          child: Column(
            children: [
              _PreferenceRow(
                icon: Icons.skip_next_rounded,
                title: 'Auto-reproducir siguiente episodio',
                subtitle: 'Cuenta regresiva automática en los últimos 15s.',
                options: [
                  _PrefOption(
                    label: 'Activado',
                    selected: prefs.autoPlayNextEpisode,
                    onSelect: () => notifier.setAutoPlayNextEpisode(true),
                  ),
                  _PrefOption(
                    label: 'Desactivado',
                    selected: !prefs.autoPlayNextEpisode,
                    onSelect: () => notifier.setAutoPlayNextEpisode(false),
                  ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(color: AppColors.surfaceBorder, height: 1),
              ),
              _PreferenceRow(
                icon: Icons.fast_forward_rounded,
                title: 'Salto al adelantar / retroceder',
                subtitle: 'Segundos por pulsación en el control remoto.',
                options: [
                  for (final sec in const [10, 15, 30])
                    _PrefOption(
                      label: '${sec}s',
                      selected: prefs.seekStepSeconds == sec,
                      onSelect: () => notifier.setSeekStepSeconds(sec),
                    ),
                ],
              ),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 14),
                child: Divider(color: AppColors.surfaceBorder, height: 1),
              ),
              _PreferenceRow(
                icon: Icons.speed_rounded,
                title: 'Colchón de buffer inicial',
                subtitle:
                    'Tiempo máximo de precarga para mantener máxima calidad sin cortes.',
                options: [
                  _PrefOption(
                    label: 'Rápido (3s)',
                    selected: prefs.bufferProfile == BufferProfile.fast,
                    onSelect: () =>
                        notifier.setBufferProfile(BufferProfile.fast),
                  ),
                  _PrefOption(
                    label: 'Equilibrado (7s)',
                    selected: prefs.bufferProfile == BufferProfile.balanced,
                    onSelect: () =>
                        notifier.setBufferProfile(BufferProfile.balanced),
                  ),
                  _PrefOption(
                    label: 'Máximo (12s)',
                    selected: prefs.bufferProfile == BufferProfile.high,
                    onSelect: () =>
                        notifier.setBufferProfile(BufferProfile.high),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PreferenceRow extends StatelessWidget {
  const _PreferenceRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.options,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final List<_PrefOption> options;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: AppColors.brand.withValues(alpha: 0.16),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: AppColors.brand, size: 22),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: options,
        ),
      ],
    );
  }
}

class _PrefOption extends StatefulWidget {
  const _PrefOption({
    required this.label,
    required this.selected,
    required this.onSelect,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelect;

  @override
  State<_PrefOption> createState() => _PrefOptionState();
}

class _PrefOptionState extends State<_PrefOption> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      ensureVisible: true,
      focusScale: 1.06,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      onFocusChange: (f) {
        if (_focused != f) setState(() => _focused = f);
      },
      onSelect: widget.onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: _focused
              ? Colors.white
              : (widget.selected
                  ? AppColors.brand
                  : AppColors.surfaceHover),
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: _focused
                ? Colors.white
                : (widget.selected
                    ? AppColors.brand
                    : AppColors.surfaceBorder),
          ),
        ),
        child: Text(
          widget.label,
          style: TextStyle(
            color: _focused ? AppColors.background : AppColors.textPrimary,
            fontSize: 13,
            fontWeight:
                widget.selected || _focused ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

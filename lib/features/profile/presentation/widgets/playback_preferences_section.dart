import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/player/presentation/controllers/playback_preferences_controller.dart';
import 'package:material_ui/material_ui.dart';

class PlaybackPreferencesSection extends ConsumerWidget {
  const PlaybackPreferencesSection({super.key});

  String _bufferLabel(BufferProfile profile) {
    switch (profile) {
      case BufferProfile.fast:
        return 'RÁPIDO';
      case BufferProfile.balanced:
        return 'EQUILIBRADO';
      case BufferProfile.high:
        return 'MÁXIMO';
    }
  }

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
              height: 16,
              decoration: BoxDecoration(
                color: AppColors.brand,
                borderRadius: BorderRadius.circular(2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x88E50914),
                    blurRadius: 8,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            const Text(
              'AJUSTES DEL REPRODUCTOR',
              style: TextStyle(
                color: AppColors.brand,
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.6,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          'Preferencias de reproducción',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
        ),
        const SizedBox(height: 18),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _BentoSettingCard(
                icon: Icons.skip_next_rounded,
                activeBadge:
                    prefs.autoPlayNextEpisode ? 'ACTIVADO' : 'DESACTIVADO',
                badgeActive: prefs.autoPlayNextEpisode,
                title: 'Auto-reproducir',
                subtitle:
                    'Inicia el siguiente episodio con cuenta regresiva al final.',
                options: [
                  _SegmentedOption(
                    label: 'Activado',
                    selected: prefs.autoPlayNextEpisode,
                    onSelect: () => notifier.setAutoPlayNextEpisode(true),
                  ),
                  _SegmentedOption(
                    label: 'Desactivado',
                    selected: !prefs.autoPlayNextEpisode,
                    onSelect: () => notifier.setAutoPlayNextEpisode(false),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: _BentoSettingCard(
                icon: Icons.fast_forward_rounded,
                activeBadge: '${prefs.seekStepSeconds} SEG',
                badgeActive: true,
                title: 'Salto de tiempo',
                subtitle:
                    'Segundos que adelanta o retrocede cada toque del control.',
                options: [
                  for (final sec in const [10, 15, 30])
                    _SegmentedOption(
                      label: '${sec}s',
                      selected: prefs.seekStepSeconds == sec,
                      onSelect: () => notifier.setSeekStepSeconds(sec),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              child: _BentoSettingCard(
                icon: Icons.speed_rounded,
                activeBadge: _bufferLabel(prefs.bufferProfile),
                badgeActive: true,
                title: 'Colchón de buffer',
                subtitle:
                    'Precarga inicial para mantener máxima calidad sin cortes.',
                options: [
                  _SegmentedOption(
                    label: 'Rápido (3s)',
                    selected: prefs.bufferProfile == BufferProfile.fast,
                    onSelect: () =>
                        notifier.setBufferProfile(BufferProfile.fast),
                  ),
                  _SegmentedOption(
                    label: 'Equilibrado (7s)',
                    selected: prefs.bufferProfile == BufferProfile.balanced,
                    onSelect: () =>
                        notifier.setBufferProfile(BufferProfile.balanced),
                  ),
                  _SegmentedOption(
                    label: 'Máximo (12s)',
                    selected: prefs.bufferProfile == BufferProfile.high,
                    onSelect: () =>
                        notifier.setBufferProfile(BufferProfile.high),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BentoSettingCard extends StatefulWidget {
  const _BentoSettingCard({
    required this.icon,
    required this.activeBadge,
    required this.badgeActive,
    required this.title,
    required this.subtitle,
    required this.options,
  });

  final IconData icon;
  final String activeBadge;
  final bool badgeActive;
  final String title;
  final String subtitle;
  final List<_SegmentedOption> options;

  @override
  State<_BentoSettingCard> createState() => _BentoSettingCardState();
}

class _BentoSettingCardState extends State<_BentoSettingCard> {
  bool _hasChildFocus = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (focused) {
        if (_hasChildFocus != focused) {
          setState(() => _hasChildFocus = focused);
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: _hasChildFocus
                ? const [Color(0xFF1C202B), Color(0xFF111319)]
                : const [Color(0xFF151820), Color(0xFF0E1015)],
          ),
          border: Border.all(
            color: _hasChildFocus
                ? const Color(0x88FFFFFF)
                : const Color(0x1FFFFFFF),
            width: _hasChildFocus ? 1.6 : 1.0,
          ),
          boxShadow: _hasChildFocus
              ? const [
                  BoxShadow(
                    color: Color(0x26FFFFFF),
                    blurRadius: 24,
                  ),
                  BoxShadow(
                    color: Color(0x88000000),
                    blurRadius: 22,
                    offset: Offset(0, 10),
                  ),
                ]
              : const [
                  BoxShadow(
                    color: Color(0x55000000),
                    blurRadius: 16,
                    offset: Offset(0, 6),
                  ),
                ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: _hasChildFocus
                        ? AppColors.brand
                        : AppColors.brand.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    widget.icon,
                    color: _hasChildFocus
                        ? AppColors.textPrimary
                        : AppColors.brand,
                    size: 22,
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: widget.badgeActive
                        ? AppColors.brand.withValues(alpha: 0.18)
                        : const Color(0x16FFFFFF),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: widget.badgeActive
                          ? AppColors.brand.withValues(alpha: 0.5)
                          : const Color(0x28FFFFFF),
                    ),
                  ),
                  child: Text(
                    widget.activeBadge,
                    style: TextStyle(
                      color: widget.badgeActive
                          ? AppColors.brand
                          : AppColors.textSecondary,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              widget.subtitle,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: widget.options,
            ),
          ],
        ),
      ),
    );
  }
}

class _SegmentedOption extends StatefulWidget {
  const _SegmentedOption({
    required this.label,
    required this.selected,
    required this.onSelect,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelect;

  @override
  State<_SegmentedOption> createState() => _SegmentedOptionState();
}

class _SegmentedOptionState extends State<_SegmentedOption> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      ensureVisible: true,
      focusScale: 1.06,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(10)),
      onFocusChange: (f) {
        if (_focused != f) setState(() => _focused = f);
      },
      onSelect: widget.onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
        decoration: BoxDecoration(
          color: _focused
              ? Colors.white
              : (widget.selected
                  ? AppColors.brand
                  : const Color(0x18FFFFFF)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: _focused
                ? Colors.white
                : (widget.selected
                    ? AppColors.brand
                    : const Color(0x24FFFFFF)),
          ),
          boxShadow: _focused
              ? const [
                  BoxShadow(
                    color: Color(0x4DFFFFFF),
                    blurRadius: 16,
                  ),
                ]
              : null,
        ),
        child: Text(
          widget.label,
          style: TextStyle(
            color: _focused ? AppColors.background : AppColors.textPrimary,
            fontSize: 12.5,
            fontWeight:
                widget.selected || _focused ? FontWeight.w800 : FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

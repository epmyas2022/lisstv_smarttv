import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:material_ui/material_ui.dart';

class SearchDiscoveryPanel extends StatelessWidget {
  const SearchDiscoveryPanel({
    super.key,
    required this.recentSearches,
    required this.onSelectQuery,
    required this.onRemoveRecent,
    required this.onClearAllRecent,
    this.firstFocusNode,
  });

  static const List<String> quickSuggestions = [
    'Acción',
    'Terror',
    'Ciencia ficción',
    'Comedia',
    'Anime',
    'Suspenso',
    'Drama',
    '2025',
    '2024',
    'Marvel',
  ];

  final List<String> recentSearches;
  final ValueChanged<String> onSelectQuery;
  final ValueChanged<String> onRemoveRecent;
  final VoidCallback onClearAllRecent;
  final FocusNode? firstFocusNode;

  @override
  Widget build(BuildContext context) {
    final hasRecent = recentSearches.isNotEmpty;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasRecent) ...[
            Row(
              children: [
                Container(
                  width: 4,
                  height: 18,
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Búsquedas recientes',
                  style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                ),
                const Spacer(),
                TvFocusable(
                  ensureVisible: false,
                  focusScale: 1.05,
                  focusBorderColor: Colors.white,
                  borderRadius: const BorderRadius.all(Radius.circular(999)),
                  onSelect: onClearAllRecent,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x1AFFFFFF),
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(color: const Color(0x28FFFFFF)),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.delete_outline_rounded,
                          size: 15,
                          color: AppColors.textSecondary,
                        ),
                        SizedBox(width: 6),
                        Text(
                          'Limpiar',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < recentSearches.length; i++)
                  _SearchChip(
                    focusNode: i == 0 ? firstFocusNode : null,
                    icon: Icons.history_rounded,
                    label: recentSearches[i],
                    onSelect: () => onSelectQuery(recentSearches[i]),
                    onLongPress: () => onRemoveRecent(recentSearches[i]),
                  ),
              ],
            ),
            const SizedBox(height: 28),
          ],
          Row(
            children: [
              Container(
                width: 4,
                height: 18,
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Explorar por tema',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < quickSuggestions.length; i++)
                _SearchChip(
                  focusNode: (!hasRecent && i == 0) ? firstFocusNode : null,
                  icon: Icons.trending_up_rounded,
                  label: quickSuggestions[i],
                  onSelect: () => onSelectQuery(quickSuggestions[i]),
                ),
            ],
          ),
          const SizedBox(height: 28),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0x14FFFFFF),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0x1FFFFFFF)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.mic_rounded,
                  color: AppColors.brand,
                  size: 18,
                ),
                SizedBox(width: 10),
                Flexible(
                  child: Text(
                    'Usa el botón de micrófono para buscar con tu voz o mantén OK en un historial para borrarlo.',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SearchChip extends StatefulWidget {
  const _SearchChip({
    required this.icon,
    required this.label,
    required this.onSelect,
    this.onLongPress,
    this.focusNode,
  });

  final IconData icon;
  final String label;
  final VoidCallback onSelect;
  final VoidCallback? onLongPress;
  final FocusNode? focusNode;

  @override
  State<_SearchChip> createState() => _SearchChipState();
}

class _SearchChipState extends State<_SearchChip> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      focusNode: widget.focusNode,
      ensureVisible: true,
      focusScale: 1.06,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      onFocusChange: (f) {
        if (_focused != f) setState(() => _focused = f);
      },
      onSelect: widget.onSelect,
      onLongPress: widget.onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: _focused ? Colors.white : AppColors.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(
            color: _focused ? Colors.white : AppColors.surfaceBorder,
          ),
          boxShadow: _focused
              ? const [
                  BoxShadow(
                    color: Color(0x40FFFFFF),
                    blurRadius: 16,
                  ),
                ]
              : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              widget.icon,
              size: 16,
              color: _focused ? AppColors.background : AppColors.brand,
            ),
            const SizedBox(width: 8),
            Text(
              widget.label,
              style: TextStyle(
                color: _focused ? AppColors.background : AppColors.textPrimary,
                fontSize: 14,
                fontWeight: _focused ? FontWeight.w700 : FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/controllers/live_tv_controller.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/widgets/live_channel_card.dart';
import 'package:material_ui/material_ui.dart';

class LiveChannelShelf extends StatefulWidget {
  const LiveChannelShelf({
    super.key,
    required this.visible,
    required this.activeChannel,
    required this.filteredChannels,
    required this.categories,
    required this.selectedCategory,
    required this.favoritesCount,
    required this.isActiveFavorite,
    required this.muted,
    required this.isFavorite,
    required this.onSelectCategory,
    required this.onSelectChannel,
    required this.onToggleFavorite,
    required this.onPrevChannel,
    required this.onNextChannel,
    required this.onToggleMute,
    required this.onOpenGuide,
    required this.onOpenSearch,
    this.activeSourceIndex = 0,
    this.onSelectSourceIndex,
    this.shelfFocusScopeNode,
    this.primaryFocusNode,
    this.onMoveUpToNavbar,
  });

  final bool visible;
  final LiveChannel activeChannel;
  final int activeSourceIndex;
  final List<LiveChannel> filteredChannels;
  final List<String> categories;
  final String selectedCategory;
  final int favoritesCount;
  final bool isActiveFavorite;
  final bool muted;
  final bool Function(String id) isFavorite;
  final ValueChanged<String> onSelectCategory;
  final ValueChanged<LiveChannel> onSelectChannel;
  final ValueChanged<int>? onSelectSourceIndex;
  final ValueChanged<String> onToggleFavorite;
  final VoidCallback onPrevChannel;
  final VoidCallback onNextChannel;
  final VoidCallback onToggleMute;
  final VoidCallback onOpenGuide;
  final VoidCallback onOpenSearch;
  final FocusScopeNode? shelfFocusScopeNode;
  final FocusNode? primaryFocusNode;
  final VoidCallback? onMoveUpToNavbar;

  @override
  State<LiveChannelShelf> createState() => _LiveChannelShelfState();
}

class _LiveChannelShelfState extends State<LiveChannelShelf> {
  final ScrollController _railController = ScrollController();
  final FocusNode _signalFocusNode = FocusNode(debugLabel: 'live_signal_pill');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
  }

  @override
  void didUpdateWidget(covariant LiveChannelShelf oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.visible &&
        (oldWidget.activeChannel.id != widget.activeChannel.id ||
            oldWidget.selectedCategory != widget.selectedCategory ||
            !oldWidget.visible)) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToActive());
    }
  }

  @override
  void dispose() {
    _railController.dispose();
    _signalFocusNode.dispose();
    super.dispose();
  }

  void _scrollToActive() {
    if (!mounted || !_railController.hasClients) return;
    final idx = widget.filteredChannels
        .indexWhere((c) => c.id == widget.activeChannel.id);
    if (idx < 0) return;
    const itemExtent = 212.0; // 196 card + 16 gap
    final maxScroll = _railController.position.maxScrollExtent;
    final viewport = _railController.position.viewportDimension;
    final target = (idx * itemExtent - (viewport / 2) + (itemExtent / 2))
        .clamp(0.0, maxScroll);
    _railController.animateTo(
      target,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  void _handleMoveUpFromActions() {
    if (widget.activeChannel.effectiveSources.length > 1 &&
        widget.onSelectSourceIndex != null &&
        _signalFocusNode.context != null &&
        _signalFocusNode.canRequestFocus) {
      _signalFocusNode.requestFocus();
      return;
    }
    widget.onMoveUpToNavbar?.call();
  }

  void _handleMoveDownFromSignals() {
    final target = widget.primaryFocusNode;
    if (target != null && target.context != null && target.canRequestFocus) {
      target.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = widget.activeChannel;
    final hasMultipleSignals =
        active.effectiveSources.length > 1 && widget.onSelectSourceIndex != null;

    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: AnimatedSlide(
          offset: widget.visible ? Offset.zero : const Offset(0, 0.12),
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutCubic,
          child: AnimatedOpacity(
            opacity: widget.visible ? 1.0 : 0.0,
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            child: RepaintBoundary(
              child: ExcludeFocus(
                excluding: !widget.visible,
                child: Container(
                padding: const EdgeInsets.fromLTRB(
                  AppConfig.tvOverscanHorizontal,
                  40,
                  AppConfig.tvOverscanHorizontal,
                  AppConfig.tvOverscanVertical,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.bottomCenter,
                    end: Alignment.topCenter,
                    colors: [
                      Color(0xF2000000),
                      Color(0xBF000000),
                      Colors.transparent,
                    ],
                    stops: [0.0, 0.62, 1.0],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Row 1: Active channel info + Apple TV frosted action cluster
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 8,
                                    height: 8,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFFF2D38),
                                      shape: BoxShape.circle,
                                      boxShadow: [
                                        BoxShadow(
                                          color: Color(0xE6FF2D38),
                                          blurRadius: 10,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'EN VIVO',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 1.0,
                                      color: Color(0xE6FFFFFF),
                                    ),
                                  ),
                                  const Text(
                                    '  ·  ',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0x59FFFFFF),
                                    ),
                                  ),
                                  Text(
                                    'Canal ${active.formattedNumber}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w500,
                                      color: Color(0xBFFFFFFF),
                                    ),
                                  ),
                                  const Text(
                                    '  ·  ',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: Color(0x59FFFFFF),
                                    ),
                                  ),
                                  Flexible(
                                    child: Text(
                                      active.group,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xBFFFFFFF),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                active.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 30,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -0.4,
                                  height: 1.15,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 16),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (hasMultipleSignals) ...[
                              FocusTraversalGroup(
                                policy: ReadingOrderTraversalPolicy(),
                                child: _SignalSegmentedPill(
                                  count: active.effectiveSources.length,
                                  activeIndex: widget.activeSourceIndex,
                                  firstSegmentFocusNode: _signalFocusNode,
                                  onSelect: widget.onSelectSourceIndex!,
                                  onMoveUp: widget.onMoveUpToNavbar,
                                  onMoveDown: _handleMoveDownFromSignals,
                                ),
                              ),
                              const SizedBox(height: 8),
                            ],
                            FocusTraversalGroup(
                              policy: ReadingOrderTraversalPolicy(),
                              child: Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _FrostedActionPill(
                                    focusNode: widget.primaryFocusNode,
                                    icon: Icons.chevron_left_rounded,
                                    label: 'Anterior',
                                    onSelect: widget.onPrevChannel,
                                    onMoveUp: _handleMoveUpFromActions,
                                  ),
                                  _FrostedActionPill(
                                    icon: Icons.chevron_right_rounded,
                                    label: 'Siguiente',
                                    trailingIcon: true,
                                    onSelect: widget.onNextChannel,
                                    onMoveUp: _handleMoveUpFromActions,
                                  ),
                                  _FrostedActionPill(
                                    icon: widget.isActiveFavorite
                                        ? Icons.favorite_rounded
                                        : Icons.favorite_border_rounded,
                                    iconColor: widget.isActiveFavorite
                                        ? const Color(0xFFFF2D38)
                                        : null,
                                    semanticLabel: widget.isActiveFavorite
                                        ? 'Quitar de favoritos'
                                        : 'Agregar a favoritos',
                                    onSelect: () =>
                                        widget.onToggleFavorite(active.id),
                                    onMoveUp: _handleMoveUpFromActions,
                                  ),
                                  _FrostedActionPill(
                                    icon: widget.muted
                                        ? Icons.volume_off_rounded
                                        : Icons.volume_up_rounded,
                                    semanticLabel: widget.muted
                                        ? 'Activar sonido'
                                        : 'Silenciar',
                                    onSelect: widget.onToggleMute,
                                    onMoveUp: _handleMoveUpFromActions,
                                  ),
                                  _FrostedActionPill(
                                    icon: Icons.search_rounded,
                                    label: 'Buscar canal',
                                    onSelect: widget.onOpenSearch,
                                    onMoveUp: _handleMoveUpFromActions,
                                  ),
                                  _FrostedActionPill(
                                    icon: Icons.grid_view_rounded,
                                    label: 'Guía completa',
                                    onSelect: widget.onOpenGuide,
                                    onMoveUp: _handleMoveUpFromActions,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    // Row 2: Category segmented pills
                    SizedBox(
                      height: 36,
                      child: FocusTraversalGroup(
                        policy: ReadingOrderTraversalPolicy(),
                        child: ListView(
                          scrollDirection: Axis.horizontal,
                          children: [
                            _CategoryPill(
                              label: 'Todos',
                              active:
                                  widget.selectedCategory == kLiveCategoryAll,
                              onSelect: () =>
                                  widget.onSelectCategory(kLiveCategoryAll),
                            ),
                            if (widget.favoritesCount > 0) ...[
                              const SizedBox(width: 8),
                              _CategoryPill(
                                label: 'Favoritos (${widget.favoritesCount})',
                                active: widget.selectedCategory ==
                                    kLiveCategoryFavorites,
                                onSelect: () => widget
                                    .onSelectCategory(kLiveCategoryFavorites),
                              ),
                            ],
                            for (final cat in widget.categories) ...[
                              const SizedBox(width: 8),
                              _CategoryPill(
                                label: cat,
                                active: widget.selectedCategory == cat,
                                onSelect: () => widget.onSelectCategory(cat),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    // Row 3: 16:9 focusable horizontal channel rail
                    SizedBox(
                      height: 178,
                      child: widget.filteredChannels.isEmpty
                          ? const Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'No hay canales en esta categoría.',
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Color(0x8CFFFFFF),
                                ),
                              ),
                            )
                          : FocusTraversalGroup(
                              policy: ReadingOrderTraversalPolicy(),
                              child: ListView.separated(
                                controller: _railController,
                                clipBehavior: Clip.none,
                                scrollDirection: Axis.horizontal,
                                addAutomaticKeepAlives: false,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 10,
                                  horizontal: 10,
                                ),
                                itemCount: widget.filteredChannels.length,
                                separatorBuilder: (_, _) =>
                                    const SizedBox(width: 16),
                                itemBuilder: (context, index) {
                                  final channel =
                                      widget.filteredChannels[index];
                                  return LiveChannelCard(
                                    key: ValueKey(channel.id),
                                    channel: channel,
                                    isActive: channel.id == active.id,
                                    isFavorite: widget.isFavorite(channel.id),
                                    compact: true,
                                    onSelect: widget.onSelectChannel,
                                    onToggleFavorite: widget.onToggleFavorite,
                                  );
                                },
                              ),
                            ),
                    ),
                  ],
                ),
              ),
            ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SignalSegmentedPill extends StatelessWidget {
  const _SignalSegmentedPill({
    required this.count,
    required this.activeIndex,
    required this.onSelect,
    this.firstSegmentFocusNode,
    this.onMoveUp,
    this.onMoveDown,
  });

  final int count;
  final int activeIndex;
  final ValueChanged<int> onSelect;
  final FocusNode? firstSegmentFocusNode;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 30,
      padding: const EdgeInsets.only(left: 11, right: 3),
      decoration: BoxDecoration(
        color: const Color(0x991C1C20),
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        border: Border.all(color: const Color(0x26FFFFFF)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 16,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.sensors_rounded,
            size: 13.5,
            color: Color(0xB3FFFFFF),
          ),
          const SizedBox(width: 5),
          const Text(
            'Señal',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w500,
              color: Color(0xBFFFFFFF),
            ),
          ),
          const SizedBox(width: 6),
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 2),
            _SignalSegmentButton(
              index: i,
              selected: i == activeIndex,
              focusNode: i == 0 ? firstSegmentFocusNode : null,
              onSelect: () => onSelect(i),
              onMoveUp: onMoveUp,
              onMoveDown: onMoveDown,
            ),
          ],
        ],
      ),
    );
  }
}

class _SignalSegmentButton extends StatefulWidget {
  const _SignalSegmentButton({
    required this.index,
    required this.selected,
    required this.onSelect,
    this.focusNode,
    this.onMoveUp,
    this.onMoveDown,
  });

  final int index;
  final bool selected;
  final VoidCallback onSelect;
  final FocusNode? focusNode;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  State<_SignalSegmentButton> createState() => _SignalSegmentButtonState();
}

class _SignalSegmentButtonState extends State<_SignalSegmentButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final button = Semantics(
      button: true,
      selected: widget.selected,
      label: 'Señal ${widget.index + 1}',
      child: TvFocusable(
        focusNode: widget.focusNode,
        ensureVisible: false,
        focusScale: 1.08,
        focusBorderColor: Colors.transparent,
        focusBorderWidth: 0,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        onFocusChange: (focused) {
          if (_focused != focused) {
            setState(() => _focused = focused);
          }
        },
        onSelect: widget.onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          constraints: const BoxConstraints(minWidth: 24),
          height: 24,
          padding: const EdgeInsets.symmetric(horizontal: 7),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: widget.selected
                ? Colors.white
                : (_focused
                    ? const Color(0x38FFFFFF)
                    : Colors.transparent),
            borderRadius: const BorderRadius.all(Radius.circular(999)),
            border: Border.all(
              color: _focused ? const Color(0xEBFFFFFF) : Colors.transparent,
              width: _focused ? 2.0 : 0.0,
            ),
          ),
          child: Text(
            '${widget.index + 1}',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: widget.selected
                  ? const Color(0xFF0A0A0C)
                  : (_focused ? Colors.white : const Color(0xBFFFFFFF)),
            ),
          ),
        ),
      ),
    );

    if (widget.onMoveUp == null && widget.onMoveDown == null) return button;
    return Focus(
      skipTraversal: true,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.arrowUp &&
            widget.onMoveUp != null) {
          widget.onMoveUp!();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowDown &&
            widget.onMoveDown != null) {
          widget.onMoveDown!();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: button,
    );
  }
}

class _FrostedActionPill extends StatefulWidget {
  const _FrostedActionPill({
    required this.icon,
    required this.onSelect,
    this.label,
    this.semanticLabel,
    this.iconColor,
    this.trailingIcon = false,
    this.focusNode,
    this.onMoveUp,
  });

  final IconData icon;
  final String? label;
  final String? semanticLabel;
  final Color? iconColor;
  final bool trailingIcon;
  final VoidCallback onSelect;
  final FocusNode? focusNode;
  final VoidCallback? onMoveUp;

  @override
  State<_FrostedActionPill> createState() => _FrostedActionPillState();
}

class _FrostedActionPillState extends State<_FrostedActionPill> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final isIconOnly = widget.label == null;
    final iconWidget = Icon(
      widget.icon,
      size: 16,
      color: widget.iconColor ??
          (_focused ? Colors.white : const Color(0xE6FFFFFF)),
    );

    final pill = Semantics(
      button: true,
      label: widget.semanticLabel ?? widget.label,
      child: TvFocusable(
        focusNode: widget.focusNode,
        ensureVisible: false,
        focusScale: 1.06,
        focusBorderColor: Colors.transparent,
        focusBorderWidth: 0,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        onFocusChange: (focused) {
          if (_focused != focused) {
            setState(() => _focused = focused);
          }
        },
        onSelect: widget.onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          height: 36,
          width: isIconOnly ? 36 : null,
          padding: isIconOnly
              ? EdgeInsets.zero
              : const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _focused
                ? const Color(0x38FFFFFF)
                : const Color(0x991C1C20),
            borderRadius: const BorderRadius.all(Radius.circular(999)),
            border: Border.all(
              color: _focused
                  ? const Color(0xEBFFFFFF)
                  : const Color(0x26FFFFFF),
              width: _focused ? 2.0 : 1.0,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x73000000),
                blurRadius: 20,
                offset: Offset(0, 8),
              ),
            ],
          ),
          child: isIconOnly
              ? iconWidget
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!widget.trailingIcon) ...[
                      iconWidget,
                      const SizedBox(width: 6),
                    ],
                    Text(
                      widget.label!,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                      ),
                    ),
                    if (widget.trailingIcon) ...[
                      const SizedBox(width: 6),
                      iconWidget,
                    ],
                  ],
                ),
        ),
      ),
    );

    if (widget.onMoveUp == null) return pill;
    return Focus(
      skipTraversal: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.arrowUp) {
          widget.onMoveUp!();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: pill,
    );
  }
}

class _CategoryPill extends StatefulWidget {
  const _CategoryPill({
    required this.label,
    required this.active,
    required this.onSelect,
  });

  final String label;
  final bool active;
  final VoidCallback onSelect;

  @override
  State<_CategoryPill> createState() => _CategoryPillState();
}

class _CategoryPillState extends State<_CategoryPill> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      focusScale: 1.05,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      onFocusChange: (focused) {
        if (_focused != focused) {
          setState(() => _focused = focused);
        }
      },
      onSelect: widget.onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: widget.active
              ? const Color(0xF2FFFFFF)
              : (_focused
                  ? const Color(0x30FFFFFF)
                  : const Color(0xA61C1C20)),
          borderRadius: const BorderRadius.all(Radius.circular(999)),
          border: Border.all(
            color: _focused
                ? const Color(0xEBFFFFFF)
                : (widget.active ? Colors.white : const Color(0x1FFFFFFF)),
            width: _focused ? 2.0 : 1.0,
          ),
        ),
        child: Text(
          widget.label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: widget.active ? FontWeight.w600 : FontWeight.w500,
            color: widget.active
                ? const Color(0xFF0A0A0C)
                : (_focused ? Colors.white : const Color(0xBFFFFFFF)),
          ),
        ),
      ),
    );
  }
}

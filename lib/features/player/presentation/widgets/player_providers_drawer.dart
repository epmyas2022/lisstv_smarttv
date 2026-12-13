import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/utils/url_resolver.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/alternate_provider.dart';
import 'package:material_ui/material_ui.dart';

class PlayerProvidersDrawer extends StatefulWidget {
  const PlayerProvidersDrawer({
    super.key,
    required this.contentTitle,
    required this.alternatives,
    required this.loading,
    this.error,
    this.resolvingProvider,
    this.activeProvider,
    this.itemErrors = const {},
    required this.onSelect,
    required this.onClose,
    this.onRetry,
  });

  final String contentTitle;
  final List<AlternateProviderItem> alternatives;
  final bool loading;
  final String? error;
  final String? resolvingProvider;
  final String? activeProvider;
  final Map<String, String> itemErrors;
  final ValueChanged<AlternateProviderItem> onSelect;
  final VoidCallback onClose;
  final VoidCallback? onRetry;

  @override
  State<PlayerProvidersDrawer> createState() => _PlayerProvidersDrawerState();
}

class _PlayerProvidersDrawerState extends State<PlayerProvidersDrawer> {
  final FocusNode _refreshFocusNode = FocusNode(
    debugLabel: 'providers_drawer_refresh_btn',
  );
  final FocusNode _closeFocusNode = FocusNode(
    debugLabel: 'providers_drawer_close_btn',
  );
  final FocusNode _firstCardFocusNode = FocusNode(
    debugLabel: 'providers_drawer_first_card',
  );

  bool get _hasCards =>
      !widget.loading &&
      widget.error == null &&
      widget.alternatives.isNotEmpty;

  bool get _showRefresh => widget.onRetry != null && !widget.loading;

  @override
  void initState() {
    super.initState();
    _requestInitialFocus();
  }

  @override
  void didUpdateWidget(covariant PlayerProvidersDrawer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hadCards = !oldWidget.loading &&
        oldWidget.error == null &&
        oldWidget.alternatives.isNotEmpty;
    if (!hadCards && _hasCards) {
      _requestFocus(_firstCardFocusNode);
    } else if (hadCards && !_hasCards) {
      _requestFocus(_closeFocusNode);
    }
  }

  @override
  void dispose() {
    _refreshFocusNode.dispose();
    _closeFocusNode.dispose();
    _firstCardFocusNode.dispose();
    super.dispose();
  }

  void _requestInitialFocus() {
    _requestFocus(_hasCards ? _firstCardFocusNode : _closeFocusNode);
  }

  void _requestFocus(FocusNode node) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (node.canRequestFocus) {
        node.requestFocus();
      }
    });
  }

  KeyEventResult _handleHeaderKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowRight && _refreshFocusNode.hasFocus) {
      if (_closeFocusNode.canRequestFocus) {
        _closeFocusNode.requestFocus();
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowLeft &&
        _closeFocusNode.hasFocus &&
        _showRefresh) {
      if (_refreshFocusNode.canRequestFocus) {
        _refreshFocusNode.requestFocus();
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowDown && _hasCards) {
      if (_firstCardFocusNode.canRequestFocus) {
        _firstCardFocusNode.requestFocus();
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  KeyEventResult _handleCardsKey(FocusNode _, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
      final target = _showRefresh ? _refreshFocusNode : _closeFocusNode;
      if (target.canRequestFocus) {
        target.requestFocus();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return FocusScope(
      autofocus: true,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            (event.logicalKey == LogicalKeyboardKey.escape ||
                event.logicalKey == LogicalKeyboardKey.goBack)) {
          widget.onClose();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          GestureDetector(
            onTap: widget.onClose,
            child: const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x55000000),
                    Color(0xCC090A0C),
                    Color(0xFA090A0C),
                  ],
                  stops: [0.0, 0.42, 0.72],
                ),
              ),
              child: SizedBox.expand(),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(
                AppConfig.tvOverscanHorizontal,
                22,
                AppConfig.tvOverscanHorizontal,
                AppConfig.tvOverscanVertical,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Focus(
                    canRequestFocus: false,
                    skipTraversal: true,
                    onKeyEvent: _handleHeaderKey,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    width: 3,
                                    height: 13,
                                    decoration: BoxDecoration(
                                      color: AppColors.brand,
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  const Text(
                                    'OTROS PROVEEDORES',
                                    style: TextStyle(
                                      color: AppColors.brand,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      letterSpacing: 1.2,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                widget.contentTitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.w800),
                              ),
                            ],
                          ),
                        ),
                        if (_showRefresh) ...[
                          const SizedBox(width: 12),
                          TvFocusable(
                            key: const ValueKey('providers_refresh_btn'),
                            focusNode: _refreshFocusNode,
                            ensureVisible: false,
                            focusScale: 1.08,
                            focusBorderColor: Colors.white,
                            borderRadius:
                                const BorderRadius.all(Radius.circular(999)),
                            onSelect: widget.onRetry,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0x22FFFFFF),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.refresh_rounded,
                                    size: 16,
                                    color: AppColors.textPrimary,
                                  ),
                                  SizedBox(width: 6),
                                  Text(
                                    'Actualizar',
                                    style: TextStyle(
                                      color: AppColors.textPrimary,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 12),
                        TvFocusable(
                          key: const ValueKey('providers_close_btn'),
                          focusNode: _closeFocusNode,
                          autofocus: !_hasCards,
                          ensureVisible: false,
                          focusScale: 1.08,
                          focusBorderColor: Colors.white,
                          borderRadius:
                              const BorderRadius.all(Radius.circular(999)),
                          onSelect: widget.onClose,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0x22FFFFFF),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.close_rounded,
                                  size: 16,
                                  color: AppColors.textPrimary,
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'Cerrar',
                                  style: TextStyle(
                                    color: AppColors.textPrimary,
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 132,
                    child: _buildBody(context),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (widget.loading) {
      return const Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: AppColors.brand,
              ),
            ),
            SizedBox(width: 12),
            Text(
              'Buscando en otros proveedores...',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 14,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      );
    }

    if (widget.error != null) {
      return Center(
        child: Text(
          widget.error!,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 14,
          ),
        ),
      );
    }

    if (widget.alternatives.isEmpty) {
      return const Center(
        child: Text(
          'No se encontraron coincidencias en otros proveedores habilitados.',
          style: TextStyle(
            color: AppColors.textSecondary,
            fontSize: 14,
          ),
        ),
      );
    }

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _handleCardsKey,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        itemCount: widget.alternatives.length,
        separatorBuilder: (_, _) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final item = widget.alternatives[index];
          return AlternateProviderCard(
            item: item,
            focusNode: index == 0 ? _firstCardFocusNode : null,
            autofocus: index == 0,
            isResolving: widget.resolvingProvider == item.provider,
            isActive: widget.activeProvider == item.provider,
            disabled: widget.resolvingProvider != null &&
                widget.resolvingProvider != item.provider,
            errorMessage: widget.itemErrors[item.provider],
            onSelect: () => widget.onSelect(item),
          );
        },
      ),
    );
  }
}

class AlternateProviderCard extends StatelessWidget {
  const AlternateProviderCard({
    super.key,
    required this.item,
    required this.onSelect,
    this.focusNode,
    this.autofocus = false,
    this.isResolving = false,
    this.isActive = false,
    this.disabled = false,
    this.errorMessage,
  });

  final AlternateProviderItem item;
  final VoidCallback onSelect;
  final FocusNode? focusNode;
  final bool autofocus;
  final bool isResolving;
  final bool isActive;
  final bool disabled;
  final String? errorMessage;

  @override
  Widget build(BuildContext context) {
    final resolvedImage =
        item.image != null && item.image!.isNotEmpty
            ? UrlResolver.resolve(item.image!)
            : null;

    return Opacity(
      opacity: disabled ? 0.45 : 1.0,
      child: TvFocusable(
        focusNode: focusNode,
        autofocus: autofocus,
        focusScale: 1.04,
        focusBorderColor: Colors.white,
        borderRadius: const BorderRadius.all(Radius.circular(12)),
        onSelect: disabled || isResolving ? null : onSelect,
        child: Container(
          width: 270,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: isActive
                ? const Color(0x28E50914)
                : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isActive ? AppColors.brand : AppColors.surfaceBorder,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: SizedBox(
                  width: 56,
                  height: 84,
                  child: resolvedImage != null
                      ? CachedNetworkImage(
                          imageUrl: resolvedImage,
                          fit: BoxFit.cover,
                          placeholder: (_, _) => const ColoredBox(
                            color: AppColors.surfaceHover,
                          ),
                          errorWidget: (_, _, _) => const ColoredBox(
                            color: AppColors.surfaceHover,
                            child: Icon(
                              Icons.movie_rounded,
                              color: AppColors.textMuted,
                              size: 22,
                            ),
                          ),
                        )
                      : const ColoredBox(
                          color: AppColors.surfaceHover,
                          child: Icon(
                            Icons.movie_rounded,
                            color: AppColors.textMuted,
                            size: 22,
                          ),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.brand,
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            item.providerName,
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        if (item.year != null && item.year!.isNotEmpty) ...[
                          const SizedBox(width: 6),
                          Text(
                            item.year!,
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      item.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (errorMessage != null)
                      Text(
                        errorMessage!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.amberAccent,
                          fontSize: 11,
                        ),
                      )
                    else
                      Text(
                        isResolving
                            ? 'Cargando...'
                            : isActive
                                ? 'Reproduciendo'
                                : 'Seleccionar',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (isResolving)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.brand,
                  ),
                )
              else if (isActive)
                const Icon(
                  Icons.check_circle_rounded,
                  color: AppColors.brand,
                  size: 20,
                )
              else
                const Icon(
                  Icons.play_arrow_rounded,
                  color: AppColors.textSecondary,
                  size: 22,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/player/domain/entities/alternate_provider.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/player_providers_drawer.dart';

class PlayerErrorOverlay extends StatefulWidget {
  const PlayerErrorOverlay({
    super.key,
    required this.message,
    required this.onRetry,
    required this.onBack,
    this.retryFocusNode,
    this.backFocusNode,
    this.alternatives = const [],
    this.loadingAlternatives = false,
    this.alternativesError,
    this.resolvingProvider,
    this.activeProvider,
    this.itemErrors = const {},
    this.onSelectAlternative,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onBack;
  final FocusNode? retryFocusNode;
  final FocusNode? backFocusNode;
  final List<AlternateProviderItem> alternatives;
  final bool loadingAlternatives;
  final String? alternativesError;
  final String? resolvingProvider;
  final String? activeProvider;
  final Map<String, String> itemErrors;
  final ValueChanged<AlternateProviderItem>? onSelectAlternative;

  @override
  State<PlayerErrorOverlay> createState() => _PlayerErrorOverlayState();
}

class _PlayerErrorOverlayState extends State<PlayerErrorOverlay> {
  FocusNode? _ownedRetryNode;
  FocusNode? _ownedBackNode;
  final FocusNode _firstAlternativeNode = FocusNode(
    debugLabel: 'player_error_first_alt',
  );

  FocusNode get _retryFocusNode =>
      widget.retryFocusNode ??
      (_ownedRetryNode ??= FocusNode(debugLabel: 'player_error_retry_btn'));

  FocusNode get _backFocusNode =>
      widget.backFocusNode ??
      (_ownedBackNode ??= FocusNode(debugLabel: 'player_error_back_btn'));

  @override
  void initState() {
    super.initState();
    _requestRetryFocus();
  }

  @override
  void didUpdateWidget(covariant PlayerErrorOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.retryFocusNode != widget.retryFocusNode &&
        !_retryFocusNode.hasFocus &&
        !_backFocusNode.hasFocus) {
      _requestRetryFocus();
    }
  }

  @override
  void dispose() {
    _ownedRetryNode?.dispose();
    _ownedBackNode?.dispose();
    _firstAlternativeNode.dispose();
    super.dispose();
  }

  void _requestRetryFocus() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_retryFocusNode.canRequestFocus) {
        _retryFocusNode.requestFocus();
      }
    });
  }

  KeyEventResult _handleRowKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.arrowRight && _retryFocusNode.hasFocus) {
      if (_backFocusNode.canRequestFocus) {
        _backFocusNode.requestFocus();
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowLeft && _backFocusNode.hasFocus) {
      if (_retryFocusNode.canRequestFocus) {
        _retryFocusNode.requestFocus();
      }
      return KeyEventResult.handled;
    }

    if (key == LogicalKeyboardKey.arrowDown &&
        widget.alternatives.isNotEmpty &&
        widget.onSelectAlternative != null) {
      if (_firstAlternativeNode.canRequestFocus) {
        _firstAlternativeNode.requestFocus();
        return KeyEventResult.handled;
      }
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final showAlternativesSection = widget.onSelectAlternative != null &&
        (widget.loadingAlternatives ||
            widget.alternatives.isNotEmpty ||
            widget.alternativesError != null);

    return Container(
      color: AppColors.background,
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(horizontal: 40, vertical: 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.play_disabled_rounded,
            color: AppColors.brand,
            size: 56,
          ),
          const SizedBox(height: 14),
          Text(
            widget.message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 22),
          Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: _handleRowKey,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TvFocusable(
                  focusNode: _retryFocusNode,
                  autofocus: true,
                  focusBorderColor: Colors.white,
                  onSelect: widget.onRetry,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 12,
                    ),
                    color: AppColors.brand,
                    child: const Text(
                      'Reintentar',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                TvFocusable(
                  focusNode: _backFocusNode,
                  focusBorderColor: Colors.white,
                  onSelect: widget.onBack,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 12,
                    ),
                    color: AppColors.surfaceHover,
                    child: const Text(
                      'Volver',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (showAlternativesSection) ...[
            const SizedBox(height: 28),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 880),
              padding: const EdgeInsets.only(top: 18),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: AppColors.surfaceBorder),
                ),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.loadingAlternatives
                        ? 'Buscando en otros servidores...'
                        : 'Probar en otro servidor',
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (widget.loadingAlternatives)
                    const SizedBox(
                      height: 96,
                      child: Center(
                        child: SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: AppColors.brand,
                          ),
                        ),
                      ),
                    )
                  else if (widget.alternativesError != null)
                    Text(
                      widget.alternativesError!,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    )
                  else
                    Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      onKeyEvent: (_, event) {
                        if (event is KeyDownEvent &&
                            event.logicalKey == LogicalKeyboardKey.arrowUp) {
                          if (_retryFocusNode.canRequestFocus) {
                            _retryFocusNode.requestFocus();
                            return KeyEventResult.handled;
                          }
                        }
                        return KeyEventResult.ignored;
                      },
                      child: SizedBox(
                        height: 108,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          shrinkWrap: true,
                          itemCount: widget.alternatives.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(width: 14),
                          itemBuilder: (context, index) {
                            final item = widget.alternatives[index];
                            return AlternateProviderCard(
                              item: item,
                              focusNode:
                                  index == 0 ? _firstAlternativeNode : null,
                              isResolving:
                                  widget.resolvingProvider == item.provider,
                              isActive:
                                  widget.activeProvider == item.provider,
                              disabled: widget.resolvingProvider != null &&
                                  widget.resolvingProvider != item.provider,
                              errorMessage: widget.itemErrors[item.provider],
                              onSelect: () =>
                                  widget.onSelectAlternative!(item),
                            );
                          },
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

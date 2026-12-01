import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';

class PlayerErrorOverlay extends StatefulWidget {
  const PlayerErrorOverlay({
    super.key,
    required this.message,
    required this.onRetry,
    required this.onBack,
    this.retryFocusNode,
    this.backFocusNode,
  });

  final String message;
  final VoidCallback onRetry;
  final VoidCallback onBack;
  final FocusNode? retryFocusNode;
  final FocusNode? backFocusNode;

  @override
  State<PlayerErrorOverlay> createState() => _PlayerErrorOverlayState();
}

class _PlayerErrorOverlayState extends State<PlayerErrorOverlay> {
  FocusNode? _ownedRetryNode;
  FocusNode? _ownedBackNode;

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

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.background,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.play_disabled_rounded,
            color: AppColors.brand,
            size: 64,
          ),
          const SizedBox(height: 16),
          Text(
            widget.message,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 26),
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
        ],
      ),
    );
  }
}

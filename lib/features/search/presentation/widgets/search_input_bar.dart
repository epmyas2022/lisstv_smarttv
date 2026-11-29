import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/platform/tv_launcher/tv_launcher_providers.dart';
import 'package:material_ui/material_ui.dart';

class SearchInputBar extends ConsumerStatefulWidget {
  const SearchInputBar({
    super.key,
    required this.controller,
    required this.onSubmitted,
    required this.onClear,
    this.focusNode,
    this.onMoveUp,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final VoidCallback onClear;
  final FocusNode? focusNode;
  final VoidCallback? onMoveUp;

  @override
  ConsumerState<SearchInputBar> createState() => _SearchInputBarState();
}

class _SearchInputBarState extends ConsumerState<SearchInputBar> {
  final FocusNode _ownedBoxNode = FocusNode(debugLabel: 'search_box');
  FocusNode get _boxNode => widget.focusNode ?? _ownedBoxNode;
  final FocusNode _inputNode = FocusNode(
    debugLabel: 'search_input',
    canRequestFocus: false,
  );
  bool _focused = false;
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    _inputNode.addListener(() {
      if (!_inputNode.hasFocus && _editing && mounted) {
        setState(() {
          _editing = false;
          _inputNode.canRequestFocus = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _ownedBoxNode.dispose();
    _inputNode.dispose();
    super.dispose();
  }

  Future<void> _activateSearch() async {
    if (_editing) return;
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      final value = await ref
          .read(tvLauncherBridgeProvider)
          .openNativeTextInput(
            title: 'Buscar en Liss TV',
            initialValue: widget.controller.text,
            hint: 'Nombre de película o serie...',
          );
      if (!mounted) return;
      if (value != null) {
        widget.controller.text = value;
        widget.onSubmitted(value);
      }
      _boxNode.requestFocus();
      return;
    }

    setState(() {
      _editing = true;
      _inputNode.canRequestFocus = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _editing) {
        _inputNode.requestFocus();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Focus(
            focusNode: _boxNode,
            autofocus: true,
            onFocusChange: (focused) => setState(() => _focused = focused),
            onKeyEvent: (_, event) {
              if (event is! KeyDownEvent) return KeyEventResult.ignored;
              if (!_editing &&
                  event.logicalKey == LogicalKeyboardKey.arrowUp &&
                  widget.onMoveUp != null) {
                widget.onMoveUp!();
                return KeyEventResult.handled;
              }
              if (!_editing &&
                  (event.logicalKey == LogicalKeyboardKey.select ||
                      event.logicalKey == LogicalKeyboardKey.enter ||
                      event.logicalKey == LogicalKeyboardKey.numpadEnter ||
                      event.logicalKey == LogicalKeyboardKey.gameButtonA)) {
                _activateSearch();
                return KeyEventResult.handled;
              }
              return KeyEventResult.ignored;
            },
            child: GestureDetector(
              onTap: _activateSearch,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: (_focused || _editing)
                        ? AppColors.brand
                        : const Color(0x33FFFFFF),
                    width: (_focused || _editing) ? 2.5 : 1,
                  ),
                ),
                child: ExcludeFocus(
                  excluding: !_editing,
                  child: TextField(
                    focusNode: _inputNode,
                    controller: widget.controller,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (q) {
                      setState(() {
                        _editing = false;
                        _inputNode.canRequestFocus = false;
                      });
                      _boxNode.requestFocus();
                      widget.onSubmitted(q);
                    },
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 18,
                    ),
                    decoration: const InputDecoration(
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: AppColors.brand,
                      ),
                      hintText: 'Presiona OK para buscar películas o series...',
                      hintStyle: TextStyle(color: AppColors.textMuted),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 16,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        TvFocusable(
          onSelect: () => widget.onSubmitted(widget.controller.text),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
            color: AppColors.brand,
            child: const Text(
              'Buscar',
              style: TextStyle(
                color: AppColors.textPrimary,
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(width: 10),
        TvFocusable(
          onSelect: widget.onClear,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            color: AppColors.surfaceHover,
            child: const Icon(
              Icons.close_rounded,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }
}

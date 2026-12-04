import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:lisstv_smarttv/features/live_tv/presentation/widgets/live_channel_card.dart';
import 'package:material_ui/material_ui.dart';

class LiveGuideOverlay extends StatefulWidget {
  const LiveGuideOverlay({
    super.key,
    required this.channels,
    required this.groupedChannels,
    required this.favoriteChannels,
    required this.searchResults,
    required this.activeChannelId,
    required this.searchQuery,
    required this.focusSearchOnOpen,
    required this.isFavorite,
    required this.onSearchChanged,
    required this.onSelectChannel,
    required this.onToggleFavorite,
    required this.onClose,
  });

  final List<LiveChannel> channels;
  final Map<String, List<LiveChannel>> groupedChannels;
  final List<LiveChannel> favoriteChannels;
  final List<LiveChannel> searchResults;
  final String activeChannelId;
  final String searchQuery;
  final bool focusSearchOnOpen;
  final bool Function(String id) isFavorite;
  final ValueChanged<String> onSearchChanged;
  final ValueChanged<LiveChannel> onSelectChannel;
  final ValueChanged<String> onToggleFavorite;
  final VoidCallback onClose;

  @override
  State<LiveGuideOverlay> createState() => _LiveGuideOverlayState();
}

class _LiveGuideOverlayState extends State<LiveGuideOverlay> {
  final FocusScopeNode _guideScopeNode = FocusScopeNode(
    debugLabel: 'live_guide_scope',
  );
  final FocusNode _searchBoxFocusNode = FocusNode(
    debugLabel: 'live_guide_search_box',
  );
  final FocusNode _textFieldFocusNode = FocusNode(
    debugLabel: 'live_guide_search_input',
    canRequestFocus: false,
  );
  final FocusNode _closeFocusNode = FocusNode(
    debugLabel: 'live_guide_close_btn',
  );
  final FocusNode _clearFocusNode = FocusNode(
    debugLabel: 'live_guide_clear_btn',
  );
  final FocusNode _firstContentFocusNode = FocusNode(
    debugLabel: 'live_guide_first_content',
  );
  late final TextEditingController _textController;

  bool _isEditingSearch = false;
  bool _searchBoxFocused = false;
  bool _closeFocused = false;
  bool _clearFocused = false;

  bool get _canFocusFirstContent =>
      _firstContentFocusNode.context != null &&
      _firstContentFocusNode.canRequestFocus;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: widget.searchQuery);
    _textFieldFocusNode.addListener(_onTextFieldFocusChange);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (widget.focusSearchOnOpen && _searchBoxFocusNode.canRequestFocus) {
        _searchBoxFocusNode.requestFocus();
      } else if (_canFocusFirstContent) {
        _firstContentFocusNode.requestFocus();
      } else if (_closeFocusNode.canRequestFocus) {
        _closeFocusNode.requestFocus();
      }
    });
  }

  @override
  void didUpdateWidget(covariant LiveGuideOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.searchQuery != _textController.text) {
      _textController.value = TextEditingValue(
        text: widget.searchQuery,
        selection: TextSelection.collapsed(offset: widget.searchQuery.length),
      );
    }
  }

  @override
  void dispose() {
    _textFieldFocusNode.removeListener(_onTextFieldFocusChange);
    _textController.dispose();
    _guideScopeNode.dispose();
    _searchBoxFocusNode.dispose();
    _textFieldFocusNode.dispose();
    _closeFocusNode.dispose();
    _clearFocusNode.dispose();
    _firstContentFocusNode.dispose();
    super.dispose();
  }

  void _onTextFieldFocusChange() {
    // Keep editing state until explicit submit or Back/Escape so Android TV IME
    // (Gboard TV) can receive D-Pad input without flipping TextField to readOnly.
  }

  void _enterSearchEdit() {
    if (!_isEditingSearch) {
      setState(() {
        _isEditingSearch = true;
        _textFieldFocusNode.canRequestFocus = true;
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_textFieldFocusNode.canRequestFocus) {
        _textFieldFocusNode.requestFocus();
        SystemChannels.textInput.invokeMethod<void>('TextInput.show');
      }
    });
  }

  void _exitSearchEdit({required bool moveToContent}) {
    if (_isEditingSearch) {
      _textFieldFocusNode.unfocus();
      _textFieldFocusNode.canRequestFocus = false;
      setState(() => _isEditingSearch = false);
      SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final target = moveToContent && _canFocusFirstContent
          ? _firstContentFocusNode
          : _searchBoxFocusNode;
      if (target.context != null && target.canRequestFocus) {
        target.requestFocus();
      }
    });
  }

  void _handleSelectChannel(LiveChannel channel) {
    widget.onSelectChannel(channel);
    widget.onClose();
  }

  KeyEventResult _handleScopeKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.goBack) {
      if (_isEditingSearch) {
        _exitSearchEdit(moveToContent: false);
      } else {
        widget.onClose();
      }
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final trimmed = widget.searchQuery.trim();
    final isSearching = trimmed.isNotEmpty;
    final groupedEntries = widget.groupedChannels.entries.toList(growable: false);

    return FocusScope(
      node: _guideScopeNode,
      autofocus: true,
      onKeyEvent: _handleScopeKeyEvent,
      child: Material(
          color: const Color(0xED090A0D),
          child: Column(
            children: [
              // Sticky top search & close bar
              Container(
                padding: const EdgeInsets.fromLTRB(
                  AppConfig.tvOverscanHorizontal,
                  AppConfig.tvOverscanVertical,
                  AppConfig.tvOverscanHorizontal,
                  16,
                ),
                decoration: const BoxDecoration(
                  color: Color(0xE6090A0D),
                  border: Border(
                    bottom: BorderSide(color: Color(0x1AFFFFFF)),
                  ),
                ),
                child: FocusTraversalGroup(
                  policy: ReadingOrderTraversalPolicy(),
                  child: Row(
                    children: [
                      // D-Pad safe native TextField pill
                      Expanded(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Row(
                            children: [
                              Expanded(
                                child: Focus(
                                  focusNode: _searchBoxFocusNode,
                                  skipTraversal: _isEditingSearch,
                                  onFocusChange: (focused) {
                                    if (_searchBoxFocused != focused) {
                                      setState(() => _searchBoxFocused = focused);
                                    }
                                  },
                                  onKeyEvent: (_, event) {
                                    if (event is! KeyDownEvent) {
                                      return KeyEventResult.ignored;
                                    }
                                    final key = event.logicalKey;
                                    if (!_isEditingSearch &&
                                        (key == LogicalKeyboardKey.select ||
                                            key == LogicalKeyboardKey.enter ||
                                            key == LogicalKeyboardKey.numpadEnter ||
                                            key == LogicalKeyboardKey.gameButtonA)) {
                                      _enterSearchEdit();
                                      return KeyEventResult.handled;
                                    }
                                    if (!_isEditingSearch &&
                                        key == LogicalKeyboardKey.arrowRight) {
                                      final target = widget.searchQuery.isNotEmpty &&
                                              _clearFocusNode.context != null &&
                                              _clearFocusNode.canRequestFocus
                                          ? _clearFocusNode
                                          : _closeFocusNode;
                                      if (target.context != null &&
                                          target.canRequestFocus) {
                                        target.requestFocus();
                                      }
                                      return KeyEventResult.handled;
                                    }
                                    if (!_isEditingSearch &&
                                        key == LogicalKeyboardKey.arrowDown) {
                                      if (_canFocusFirstContent) {
                                        _firstContentFocusNode.requestFocus();
                                      }
                                      return KeyEventResult.handled;
                                    }
                                    return KeyEventResult.ignored;
                                  },
                                  child: GestureDetector(
                                    onTap: _enterSearchEdit,
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 160),
                                      height: 44,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      decoration: BoxDecoration(
                                        color: _isEditingSearch || _searchBoxFocused
                                            ? const Color(0x21FFFFFF)
                                            : const Color(0x14FFFFFF),
                                        borderRadius: const BorderRadius.all(
                                          Radius.circular(999),
                                        ),
                                        border: Border.all(
                                          color: _isEditingSearch || _searchBoxFocused
                                              ? const Color(0xEBFFFFFF)
                                              : const Color(0x26FFFFFF),
                                          width: _isEditingSearch || _searchBoxFocused
                                              ? 2.0
                                              : 1.0,
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          const Icon(
                                            Icons.search_rounded,
                                            size: 18,
                                            color: Color(0x8CFFFFFF),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: IgnorePointer(
                                              ignoring: !_isEditingSearch,
                                              child: TextField(
                                                controller: _textController,
                                                focusNode: _textFieldFocusNode,
                                                textInputAction:
                                                    TextInputAction.search,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  color: Colors.white,
                                                ),
                                                cursorColor: Colors.white,
                                                decoration: const InputDecoration(
                                                  isCollapsed: true,
                                                  border: InputBorder.none,
                                                  hintText:
                                                      'Buscar canal por nombre, categoría o número...',
                                                  hintStyle: TextStyle(
                                                    fontSize: 14,
                                                    color: Color(0x73FFFFFF),
                                                  ),
                                                ),
                                                onChanged: widget.onSearchChanged,
                                                onSubmitted: (_) =>
                                                    _exitSearchEdit(
                                                  moveToContent: true,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (widget.searchQuery.isNotEmpty) ...[
                                const SizedBox(width: 8),
                                Focus(
                                  skipTraversal: true,
                                  onKeyEvent: (_, event) {
                                    if (event is! KeyDownEvent) {
                                      return KeyEventResult.ignored;
                                    }
                                    if (event.logicalKey ==
                                        LogicalKeyboardKey.arrowLeft) {
                                      if (_searchBoxFocusNode.canRequestFocus) {
                                        _searchBoxFocusNode.requestFocus();
                                      }
                                      return KeyEventResult.handled;
                                    }
                                    if (event.logicalKey ==
                                        LogicalKeyboardKey.arrowRight) {
                                      if (_closeFocusNode.canRequestFocus) {
                                        _closeFocusNode.requestFocus();
                                      }
                                      return KeyEventResult.handled;
                                    }
                                    if (event.logicalKey ==
                                            LogicalKeyboardKey.arrowDown &&
                                        _canFocusFirstContent) {
                                      _firstContentFocusNode.requestFocus();
                                      return KeyEventResult.handled;
                                    }
                                    return KeyEventResult.ignored;
                                  },
                                  child: TvFocusable(
                                    focusNode: _clearFocusNode,
                                    ensureVisible: false,
                                  focusScale: 1.08,
                                  focusBorderColor: Colors.transparent,
                                  focusBorderWidth: 0,
                                  borderRadius: const BorderRadius.all(
                                    Radius.circular(999),
                                  ),
                                  onFocusChange: (f) {
                                    if (_clearFocused != f) {
                                      setState(() => _clearFocused = f);
                                    }
                                  },
                                  onSelect: () {
                                    _textController.clear();
                                    widget.onSearchChanged('');
                                    WidgetsBinding.instance
                                        .addPostFrameCallback((_) {
                                      if (!mounted) return;
                                      if (_searchBoxFocusNode.context != null &&
                                          _searchBoxFocusNode.canRequestFocus) {
                                        _searchBoxFocusNode.requestFocus();
                                      }
                                    });
                                  },
                                  child: Container(
                                    width: 40,
                                    height: 40,
                                    alignment: Alignment.center,
                                    decoration: BoxDecoration(
                                      color: _clearFocused
                                          ? const Color(0x38FFFFFF)
                                          : const Color(0x18FFFFFF),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: _clearFocused
                                            ? Colors.white
                                            : const Color(0x26FFFFFF),
                                        width: _clearFocused ? 2 : 1,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Text(
                        isSearching
                            ? '${widget.searchResults.length} resultados'
                            : '${widget.channels.length} canales en vivo',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0x80FFFFFF),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Focus(
                        skipTraversal: true,
                        onKeyEvent: (_, event) {
                          if (event is! KeyDownEvent) {
                            return KeyEventResult.ignored;
                          }
                          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
                            final target = widget.searchQuery.isNotEmpty &&
                                    _clearFocusNode.context != null &&
                                    _clearFocusNode.canRequestFocus
                                ? _clearFocusNode
                                : _searchBoxFocusNode;
                            if (target.context != null &&
                                target.canRequestFocus) {
                              target.requestFocus();
                            }
                            return KeyEventResult.handled;
                          }
                          if (event.logicalKey ==
                                  LogicalKeyboardKey.arrowDown &&
                              _canFocusFirstContent) {
                            _firstContentFocusNode.requestFocus();
                            return KeyEventResult.handled;
                          }
                          return KeyEventResult.ignored;
                        },
                        child: TvFocusable(
                          focusNode: _closeFocusNode,
                          ensureVisible: false,
                        focusScale: 1.06,
                        focusBorderColor: Colors.transparent,
                        focusBorderWidth: 0,
                        borderRadius: const BorderRadius.all(Radius.circular(999)),
                        onFocusChange: (f) {
                          if (_closeFocused != f) {
                            setState(() => _closeFocused = f);
                          }
                        },
                        onSelect: widget.onClose,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 150),
                          height: 40,
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          decoration: BoxDecoration(
                            color: _closeFocused
                                ? const Color(0x38FFFFFF)
                                : const Color(0x1FFFFFFF),
                            borderRadius:
                                const BorderRadius.all(Radius.circular(999)),
                            border: Border.all(
                              color: _closeFocused
                                  ? Colors.white
                                  : const Color(0x26FFFFFF),
                              width: _closeFocused ? 2 : 1,
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.close_rounded, size: 16, color: Colors.white),
                              SizedBox(width: 6),
                              Text(
                                'Cerrar',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w500,
                                  color: Colors.white,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      ),
                    ],
                  ),
                ),
              ),
              // Scrollable Guide Content
              Expanded(
                child: isSearching
                    ? _buildSearchResults(trimmed)
                    : _buildGroupedShelves(groupedEntries),
              ),
            ],
          ),
        ),
    );
  }

  Widget _buildSearchResults(String trimmed) {
    if (widget.searchResults.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Sin canales que coincidan con "$trimmed"',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                  color: Color(0xCCFFFFFF),
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Probá con otro nombre, número de canal o categoría.',
                style: TextStyle(
                  fontSize: 12,
                  color: Color(0x73FFFFFF),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GridView.builder(
      clipBehavior: Clip.none,
      padding: const EdgeInsets.fromLTRB(
        AppConfig.tvOverscanHorizontal,
        24,
        AppConfig.tvOverscanHorizontal,
        AppConfig.tvOverscanVertical + 24,
      ),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        crossAxisSpacing: 20,
        mainAxisSpacing: 22,
        childAspectRatio: 1.15,
      ),
      itemCount: widget.searchResults.length,
      itemBuilder: (context, index) {
        final channel = widget.searchResults[index];
        return LiveChannelCard(
          focusNode: index == 0 ? _firstContentFocusNode : null,
          channel: channel,
          isActive: channel.id == widget.activeChannelId,
          isFavorite: widget.isFavorite(channel.id),
          onSelect: _handleSelectChannel,
          onToggleFavorite: widget.onToggleFavorite,
        );
      },
    );
  }

  Widget _buildGroupedShelves(
    List<MapEntry<String, List<LiveChannel>>> groupedEntries,
  ) {
    var assignedFirstFocus = false;

    FocusNode? takeFirstFocusNode() {
      if (assignedFirstFocus) return null;
      assignedFirstFocus = true;
      return _firstContentFocusNode;
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppConfig.tvOverscanHorizontal,
        24,
        AppConfig.tvOverscanHorizontal,
        AppConfig.tvOverscanVertical + 24,
      ),
      children: [
        if (widget.favoriteChannels.isNotEmpty) ...[
          _GuideCategoryShelf(
            title: 'Favoritos',
            channels: widget.favoriteChannels,
            activeChannelId: widget.activeChannelId,
            isFavorite: widget.isFavorite,
            firstCardFocusNode: takeFirstFocusNode(),
            onSelect: _handleSelectChannel,
            onToggleFavorite: widget.onToggleFavorite,
          ),
          const SizedBox(height: 28),
        ],
        for (final entry in groupedEntries) ...[
          _GuideCategoryShelf(
            title: entry.key,
            channels: entry.value,
            activeChannelId: widget.activeChannelId,
            isFavorite: widget.isFavorite,
            firstCardFocusNode: takeFirstFocusNode(),
            onSelect: _handleSelectChannel,
            onToggleFavorite: widget.onToggleFavorite,
          ),
          const SizedBox(height: 28),
        ],
      ],
    );
  }
}

class _GuideCategoryShelf extends StatelessWidget {
  const _GuideCategoryShelf({
    required this.title,
    required this.channels,
    required this.activeChannelId,
    required this.isFavorite,
    required this.onSelect,
    required this.onToggleFavorite,
    this.firstCardFocusNode,
  });

  final String title;
  final List<LiveChannel> channels;
  final String activeChannelId;
  final bool Function(String id) isFavorite;
  final ValueChanged<LiveChannel> onSelect;
  final ValueChanged<String> onToggleFavorite;
  final FocusNode? firstCardFocusNode;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
            Text(
              '${channels.length} canales',
              style: const TextStyle(
                fontSize: 12,
                color: Color(0x73FFFFFF),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 178,
          child: FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: ListView.separated(
              clipBehavior: Clip.none,
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 10),
              itemCount: channels.length,
              separatorBuilder: (_, _) => const SizedBox(width: 16),
              itemBuilder: (context, index) {
                final channel = channels[index];
                return LiveChannelCard(
                  focusNode: index == 0 ? firstCardFocusNode : null,
                  channel: channel,
                  isActive: channel.id == activeChannelId,
                  isFavorite: isFavorite(channel.id),
                  compact: true,
                  onSelect: onSelect,
                  onToggleFavorite: onToggleFavorite,
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

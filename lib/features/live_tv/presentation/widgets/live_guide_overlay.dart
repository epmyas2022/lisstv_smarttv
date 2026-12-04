import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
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
    this.onVoiceSearch,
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
  final VoidCallback? onVoiceSearch;

  @override
  State<LiveGuideOverlay> createState() => _LiveGuideOverlayState();
}

class _LiveGuideOverlayState extends State<LiveGuideOverlay> {
  static const _letters = [
    'A', 'B', 'C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'K', 'L', 'M',
    'N', 'Ñ', 'O', 'P', 'Q', 'R', 'S', 'T', 'U', 'V', 'W', 'X', 'Y', 'Z',
  ];
  static const _numbers = ['0', '1', '2', '3', '4', '5', '6', '7', '8', '9'];

  final FocusScopeNode _guideScopeNode = FocusScopeNode(
    debugLabel: 'live_guide_scope',
  );
  final FocusNode _searchBoxFocusNode = FocusNode(
    debugLabel: 'live_guide_search_box',
  );
  final FocusNode _keyboardFirstKeyNode = FocusNode(
    debugLabel: 'live_guide_keyboard_first',
  );
  final FocusNode _utilityFirstNode = FocusNode(
    debugLabel: 'live_guide_utility_first',
  );
  final FocusNode _micFocusNode = FocusNode(
    debugLabel: 'live_guide_mic_btn',
  );
  final FocusNode _clearFocusNode = FocusNode(
    debugLabel: 'live_guide_clear_btn',
  );
  final FocusNode _closeFocusNode = FocusNode(
    debugLabel: 'live_guide_close_btn',
  );
  final FocusNode _firstContentFocusNode = FocusNode(
    debugLabel: 'live_guide_first_content',
  );

  late bool _showKeyboard;
  bool _numberMode = false;
  bool _searchBoxFocused = false;
  bool _micFocused = false;
  bool _closeFocused = false;
  bool _clearFocused = false;

  bool get _canFocusFirstContent =>
      _firstContentFocusNode.context != null &&
      _firstContentFocusNode.canRequestFocus;

  @override
  void initState() {
    super.initState();
    _showKeyboard = widget.focusSearchOnOpen;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_showKeyboard &&
          _keyboardFirstKeyNode.context != null &&
          _keyboardFirstKeyNode.canRequestFocus) {
        _keyboardFirstKeyNode.requestFocus();
      } else if (widget.focusSearchOnOpen &&
          _searchBoxFocusNode.canRequestFocus) {
        _searchBoxFocusNode.requestFocus();
      } else if (_canFocusFirstContent) {
        _firstContentFocusNode.requestFocus();
      } else if (_closeFocusNode.canRequestFocus) {
        _closeFocusNode.requestFocus();
      }
    });
  }

  @override
  void dispose() {
    _guideScopeNode.dispose();
    _searchBoxFocusNode.dispose();
    _keyboardFirstKeyNode.dispose();
    _utilityFirstNode.dispose();
    _micFocusNode.dispose();
    _clearFocusNode.dispose();
    _closeFocusNode.dispose();
    _firstContentFocusNode.dispose();
    super.dispose();
  }

  void _openKeyboard() {
    if (!_showKeyboard) {
      setState(() => _showKeyboard = true);
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_keyboardFirstKeyNode.context != null &&
          _keyboardFirstKeyNode.canRequestFocus) {
        _keyboardFirstKeyNode.requestFocus();
      }
    });
  }

  void _closeKeyboard({required bool moveToContent}) {
    if (_showKeyboard) {
      setState(() => _showKeyboard = false);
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

  void _appendChar(String ch) {
    widget.onSearchChanged('${widget.searchQuery}$ch');
  }

  void _backspace() {
    final current = widget.searchQuery;
    if (current.isEmpty) return;
    widget.onSearchChanged(current.substring(0, current.length - 1));
  }

  void _clearQuery() {
    widget.onSearchChanged('');
  }

  void _handleSelectChannel(LiveChannel channel) {
    widget.onSelectChannel(channel);
    widget.onClose();
  }

  void _moveDownFromTopBar() {
    if (_showKeyboard &&
        _keyboardFirstKeyNode.context != null &&
        _keyboardFirstKeyNode.canRequestFocus) {
      _keyboardFirstKeyNode.requestFocus();
    } else if (_canFocusFirstContent) {
      _firstContentFocusNode.requestFocus();
    }
  }

  FocusNode _nextRightFromSearch() {
    if (widget.searchQuery.isNotEmpty &&
        _clearFocusNode.context != null &&
        _clearFocusNode.canRequestFocus) {
      return _clearFocusNode;
    }
    if (widget.onVoiceSearch != null &&
        _micFocusNode.context != null &&
        _micFocusNode.canRequestFocus) {
      return _micFocusNode;
    }
    return _closeFocusNode;
  }

  FocusNode _nextLeftFromClose() {
    if (widget.onVoiceSearch != null &&
        _micFocusNode.context != null &&
        _micFocusNode.canRequestFocus) {
      return _micFocusNode;
    }
    if (widget.searchQuery.isNotEmpty &&
        _clearFocusNode.context != null &&
        _clearFocusNode.canRequestFocus) {
      return _clearFocusNode;
    }
    return _searchBoxFocusNode;
  }

  KeyEventResult _handleScopeKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final key = event.logicalKey;

    if (key == LogicalKeyboardKey.escape || key == LogicalKeyboardKey.goBack) {
      if (_showKeyboard && !widget.focusSearchOnOpen) {
        _closeKeyboard(moveToContent: false);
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
    final groupedEntries =
        widget.groupedChannels.entries.toList(growable: false);

    return FocusScope(
      node: _guideScopeNode,
      autofocus: true,
      onKeyEvent: _handleScopeKeyEvent,
      child: Material(
        color: Colors.transparent,
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color(0xF50E1016),
                Color(0xF7090A0E),
                Color(0xFA06070A),
              ],
            ),
          ),
          child: Column(
            children: [
              // Editorial Apple TV+ Header Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppConfig.tvOverscanHorizontal,
                  AppConfig.tvOverscanVertical,
                  AppConfig.tvOverscanHorizontal,
                  10,
                ),
                child: FocusTraversalGroup(
                  policy: ReadingOrderTraversalPolicy(),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Clean borderless editorial search display
                      Expanded(
                        child: Focus(
                          focusNode: _searchBoxFocusNode,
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
                            if (key == LogicalKeyboardKey.select ||
                                key == LogicalKeyboardKey.enter ||
                                key == LogicalKeyboardKey.numpadEnter ||
                                key == LogicalKeyboardKey.gameButtonA) {
                              _openKeyboard();
                              return KeyEventResult.handled;
                            }
                            if (key == LogicalKeyboardKey.arrowRight) {
                              final target = _nextRightFromSearch();
                              if (target.context != null &&
                                  target.canRequestFocus) {
                                target.requestFocus();
                              }
                              return KeyEventResult.handled;
                            }
                            if (key == LogicalKeyboardKey.arrowDown) {
                              _moveDownFromTopBar();
                              return KeyEventResult.handled;
                            }
                            return KeyEventResult.ignored;
                          },
                          child: GestureDetector(
                            onTap: _openKeyboard,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: _searchBoxFocused
                                    ? const Color(0x1CFFFFFF)
                                    : Colors.transparent,
                                borderRadius: const BorderRadius.all(
                                  Radius.circular(14),
                                ),
                                border: Border.all(
                                  color: _searchBoxFocused
                                      ? const Color(0xCCFFFFFF)
                                      : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.search_rounded,
                                    size: 24,
                                    color: _searchBoxFocused || isSearching
                                        ? Colors.white
                                        : const Color(0x80FFFFFF),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            widget.searchQuery.isEmpty
                                                ? 'Buscar canal, categoría o número'
                                                : widget.searchQuery,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 22,
                                              fontWeight:
                                                  widget.searchQuery.isEmpty
                                                      ? FontWeight.w500
                                                      : FontWeight.w700,
                                              letterSpacing: -0.3,
                                              color: widget.searchQuery.isEmpty
                                                  ? const Color(0x66FFFFFF)
                                                  : Colors.white,
                                            ),
                                          ),
                                        ),
                                        if (_showKeyboard) ...[
                                          const SizedBox(width: 2),
                                          Container(
                                            width: 2.5,
                                            height: 22,
                                            decoration: BoxDecoration(
                                              color: AppColors.brand,
                                              borderRadius:
                                                  BorderRadius.circular(2),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        isSearching
                            ? '${widget.searchResults.length} resultados'
                            : '${widget.channels.length} canales en vivo',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: Color(0x73FFFFFF),
                        ),
                      ),
                      const SizedBox(width: 16),
                      if (widget.searchQuery.isNotEmpty) ...[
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
                              final target = widget.onVoiceSearch != null &&
                                      _micFocusNode.context != null &&
                                      _micFocusNode.canRequestFocus
                                  ? _micFocusNode
                                  : _closeFocusNode;
                              if (target.canRequestFocus) {
                                target.requestFocus();
                              }
                              return KeyEventResult.handled;
                            }
                            if (event.logicalKey ==
                                LogicalKeyboardKey.arrowDown) {
                              _moveDownFromTopBar();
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
                              _clearQuery();
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                if (!mounted) return;
                                if (_searchBoxFocusNode.context != null &&
                                    _searchBoxFocusNode.canRequestFocus) {
                                  _searchBoxFocusNode.requestFocus();
                                }
                              });
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              height: 36,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _clearFocused
                                    ? Colors.white
                                    : const Color(0x16FFFFFF),
                                borderRadius: const BorderRadius.all(
                                  Radius.circular(999),
                                ),
                              ),
                              child: Text(
                                'Limpiar',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _clearFocused
                                      ? AppColors.background
                                      : const Color(0xCCFFFFFF),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      if (widget.onVoiceSearch != null) ...[
                        Focus(
                          skipTraversal: true,
                          onKeyEvent: (_, event) {
                            if (event is! KeyDownEvent) {
                              return KeyEventResult.ignored;
                            }
                            if (event.logicalKey ==
                                LogicalKeyboardKey.arrowLeft) {
                              final target = widget.searchQuery.isNotEmpty &&
                                      _clearFocusNode.context != null &&
                                      _clearFocusNode.canRequestFocus
                                  ? _clearFocusNode
                                  : _searchBoxFocusNode;
                              if (target.canRequestFocus) {
                                target.requestFocus();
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
                                LogicalKeyboardKey.arrowDown) {
                              _moveDownFromTopBar();
                              return KeyEventResult.handled;
                            }
                            return KeyEventResult.ignored;
                          },
                          child: TvFocusable(
                            focusNode: _micFocusNode,
                            ensureVisible: false,
                            focusScale: 1.08,
                            focusBorderColor: Colors.transparent,
                            focusBorderWidth: 0,
                            borderRadius: const BorderRadius.all(
                              Radius.circular(999),
                            ),
                            onFocusChange: (f) {
                              if (_micFocused != f) {
                                setState(() => _micFocused = f);
                              }
                            },
                            onSelect: widget.onVoiceSearch!,
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 140),
                              width: 36,
                              height: 36,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _micFocused
                                    ? Colors.white
                                    : const Color(0x16FFFFFF),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.mic_rounded,
                                size: 17,
                                color: _micFocused
                                    ? AppColors.background
                                    : const Color(0xCCFFFFFF),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Focus(
                        skipTraversal: true,
                        onKeyEvent: (_, event) {
                          if (event is! KeyDownEvent) {
                            return KeyEventResult.ignored;
                          }
                          if (event.logicalKey ==
                              LogicalKeyboardKey.arrowLeft) {
                            final target = _nextLeftFromClose();
                            if (target.context != null &&
                                target.canRequestFocus) {
                              target.requestFocus();
                            }
                            return KeyEventResult.handled;
                          }
                          if (event.logicalKey ==
                              LogicalKeyboardKey.arrowDown) {
                            _moveDownFromTopBar();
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
                          borderRadius:
                              const BorderRadius.all(Radius.circular(999)),
                          onFocusChange: (f) {
                            if (_closeFocused != f) {
                              setState(() => _closeFocused = f);
                            }
                          },
                          onSelect: widget.onClose,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 140),
                            height: 36,
                            padding: const EdgeInsets.symmetric(horizontal: 16),
                            decoration: BoxDecoration(
                              color: _closeFocused
                                  ? Colors.white
                                  : const Color(0x16FFFFFF),
                              borderRadius:
                                  const BorderRadius.all(Radius.circular(999)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.close_rounded,
                                  size: 15,
                                  color: _closeFocused
                                      ? AppColors.background
                                      : const Color(0xE6FFFFFF),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'Cerrar',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: _closeFocused
                                        ? AppColors.background
                                        : const Color(0xE6FFFFFF),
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
              // Floating borderless Apple TV+ alphabet strip + minimal utility pills
              if (_showKeyboard) _buildAppleTvKeyboard(),
              const Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: AppConfig.tvOverscanHorizontal,
                ),
                child: Divider(
                  height: 1,
                  thickness: 1,
                  color: Color(0x14FFFFFF),
                ),
              ),
              // Full-width Guide Content
              Expanded(
                child: isSearching
                    ? _buildSearchResults(trimmed)
                    : _buildGroupedShelves(groupedEntries),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppleTvKeyboard() {
    final keys = _numberMode ? _numbers : _letters;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppConfig.tvOverscanHorizontal,
        4,
        AppConfig.tvOverscanHorizontal,
        14,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Row 1: Floating full-width alphabet (zero box, zero scroll, all 27 letters fit)
          FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: Row(
              mainAxisAlignment: _numberMode
                  ? MainAxisAlignment.center
                  : MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < keys.length; i++)
                  if (_numberMode)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      child: _FloatingCharKey(
                        focusNode: i == 0 ? _keyboardFirstKeyNode : null,
                        label: keys[i],
                        onSelect: () => _appendChar(keys[i]),
                        onMoveUp: () {
                          if (_searchBoxFocusNode.canRequestFocus) {
                            _searchBoxFocusNode.requestFocus();
                          }
                        },
                        onMoveDown: () {
                          if (_utilityFirstNode.context != null &&
                              _utilityFirstNode.canRequestFocus) {
                            _utilityFirstNode.requestFocus();
                          }
                        },
                      ),
                    )
                  else
                    Expanded(
                      child: _FloatingCharKey(
                        focusNode: i == 0 ? _keyboardFirstKeyNode : null,
                        label: keys[i],
                        onSelect: () => _appendChar(keys[i].toLowerCase()),
                        onMoveUp: () {
                          if (_searchBoxFocusNode.canRequestFocus) {
                            _searchBoxFocusNode.requestFocus();
                          }
                        },
                        onMoveDown: () {
                          if (_utilityFirstNode.context != null &&
                              _utilityFirstNode.canRequestFocus) {
                            _utilityFirstNode.requestFocus();
                          }
                        },
                      ),
                    ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Row 2: Minimal sleek utility pills
          FocusTraversalGroup(
            policy: ReadingOrderTraversalPolicy(),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _UtilityPill(
                  focusNode: _utilityFirstNode,
                  label: _numberMode ? 'ABC' : '123',
                  onSelect: () => setState(() => _numberMode = !_numberMode),
                  onMoveUp: () {
                    if (_keyboardFirstKeyNode.canRequestFocus) {
                      _keyboardFirstKeyNode.requestFocus();
                    }
                  },
                  onMoveDown: () {
                    if (_canFocusFirstContent) {
                      _firstContentFocusNode.requestFocus();
                    }
                  },
                ),
                const SizedBox(width: 8),
                _UtilityPill(
                  label: 'Espacio',
                  icon: Icons.space_bar_rounded,
                  onSelect: () => _appendChar(' '),
                  onMoveUp: () {
                    if (_keyboardFirstKeyNode.canRequestFocus) {
                      _keyboardFirstKeyNode.requestFocus();
                    }
                  },
                  onMoveDown: () {
                    if (_canFocusFirstContent) {
                      _firstContentFocusNode.requestFocus();
                    }
                  },
                ),
                const SizedBox(width: 8),
                _UtilityPill(
                  label: 'Borrar',
                  icon: Icons.backspace_outlined,
                  onSelect: _backspace,
                  onMoveUp: () {
                    if (_keyboardFirstKeyNode.canRequestFocus) {
                      _keyboardFirstKeyNode.requestFocus();
                    }
                  },
                  onMoveDown: () {
                    if (_canFocusFirstContent) {
                      _firstContentFocusNode.requestFocus();
                    }
                  },
                ),
              ],
            ),
          ),
        ],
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
        22,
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
        22,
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

class _FloatingCharKey extends StatefulWidget {
  const _FloatingCharKey({
    required this.label,
    required this.onSelect,
    required this.onMoveUp,
    required this.onMoveDown,
    this.focusNode,
  });

  final String label;
  final VoidCallback onSelect;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final FocusNode? focusNode;

  @override
  State<_FloatingCharKey> createState() => _FloatingCharKeyState();
}

class _FloatingCharKeyState extends State<_FloatingCharKey> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      skipTraversal: true,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          widget.onMoveUp();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
          widget.onMoveDown();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: TvFocusable(
        focusNode: widget.focusNode,
        ensureVisible: false,
        focusScale: 1.18,
        focusBorderColor: Colors.transparent,
        focusBorderWidth: 0,
        borderRadius: const BorderRadius.all(Radius.circular(10)),
        onFocusChange: (f) {
          if (_focused != f) setState(() => _focused = f);
        },
        onSelect: widget.onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          height: 36,
          constraints: const BoxConstraints(minWidth: 28),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _focused ? Colors.white : Colors.transparent,
            borderRadius: const BorderRadius.all(Radius.circular(10)),
            boxShadow: _focused
                ? const [
                    BoxShadow(
                      color: Color(0x59FFFFFF),
                      blurRadius: 16,
                    ),
                  ]
                : null,
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: _focused ? FontWeight.w800 : FontWeight.w500,
              color: _focused
                  ? const Color(0xFF0A0A0C)
                  : const Color(0xA6FFFFFF),
            ),
          ),
        ),
      ),
    );
  }
}

class _UtilityPill extends StatefulWidget {
  const _UtilityPill({
    required this.label,
    required this.onSelect,
    required this.onMoveUp,
    required this.onMoveDown,
    this.icon,
    this.focusNode,
  });

  final String label;
  final IconData? icon;
  final VoidCallback onSelect;
  final VoidCallback onMoveUp;
  final VoidCallback onMoveDown;
  final FocusNode? focusNode;

  @override
  State<_UtilityPill> createState() => _UtilityPillState();
}

class _UtilityPillState extends State<_UtilityPill> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return Focus(
      skipTraversal: true,
      onKeyEvent: (_, event) {
        if (event is! KeyDownEvent) return KeyEventResult.ignored;
        if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          widget.onMoveUp();
          return KeyEventResult.handled;
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
          widget.onMoveDown();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: TvFocusable(
        focusNode: widget.focusNode,
        ensureVisible: false,
        focusScale: 1.08,
        focusBorderColor: Colors.transparent,
        focusBorderWidth: 0,
        borderRadius: const BorderRadius.all(Radius.circular(999)),
        onFocusChange: (f) {
          if (_focused != f) setState(() => _focused = f);
        },
        onSelect: widget.onSelect,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 130),
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _focused ? Colors.white : const Color(0x14FFFFFF),
            borderRadius: const BorderRadius.all(Radius.circular(999)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (widget.icon != null) ...[
                Icon(
                  widget.icon,
                  size: 14,
                  color: _focused
                      ? const Color(0xFF0A0A0C)
                      : const Color(0xB3FFFFFF),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                widget.label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: _focused
                      ? const Color(0xFF0A0A0C)
                      : const Color(0xB3FFFFFF),
                ),
              ),
            ],
          ),
        ),
      ),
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

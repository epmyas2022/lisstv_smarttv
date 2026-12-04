import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/live_tv/domain/entities/live_channel.dart';
import 'package:material_ui/material_ui.dart';

class LiveChannelCard extends StatefulWidget {
  const LiveChannelCard({
    super.key,
    required this.channel,
    required this.isActive,
    required this.isFavorite,
    required this.onSelect,
    this.onToggleFavorite,
    this.compact = false,
    this.focusNode,
    this.onMoveUp,
    this.onMoveDown,
  });

  final LiveChannel channel;
  final bool isActive;
  final bool isFavorite;
  final ValueChanged<LiveChannel> onSelect;
  final ValueChanged<String>? onToggleFavorite;
  final bool compact;
  final FocusNode? focusNode;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  @override
  State<LiveChannelCard> createState() => _LiveChannelCardState();
}

class _LiveChannelCardState extends State<LiveChannelCard> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final channel = widget.channel;
    final hasLogo = channel.logo.trim().isNotEmpty;

    final card = RepaintBoundary(
      child: TvFocusable(
      focusNode: widget.focusNode,
      focusScale: 1.05,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(14)),
      onFocusChange: (focused) {
        if (_focused != focused) {
          setState(() => _focused = focused);
        }
      },
      onSelect: () => widget.onSelect(channel),
      child: SizedBox(
        width: widget.compact ? 196 : double.infinity,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                decoration: BoxDecoration(
                  borderRadius: const BorderRadius.all(Radius.circular(14)),
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xE62A2C36),
                      Color(0xF214151A),
                    ],
                  ),
                  border: Border.all(
                    color: _focused || widget.isActive
                        ? const Color(0xF2FFFFFF)
                        : const Color(0x1FFFFFFF),
                    width: _focused || widget.isActive ? 2.0 : 1.0,
                  ),
                  boxShadow: _focused || widget.isActive
                      ? const [
                          BoxShadow(
                            color: Color(0xB3000000),
                            blurRadius: 20,
                            offset: Offset(0, 8),
                          ),
                        ]
                      : null,
                ),
                child: ClipRRect(
                  borderRadius: const BorderRadius.all(Radius.circular(12)),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Specular top highlight
                      const IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.center,
                              colors: [
                                Color(0x1FFFFFFF),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                      // Centered white logo plate
                      Center(
                        child: FractionallySizedBox(
                          widthFactor: 0.74,
                          heightFactor: 0.64,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: const BoxDecoration(
                              color: Color(0xF2FFFFFF),
                              borderRadius:
                                  BorderRadius.all(Radius.circular(8)),
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0x52000000),
                                  blurRadius: 14,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: hasLogo
                                ? CachedNetworkImage(
                                    imageUrl: channel.logo,
                                    fit: BoxFit.contain,
                                    memCacheWidth: 240,
                                    memCacheHeight: 160,
                                    fadeInDuration:
                                        const Duration(milliseconds: 120),
                                    placeholder: (_, _) =>
                                        const _FallbackLogoImage(),
                                    errorWidget: (_, _, _) =>
                                        const _FallbackLogoImage(),
                                  )
                                : const _FallbackLogoImage(),
                          ),
                        ),
                      ),
                      // Top-left channel number badge
                      Positioned(
                        top: 8,
                        left: 10,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: const BoxDecoration(
                            color: Color(0x73000000),
                            borderRadius:
                                BorderRadius.all(Radius.circular(999)),
                          ),
                          child: Text(
                            channel.formattedNumber,
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: Color(0xCCFFFFFF),
                              letterSpacing: 0.4,
                            ),
                          ),
                        ),
                      ),
                      // Top-right favorite heart & live active signal dot
                      Positioned(
                        top: 8,
                        right: 10,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (widget.isFavorite)
                              Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Color(0x73000000),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.favorite_rounded,
                                  size: 12,
                                  color: Color(0xFFFF2D38),
                                ),
                              ),
                            if (widget.isActive) ...[
                              if (widget.isFavorite) const SizedBox(width: 6),
                              Container(
                                width: 8,
                                height: 8,
                                decoration: const BoxDecoration(
                                  color: Color(0xFFFF2D38),
                                  shape: BoxShape.circle,
                                  boxShadow: [
                                    BoxShadow(
                                      color: Color(0xF2FF2D38),
                                      blurRadius: 10,
                                    ),
                                  ],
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
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    channel.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      height: 1.2,
                      color: widget.isActive || _focused
                          ? Colors.white
                          : const Color(0xE6FFFFFF),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.isActive
                        ? 'Viendo ahora · ${channel.group}'
                        : channel.group,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0x80FFFFFF),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      ),
    );

    if (widget.onMoveUp == null && widget.onMoveDown == null) {
      return card;
    }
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
      child: card,
    );
  }
}

class _FallbackLogoImage extends StatelessWidget {
  const _FallbackLogoImage();

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/logo.png',
      fit: BoxFit.contain,
    );
  }
}

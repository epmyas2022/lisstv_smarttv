import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/player_control_button.dart';
import 'package:lisstv_smarttv/features/player/presentation/widgets/tv_progress_slider.dart';

class PlayerControlsOverlay extends StatefulWidget {
  const PlayerControlsOverlay({
    super.key,
    required this.visible,
    required this.title,
    required this.isPlaying,
    required this.isMuted,
    required this.positionSeconds,
    required this.durationSeconds,
    this.bufferedSeconds = 0,
    this.endsAtLabel,
    this.seekStepSeconds = 10,
    required this.onTogglePlay,
    required this.onSeekBack,
    required this.onSeekForward,
    required this.onToggleMute,
    required this.onBack,
    this.canOpenEpisodes = false,
    this.onOpenEpisodes,
    this.canOpenProviders = false,
    this.onOpenProviders,
    this.canSwitchFallback = false,
    this.onSwitchFallback,
    this.playButtonFocusNode,
    this.onMoveRightToNextEpisode,
  });

  final bool visible;
  final String title;
  final bool isPlaying;
  final bool isMuted;
  final double positionSeconds;
  final double durationSeconds;
  final double bufferedSeconds;
  final String? endsAtLabel;
  final int seekStepSeconds;
  final VoidCallback onTogglePlay;
  final VoidCallback onSeekBack;
  final VoidCallback onSeekForward;
  final VoidCallback onToggleMute;
  final VoidCallback onBack;
  final bool canOpenEpisodes;
  final VoidCallback? onOpenEpisodes;
  final bool canOpenProviders;
  final VoidCallback? onOpenProviders;
  final bool canSwitchFallback;
  final VoidCallback? onSwitchFallback;
  final FocusNode? playButtonFocusNode;
  final VoidCallback? onMoveRightToNextEpisode;

  @override
  State<PlayerControlsOverlay> createState() => _PlayerControlsOverlayState();
}

class _PlayerControlsOverlayState extends State<PlayerControlsOverlay> {
  final FocusNode _backFocusNode = FocusNode(debugLabel: 'player_back_btn');
  final FocusNode _sliderFocusNode = FocusNode(debugLabel: 'player_slider');

  @override
  void dispose() {
    _backFocusNode.dispose();
    _sliderFocusNode.dispose();
    super.dispose();
  }

  void _focusBack() {
    if (_backFocusNode.canRequestFocus) {
      _backFocusNode.requestFocus();
    }
  }

  void _focusSlider() {
    if (_sliderFocusNode.canRequestFocus) {
      _sliderFocusNode.requestFocus();
    }
  }

  void _focusPlay() {
    final playNode = widget.playButtonFocusNode;
    if (playNode != null && playNode.canRequestFocus) {
      playNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeFocus(
      excluding: !widget.visible,
      child: IgnorePointer(
        ignoring: !widget.visible,
        child: AnimatedOpacity(
          opacity: widget.visible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 180),
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  Color(0xE6000000),
                  Color(0x4D000000),
                  Color(0x80000000),
                ],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppConfig.tvOverscanHorizontal,
              vertical: AppConfig.tvOverscanVertical,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onKeyEvent: (_, event) {
                    if (event is KeyDownEvent &&
                        event.logicalKey == LogicalKeyboardKey.arrowDown) {
                      _focusSlider();
                      return KeyEventResult.handled;
                    }
                    return KeyEventResult.ignored;
                  },
                  child: Row(
                    children: [
                      PlayerControlButton(
                        focusNode: _backFocusNode,
                        icon: Icons.arrow_back_rounded,
                        label: 'Volver',
                        onSelect: widget.onBack,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TvProgressSlider(
                      focusNode: _sliderFocusNode,
                      positionSeconds: widget.positionSeconds,
                      durationSeconds: widget.durationSeconds,
                      bufferedSeconds: widget.bufferedSeconds,
                      endsAtLabel: widget.endsAtLabel,
                      onSeekBack: widget.onSeekBack,
                      onSeekForward: widget.onSeekForward,
                      onMoveUp: _focusBack,
                      onMoveDown: _focusPlay,
                    ),
                    const SizedBox(height: 14),
                    Focus(
                      canRequestFocus: false,
                      skipTraversal: true,
                      onKeyEvent: (_, event) {
                        if (event is KeyDownEvent &&
                            event.logicalKey == LogicalKeyboardKey.arrowUp) {
                          _focusSlider();
                          return KeyEventResult.handled;
                        }
                        return KeyEventResult.ignored;
                      },
                      child: Row(
                        children: [
                          PlayerControlButton(
                            focusNode: widget.playButtonFocusNode,
                            autofocus: true,
                            large: true,
                            icon: widget.isPlaying
                                ? Icons.pause_rounded
                                : Icons.play_arrow_rounded,
                            label: widget.isPlaying ? 'Pausar' : 'Reproducir',
                            onSelect: widget.onTogglePlay,
                          ),
                          const SizedBox(width: 16),
                          PlayerControlButton(
                            icon: widget.seekStepSeconds == 30
                                ? Icons.replay_30_rounded
                                : Icons.replay_10_rounded,
                            label: 'Retroceder ${widget.seekStepSeconds}s',
                            onSelect: widget.onSeekBack,
                          ),
                          const SizedBox(width: 12),
                          PlayerControlButton(
                            icon: widget.seekStepSeconds == 30
                                ? Icons.forward_30_rounded
                                : Icons.forward_10_rounded,
                            label: 'Adelantar ${widget.seekStepSeconds}s',
                            onSelect: widget.onSeekForward,
                          ),
                          const SizedBox(width: 12),
                          Focus(
                            canRequestFocus: false,
                            skipTraversal: true,
                            onKeyEvent: (_, event) {
                              if (event is KeyDownEvent &&
                                  event.logicalKey ==
                                      LogicalKeyboardKey.arrowRight &&
                                  !(widget.canOpenEpisodes &&
                                      widget.onOpenEpisodes != null) &&
                                  !(widget.canOpenProviders &&
                                      widget.onOpenProviders != null) &&
                                  !(widget.canSwitchFallback &&
                                      widget.onSwitchFallback != null) &&
                                  widget.onMoveRightToNextEpisode != null) {
                                widget.onMoveRightToNextEpisode!();
                                return KeyEventResult.handled;
                              }
                              return KeyEventResult.ignored;
                            },
                            child: PlayerControlButton(
                              icon: widget.isMuted
                                  ? Icons.volume_off_rounded
                                  : Icons.volume_up_rounded,
                              label: widget.isMuted
                                  ? 'Activar sonido'
                                  : 'Silenciar',
                              onSelect: widget.onToggleMute,
                            ),
                          ),
                          if (widget.canOpenEpisodes &&
                              widget.onOpenEpisodes != null) ...[
                            const SizedBox(width: 12),
                            Focus(
                              canRequestFocus: false,
                              skipTraversal: true,
                              onKeyEvent: (_, event) {
                                if (event is KeyDownEvent &&
                                    event.logicalKey ==
                                        LogicalKeyboardKey.arrowRight &&
                                    !(widget.canOpenProviders &&
                                        widget.onOpenProviders != null) &&
                                    !(widget.canSwitchFallback &&
                                        widget.onSwitchFallback != null) &&
                                    widget.onMoveRightToNextEpisode != null) {
                                  widget.onMoveRightToNextEpisode!();
                                  return KeyEventResult.handled;
                                }
                                return KeyEventResult.ignored;
                              },
                              child: PlayerControlButton(
                                icon: Icons.video_library_rounded,
                                label: 'Episodios',
                                onSelect: widget.onOpenEpisodes!,
                              ),
                            ),
                          ],
                          if (widget.canOpenProviders &&
                              widget.onOpenProviders != null) ...[
                            const SizedBox(width: 12),
                            Focus(
                              canRequestFocus: false,
                              skipTraversal: true,
                              onKeyEvent: (_, event) {
                                if (event is KeyDownEvent &&
                                    event.logicalKey ==
                                        LogicalKeyboardKey.arrowRight &&
                                    !(widget.canSwitchFallback &&
                                        widget.onSwitchFallback != null) &&
                                    widget.onMoveRightToNextEpisode != null) {
                                  widget.onMoveRightToNextEpisode!();
                                  return KeyEventResult.handled;
                                }
                                return KeyEventResult.ignored;
                              },
                              child: PlayerControlButton(
                                icon: Icons.layers_rounded,
                                label: 'Cambiar fuente',
                                onSelect: widget.onOpenProviders!,
                              ),
                            ),
                          ],
                          if (widget.canSwitchFallback &&
                              widget.onSwitchFallback != null) ...[
                            const SizedBox(width: 12),
                            Focus(
                              canRequestFocus: false,
                              skipTraversal: true,
                              onKeyEvent: (_, event) {
                                if (event is KeyDownEvent &&
                                    event.logicalKey ==
                                        LogicalKeyboardKey.arrowRight &&
                                    widget.onMoveRightToNextEpisode != null) {
                                  widget.onMoveRightToNextEpisode!();
                                  return KeyEventResult.handled;
                                }
                                return KeyEventResult.ignored;
                              },
                              child: PlayerControlButton(
                                icon: Icons.swap_horiz_rounded,
                                label: 'Cambiar fuente alternativa',
                                onSelect: widget.onSwitchFallback!,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lisstv_smarttv/app/config/app_config.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/core/widgets/layout/brand_logo.dart';
import 'package:lisstv_smarttv/core/widgets/layout/nav_link_item.dart';
import 'package:lisstv_smarttv/core/widgets/layout/provider_selector_button.dart';
import 'package:lisstv_smarttv/features/auth/presentation/controllers/auth_controller.dart';
import 'package:lisstv_smarttv/features/home/presentation/controllers/providers_controller.dart';

enum TvNavDestination { home, movies, series, liveTv, myList }

class TvTopNavbar extends ConsumerWidget {
  const TvTopNavbar({
    super.key,
    required this.activeDestination,
    required this.onSelectDestination,
    required this.onOpenSearch,
    required this.onOpenProfile,
    this.isScrolled = false,
    this.navbarFocusScopeNode,
    this.primaryFocusNode,
    this.onMoveDown,
  });

  final TvNavDestination? activeDestination;
  final ValueChanged<TvNavDestination> onSelectDestination;
  final VoidCallback onOpenSearch;
  final VoidCallback onOpenProfile;
  final bool isScrolled;
  final FocusScopeNode? navbarFocusScopeNode;
  final FocusNode? primaryFocusNode;
  final VoidCallback? onMoveDown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final providers = ref.watch(providersControllerProvider).valueOrNull;
    final user = ref.watch(authControllerProvider).valueOrNull;
    final supportsMovies = providers?.supportsMovies ?? true;
    final supportsSeries = providers?.supportsSeries ?? true;

    return FocusScope(
      node: navbarFocusScopeNode,
      onKeyEvent: (_, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.arrowDown &&
            onMoveDown != null) {
          onMoveDown!();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        padding: const EdgeInsets.symmetric(
          horizontal: AppConfig.tvOverscanHorizontal,
          vertical: 16,
        ),
        decoration: BoxDecoration(
          color: isScrolled ? AppColors.background : Colors.transparent,
          gradient: isScrolled
              ? null
              : const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xE6090A0C),
                    Color(0x66090A0C),
                    Colors.transparent,
                  ],
                ),
          border: isScrolled
              ? const Border(
                  bottom: BorderSide(color: AppColors.surfaceBorder),
                )
              : null,
        ),
        child: FocusTraversalGroup(
          policy: ReadingOrderTraversalPolicy(),
          child: Row(
            children: [
              _NavbarBrandButton(
                onSelect: () => onSelectDestination(TvNavDestination.home),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      NavLinkItem(
                        focusNode: primaryFocusNode,
                        label: 'Inicio',
                        active: activeDestination == TvNavDestination.home,
                        onSelect: () =>
                            onSelectDestination(TvNavDestination.home),
                      ),
                      if (supportsMovies) ...[
                        const SizedBox(width: 12),
                        NavLinkItem(
                          label: 'Películas',
                          active: activeDestination == TvNavDestination.movies,
                          onSelect: () =>
                              onSelectDestination(TvNavDestination.movies),
                        ),
                      ],
                      if (supportsSeries) ...[
                        const SizedBox(width: 12),
                        NavLinkItem(
                          label: 'Series',
                          active: activeDestination == TvNavDestination.series,
                          onSelect: () =>
                              onSelectDestination(TvNavDestination.series),
                        ),
                      ],
                      const SizedBox(width: 12),
                      NavLinkItem(
                        label: 'En Vivo',
                        active: activeDestination == TvNavDestination.liveTv,
                        onSelect: () =>
                            onSelectDestination(TvNavDestination.liveTv),
                      ),
                      const SizedBox(width: 12),
                      NavLinkItem(
                        label: 'Mi Lista',
                        active: activeDestination == TvNavDestination.myList,
                        onSelect: () =>
                            onSelectDestination(TvNavDestination.myList),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              if (activeDestination != TvNavDestination.liveTv) ...[
                const ProviderSelectorButton(),
                const SizedBox(width: 12),
              ],
              _NavbarIconButton(
                icon: Icons.search_rounded,
                tooltip: 'Buscar',
                onSelect: onOpenSearch,
              ),
              const SizedBox(width: 10),
              _NavbarAvatarButton(
                avatarUrl: user?.avatarUrl,
                userName: user?.name,
                onSelect: onOpenProfile,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NavbarBrandButton extends StatefulWidget {
  const _NavbarBrandButton({required this.onSelect});

  final VoidCallback onSelect;

  @override
  State<_NavbarBrandButton> createState() => _NavbarBrandButtonState();
}

class _NavbarBrandButtonState extends State<_NavbarBrandButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      ensureVisible: false,
      focusScale: 1.06,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(12)),
      onFocusChange: (focused) {
        if (_focused != focused) {
          setState(() => _focused = focused);
        }
      },
      onSelect: widget.onSelect,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: _focused ? const Color(0x1FFFFFFF) : Colors.transparent,
          borderRadius: const BorderRadius.all(Radius.circular(12)),
          border: Border.all(
            color: _focused ? const Color(0x80FFFFFF) : Colors.transparent,
            width: 1.5,
          ),
        ),
        child: const BrandWordmark(fontSize: 23),
      ),
    );
  }
}

class _NavbarAvatarButton extends StatefulWidget {
  const _NavbarAvatarButton({
    required this.avatarUrl,
    required this.userName,
    required this.onSelect,
  });

  final String? avatarUrl;
  final String? userName;
  final VoidCallback onSelect;

  @override
  State<_NavbarAvatarButton> createState() => _NavbarAvatarButtonState();
}

class _NavbarAvatarButtonState extends State<_NavbarAvatarButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final hasAvatar = widget.avatarUrl != null && widget.avatarUrl!.isNotEmpty;
    return TvFocusable(
      ensureVisible: false,
      focusScale: 1.10,
      focusBorderColor: Colors.transparent,
      focusBorderWidth: 0,
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      onFocusChange: (focused) {
        if (_focused != focused) {
          setState(() => _focused = focused);
        }
      },
      onSelect: widget.onSelect,
      child: Tooltip(
        message: 'Perfil',
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(
              color: _focused ? Colors.white : const Color(0x33FFFFFF),
              width: _focused ? 2.5 : 1.5,
            ),
            boxShadow: _focused
                ? const [
                    BoxShadow(
                      color: Color(0x50FFFFFF),
                      blurRadius: 16,
                    ),
                  ]
                : null,
          ),
          child: ClipOval(
            child: ColoredBox(
              color: const Color(0x18FFFFFF),
              child: hasAvatar
                  ? CachedNetworkImage(
                      imageUrl: widget.avatarUrl!,
                      width: 40,
                      height: 40,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => const Icon(
                        Icons.person_outline_rounded,
                        size: 20,
                        color: AppColors.textPrimary,
                      ),
                    )
                  : Center(
                      child: widget.userName != null &&
                              widget.userName!.isNotEmpty
                          ? Text(
                              widget.userName![0].toUpperCase(),
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            )
                          : const Icon(
                              Icons.person_outline_rounded,
                              size: 20,
                              color: AppColors.textPrimary,
                            ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavbarIconButton extends StatefulWidget {
  const _NavbarIconButton({
    required this.icon,
    required this.tooltip,
    required this.onSelect,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onSelect;

  @override
  State<_NavbarIconButton> createState() => _NavbarIconButtonState();
}

class _NavbarIconButtonState extends State<_NavbarIconButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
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
      child: Tooltip(
        message: widget.tooltip,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          width: 42,
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _focused ? Colors.white : const Color(0x18FFFFFF),
            shape: BoxShape.circle,
            border: Border.all(
              color: _focused ? Colors.white : const Color(0x24FFFFFF),
            ),
            boxShadow: _focused
                ? const [
                    BoxShadow(
                      color: Color(0x40FFFFFF),
                      blurRadius: 18,
                    ),
                  ]
                : null,
          ),
          child: Icon(
            widget.icon,
            size: 20,
            color: _focused ? AppColors.background : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

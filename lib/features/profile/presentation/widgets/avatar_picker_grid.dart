import 'package:cached_network_image/cached_network_image.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lisstv_smarttv/app/theme/app_colors.dart';
import 'package:lisstv_smarttv/core/widgets/focus/tv_focusable.dart';
import 'package:lisstv_smarttv/features/profile/domain/entities/avatar_item.dart';

class AvatarPickerGrid extends StatelessWidget {
  const AvatarPickerGrid({
    super.key,
    required this.avatars,
    required this.updating,
    required this.onSelectAvatar,
  });

  final List<AvatarItem> avatars;
  final bool updating;
  final ValueChanged<AvatarItem> onSelectAvatar;

  @override
  Widget build(BuildContext context) {
    if (avatars.isEmpty) {
      return const Text(
        'No hay avatares predefinidos disponibles.',
        style: TextStyle(color: AppColors.textSecondary),
      );
    }

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 8,
        mainAxisSpacing: 16,
        crossAxisSpacing: 16,
        childAspectRatio: 1,
      ),
      itemCount: avatars.length,
      itemBuilder: (_, index) {
        final avatar = avatars[index];
        return TvFocusable(
          onSelect: updating ? null : () => onSelectAvatar(avatar),
          borderRadius: const BorderRadius.all(Radius.circular(999)),
          child: ClipOval(
            child: CachedNetworkImage(
              imageUrl: avatar.imageUrl,
              fit: BoxFit.cover,
              errorWidget: (_, _, _) => const ColoredBox(
                color: AppColors.surfaceHover,
              ),
            ),
          ),
        );
      },
    );
  }
}

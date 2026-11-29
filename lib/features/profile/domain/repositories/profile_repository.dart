import 'package:lisstv_smarttv/features/auth/domain/entities/auth_user.dart';
import 'package:lisstv_smarttv/features/profile/domain/entities/avatar_item.dart';

abstract class ProfileRepository {
  Future<List<AvatarItem>> fetchPredefinedAvatars();
  Future<AuthUser> updateAvatarFromUrl(String avatarUrl);
}

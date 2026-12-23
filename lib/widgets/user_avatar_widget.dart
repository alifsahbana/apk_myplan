import 'package:flutter/material.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class AvatarOption {
  final String id;
  final String assetPath;
  final String labelId;
  final String labelEn;
  final String gender; // 'male' | 'female'

  const AvatarOption({
    required this.id,
    required this.assetPath,
    required this.labelId,
    required this.labelEn,
    required this.gender,
  });
}

/// Katalog 10 Avatar 3D MyPlan (5 Cowok, 5 Cewek)
class AvatarCatalog {
  static const List<AvatarOption> all = [
    // 5 Avatar Cowok
    AvatarOption(
      id: 'avatar_m1',
      assetPath: 'assets/avatars/avatar_m1.png',
      labelId: 'Alex',
      labelEn: 'Alex',
      gender: 'male',
    ),
    AvatarOption(
      id: 'avatar_m2',
      assetPath: 'assets/avatars/avatar_m2.png',
      labelId: 'Kevin',
      labelEn: 'Kevin',
      gender: 'male',
    ),
    AvatarOption(
      id: 'avatar_m3',
      assetPath: 'assets/avatars/avatar_m3.png',
      labelId: 'Raka',
      labelEn: 'Raka',
      gender: 'male',
    ),
    AvatarOption(
      id: 'avatar_m4',
      assetPath: 'assets/avatars/avatar_m4.png',
      labelId: 'Leo',
      labelEn: 'Leo',
      gender: 'male',
    ),
    AvatarOption(
      id: 'avatar_m5',
      assetPath: 'assets/avatars/avatar_m5.png',
      labelId: 'Bima',
      labelEn: 'Bima',
      gender: 'male',
    ),
    // 5 Avatar Cewek
    AvatarOption(
      id: 'avatar_f1',
      assetPath: 'assets/avatars/avatar_f1.png',
      labelId: 'Nadia',
      labelEn: 'Nadia',
      gender: 'female',
    ),
    AvatarOption(
      id: 'avatar_f2',
      assetPath: 'assets/avatars/avatar_f2.png',
      labelId: 'Clara',
      labelEn: 'Clara',
      gender: 'female',
    ),
    AvatarOption(
      id: 'avatar_f3',
      assetPath: 'assets/avatars/avatar_f3.png',
      labelId: 'Sari',
      labelEn: 'Sari',
      gender: 'female',
    ),
    AvatarOption(
      id: 'avatar_f4',
      assetPath: 'assets/avatars/avatar_f4.png',
      labelId: 'Rina',
      labelEn: 'Rina',
      gender: 'female',
    ),
    AvatarOption(
      id: 'avatar_f5',
      assetPath: 'assets/avatars/avatar_f5.png',
      labelId: 'Luna',
      labelEn: 'Luna',
      gender: 'female',
    ),
  ];

  static List<AvatarOption> get maleAvatars =>
      all.where((a) => a.gender == 'male').toList();

  static List<AvatarOption> get femaleAvatars =>
      all.where((a) => a.gender == 'female').toList();

  static AvatarOption? findById(String? id) {
    if (id == null || id.isEmpty) return null;
    for (final a in all) {
      if (a.id == id) return a;
    }
    return null;
  }
}

/// Widget lingkaran foto profil yang konsisten di Beranda & Profil.
/// Prioritas: Avatar 3D pilihan user -> Foto akun Google -> Ikon default.
class UserAvatarWidget extends StatelessWidget {
  final UserModel user;
  final double size;
  final Color borderColor;
  final double borderWidth;
  final Color fallbackBgColor;
  final Color fallbackIconColor;
  final bool showEditBadge;
  final VoidCallback? onTap;

  const UserAvatarWidget({
    super.key,
    required this.user,
    this.size = 56,
    this.borderColor = Colors.white,
    this.borderWidth = 1.5,
    this.fallbackBgColor = AppColors.surfaceSoft,
    this.fallbackIconColor = AppColors.brandBlueDark,
    this.showEditBadge = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final preset = AvatarCatalog.findById(user.avatarId);

    Widget avatarContent;
    if (preset != null) {
      avatarContent = Image.asset(
        preset.assetPath,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _defaultIcon(),
      );
    } else if (user.photoUrl != null && user.photoUrl!.isNotEmpty) {
      avatarContent = Image.network(
        user.photoUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _defaultIcon(),
      );
    } else {
      avatarContent = _defaultIcon();
    }

    final circle = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fallbackBgColor,
        shape: BoxShape.circle,
        border: Border.all(color: borderColor, width: borderWidth),
      ),
      clipBehavior: Clip.antiAlias,
      child: avatarContent,
    );

    final widget = showEditBadge
        ? Stack(
            clipBehavior: Clip.none,
            children: [
              circle,
              Positioned(
                right: -2,
                bottom: -2,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.brandBlue, width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.15),
                        blurRadius: 4,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.edit_rounded,
                    size: 12,
                    color: AppColors.brandBlueDark,
                  ),
                ),
              ),
            ],
          )
        : circle;

    if (onTap != null) {
      return GestureDetector(onTap: onTap, child: widget);
    }
    return widget;
  }

  Widget _defaultIcon() {
    return Center(
      child: Icon(
        Icons.person,
        color: fallbackIconColor,
        size: size * 0.54,
      ),
    );
  }
}

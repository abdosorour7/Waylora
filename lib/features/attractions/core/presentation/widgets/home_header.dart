import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:waylora/features/profile/presentation/controllers/profile_controller.dart';

class HomeHeader extends StatelessWidget {
  final String? location;
  final String? userName;
  final bool hasUnreadNotifications;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onProfileTap;

  const HomeHeader({
    super.key,
    this.location,
    this.userName,
    this.hasUnreadNotifications = true,
    this.onNotificationTap,
    this.onProfileTap,
  });

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'home_good_morning';
    if (hour < 17) return 'home_good_afternoon';
    return 'home_good_evening';
  }

  String _resolveDisplayName() {
    if (userName != null && userName!.trim().isNotEmpty) {
      return userName!.trim();
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      return 'home_guest'.tr;
    }

    final displayName = user.displayName?.trim();
    if (displayName != null && displayName.isNotEmpty) {
      return displayName.split(RegExp(r'\s+')).first;
    }

    final email = user.email?.trim();
    if (email != null && email.contains('@')) {
      final prefix = email.split('@').first;
      if (prefix.isNotEmpty) {
        return prefix[0].toUpperCase() + prefix.substring(1);
      }
    }

    return 'home_explorer'.tr;
  }

  /// Shrinks a long name to fit instead of cutting it off.
  Widget _greeting(String name) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Text(
        _timeGreeting().trParams({'name': name}),
        style: AttractionsTextStyles.headlineLg,
        maxLines: 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Prefer the first name saved in the profile; the sign-in name does not
    // change when the profile is edited.
    // Loaded here if the Profile tab has not created it yet.
    final ProfileController? profile = userName != null
        ? null
        : Get.isRegistered<ProfileController>()
        ? Get.find<ProfileController>()
        : Get.put(ProfileController());

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                location ?? 'home_default_location'.tr,
                style: AttractionsTextStyles.bodySm,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              if (profile == null)
                _greeting(_resolveDisplayName())
              else
                Obx(() {
                  final first = profile.firstName.value.trim();
                  return _greeting(
                    first.isEmpty || profile.isGuest.value
                        ? _resolveDisplayName()
                        : first,
                  );
                }),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Stack(
          children: [
            InkWell(
              onTap: onNotificationTap,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AttractionsColors.surfaceContainerLowest,
                  shape: BoxShape.circle,
                  border: Border.all(color: AttractionsColors.outlineVariant),
                ),
                child: const Icon(
                  Icons.notifications_outlined,
                  size: 20,
                  color: AttractionsColors.onSurface,
                ),
              ),
            ),
            if (hasUnreadNotifications)
              PositionedDirectional(
                top: 8,
                end: 10,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: AttractionsColors.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 8),
        StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: FirebaseAuth.instance.currentUser != null &&
              !FirebaseAuth.instance.currentUser!.isAnonymous
              ? FirebaseFirestore.instance
              .collection('users')
              .doc(FirebaseAuth.instance.currentUser!.uid)
              .snapshots()
              : null,
          builder: (context, snapshot) {
            final user = FirebaseAuth.instance.currentUser;

            final firestorePhotoUrl =
            snapshot.data?.data()?['photoUrl'] as String?;

            final imageUrl = firestorePhotoUrl ?? user?.photoURL;

            return InkWell(
              onTap: onProfileTap,
              borderRadius: BorderRadius.circular(999),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AttractionsColors.primaryContainer,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AttractionsColors.outlineVariant,
                  ),
                ),
                child: ClipOval(
                  child: imageUrl != null && imageUrl.isNotEmpty
                      ? Image.network(
                    imageUrl,
                    width: 40,
                    height: 40,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) {
                      return const Icon(
                        Icons.person_outline,
                        size: 20,
                        color: AttractionsColors.onPrimaryContainer,
                      );
                    },
                  )
                      : const Icon(
                    Icons.person_outline,
                    size: 20,
                    color: AttractionsColors.onPrimaryContainer,
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}
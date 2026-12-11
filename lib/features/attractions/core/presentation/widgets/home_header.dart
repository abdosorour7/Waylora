import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class HomeHeader extends StatelessWidget {
  final String location;
  final String? userName;
  final bool hasUnreadNotifications;
  final VoidCallback? onNotificationTap;
  final VoidCallback? onProfileTap;

  const HomeHeader({
    super.key,
    this.location = 'Cairo, Egypt',
    this.userName,
    this.hasUnreadNotifications = true,
    this.onNotificationTap,
    this.onProfileTap,
  });

  String _timeGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _resolveDisplayName() {
    if (userName != null && userName!.trim().isNotEmpty) {
      return userName!.trim();
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.isAnonymous) {
      return 'Guest';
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

    return 'Explorer';
  }

  @override
  Widget build(BuildContext context) {
    final greeting = '${_timeGreeting()}, ${_resolveDisplayName()}';

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                location,
                style: AttractionsTextStyles.bodySm,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                greeting,
                style: AttractionsTextStyles.headlineLg,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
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
              Positioned(
                top: 8,
                right: 10,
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

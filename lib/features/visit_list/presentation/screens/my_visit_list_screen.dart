import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/presentation/ai_chat_routes.dart';
import 'package:waylora/features/attraction_details/presentation/attraction_details_routes.dart';
import 'package:waylora/features/attractions/core/presentation/screens/attractions_discovery_screen.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/waylora_bottom_nav.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';
import 'package:waylora/features/visit_list/data/models/visit_list_item.dart';
import 'package:waylora/features/visit_list/presentation/controllers/visit_list_controller.dart';
import 'package:waylora/features/visit_list/presentation/feedback/app_snackbar.dart';
import 'package:waylora/features/visit_list/presentation/widgets/guest_list_banner.dart';
import 'package:waylora/features/visit_list/presentation/widgets/visit_list_empty_state.dart';
import 'package:waylora/features/visit_list/presentation/widgets/visit_list_sort_bar.dart';
import 'package:waylora/features/visit_list/presentation/widgets/visit_list_tab_switcher.dart';
import 'package:waylora/features/visit_list/presentation/widgets/visit_list_tile.dart';
import 'package:waylora/features/visit_list/presentation/widgets/visit_progress_card.dart';
import 'package:waylora/features/profile/profile_routes.dart';

import '../../../map/presentation/map_routes.dart';

class MyVisitListScreen extends GetView<VisitListController> {
  const MyVisitListScreen({super.key});

  static const int _navIndex = 2;
  static const String _homeRoute = '/home';
  static const double _padding = 20;
  static const Duration _tabSwitchDuration = Duration(milliseconds: 220);

  @override
  Widget build(BuildContext context) {
    // Light page: force dark status-bar icons (the details hero sets light).
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AttractionsColors.surface,
        bottomNavigationBar: WayloraBottomNav(
          currentIndex: _navIndex,
          onTap: _onNavTap,
        ),
        body: SafeArea(bottom: false, child: Obx(_buildBody)),
      ),
    );
  }

  Widget _buildBody() {
    switch (controller.status.value) {
      case VisitListStatus.loading:
        return const _ListSkeleton();
      case VisitListStatus.error:
        return Center(
          child: VisitListEmptyState(
            icon: Icons.cloud_off_rounded,
            title: "Couldn't load your list".tr,
            message: 'Check your connection and try again.'.tr,
            actionLabel: 'Try again'.tr,
            onAction: controller.retry,
          ),
        );
      case VisitListStatus.ready:
        if (controller.owner.value == null) {
          return Center(
            child: VisitListEmptyState(
              icon: Icons.lock_outline_rounded,
              title: 'Sign in to build your list'.tr,
              message:
                  'Save the places you want to visit and track your trip.'.tr,
            ),
          );
        }
        return _buildList();
    }
  }

  Widget _buildList() {
    final items = controller.itemsForSelectedTab;

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(_padding, 16, _padding, 16),
          sliver: SliverList.list(
            children: [
              Text('My Visit List'.tr, style: AttractionsTextStyles.headlineLg),
              const SizedBox(height: 4),
              Text(
                'Plan your trip and track the places you have been.'.tr,
                style: AttractionsTextStyles.bodyMd.copyWith(
                  color: AttractionsColors.onSurfaceVariant,
                ),
              ),
              if (controller.isGuest) ...[
                const SizedBox(height: 16),
                const GuestListBanner(),
              ],
              if (controller.totalCount > 0) ...[
                const SizedBox(height: 20),
                VisitProgressCard(
                  visitedCount: controller.visitedCount,
                  totalCount: controller.totalCount,
                ),
              ],
              const SizedBox(height: 20),
              VisitListTabSwitcher(
                selected: controller.selectedTab.value,
                toVisitCount: controller.totalCount - controller.visitedCount,
                visitedCount: controller.visitedCount,
                onChanged: controller.selectTab,
              ),
            ],
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(_padding, 0, _padding, 24),
          sliver: SliverToBoxAdapter(
            // Fade-through between tabs instead of an instant swap.
            child: AnimatedSwitcher(
              duration: _tabSwitchDuration,
              switchInCurve: Curves.easeOutCubic,
              switchOutCurve: Curves.easeInCubic,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topCenter,
                children: [...previous, ?current],
              ),
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, 0.02),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey(controller.selectedTab.value),
                child: AnimatedSwitcher(
                  duration: _tabSwitchDuration,
                  child: items.isEmpty
                      ? Padding(
                          key: const ValueKey('empty'),
                          padding: const EdgeInsets.only(top: 24),
                          child: _buildEmptyTab(),
                        )
                      : Column(
                          key: const ValueKey('items'),
                          children: [
                            if (items.length > 1)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: VisitListSortBar(
                                  count: items.length,
                                  tab: controller.selectedTab.value,
                                  sort: controller.sort.value,
                                  onChanged: controller.setSort,
                                ),
                              ),
                            for (final item in items) _buildTile(item),
                          ],
                        ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTile(VisitListItem item) {
    return VisitListTile(
      key: ValueKey(item.id),
      item: item,
      onTap: () => AttractionDetailsRoutes.open(item.attraction),
      onVisitedChanged: () => _toggleVisitedWithUndo(item.id),
      onDismissed: () => _removeWithUndo(item.id),
    );
  }

  Widget _buildEmptyTab() {
    final isToVisitTab = controller.selectedTab.value == VisitListTab.toVisit;

    if (controller.totalCount == 0) {
      return VisitListEmptyState(
        icon: Icons.bookmark_add_outlined,
        title: 'Your list is empty'.tr,
        message: 'Tap Save on any attraction to plan your visit.'.tr,
        actionLabel: 'Explore attractions'.tr,
        onAction: _openDiscovery,
      );
    }
    if (isToVisitTab) {
      return VisitListEmptyState(
        icon: Icons.celebration_outlined,
        title: 'All caught up!'.tr,
        message: "You've visited every place on your list.".tr,
        actionLabel: 'Find more places'.tr,
        onAction: _openDiscovery,
      );
    }
    return VisitListEmptyState(
      icon: Icons.task_alt_rounded,
      title: 'No visits yet'.tr,
      message: 'Tap the circle next to a place once you have been there.'.tr,
    );
  }

  void _toggleVisitedWithUndo(String attractionId) {
    final previous = controller.toggleVisited(attractionId);
    if (previous == null) return;
    showAppSnackbar(
      previous.visited ? 'Marked as not visited'.tr : 'Marked as visited'.tr,
      actionLabel: 'Undo'.tr,
      onAction: () => controller.restore(previous),
    );
  }

  void _removeWithUndo(String attractionId) {
    final removed = controller.remove(attractionId);
    if (removed == null) return;
    showAppSnackbar(
      'Removed from your list'.tr,
      actionLabel: 'Undo'.tr,
      onAction: () => controller.restore(removed),
    );
  }

  void _openDiscovery() {
    Get.to(
      () => const AttractionsDiscoveryScreen(
        onAttractionTap: AttractionDetailsRoutes.open,
      ),
    );
  }

  void _onNavTap(int index) {
    if (index == 0) {
      Get.until((route) => route.settings.name == _homeRoute);
    } else if (index == 1) {
      MapRoutes.open();
    } else if (index == 3) {
      AiChatRoutes.open();
    } else if (index == 4) {
      ProfileRoutes.open();
    }
  }
}

/// Placeholder shaped like the real page while the list loads.
class _ListSkeleton extends StatelessWidget {
  const _ListSkeleton();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Loading your list'.tr,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          MyVisitListScreen._padding,
          16,
          MyVisitListScreen._padding,
          16,
        ),
        children: [
          _block(width: 200, height: 28),
          const SizedBox(height: 10),
          _block(width: 260, height: 14),
          const SizedBox(height: 24),
          _block(height: 72, radius: 16),
          const SizedBox(height: 20),
          _block(height: 40, radius: 12),
          const SizedBox(height: 20),
          for (var i = 0; i < 3; i++) ...[
            _block(height: 78, radius: 14),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }

  static Widget _block({
    double? width,
    required double height,
    double radius = 6,
  }) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: AttractionsColors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}

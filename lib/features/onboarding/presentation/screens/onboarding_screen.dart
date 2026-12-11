import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/onboarding/presentation/controllers/onboarding_controller.dart';
import 'package:waylora/theme/app_theme.dart';

class _Slide {
  const _Slide(this.icon, this.tagKey, this.titleKey, this.bodyKey);
  final IconData icon;
  final String tagKey;
  final String titleKey;
  final String bodyKey;
}

const _slides = [
  _Slide(Icons.explore_rounded, 'onb_tag_1', 'onb_title_1', 'onb_body_1'),
  _Slide(Icons.auto_awesome_rounded, 'onb_tag_2', 'onb_title_2', 'onb_body_2'),
  _Slide(
    Icons.notifications_active_rounded,
    'onb_tag_3',
    'onb_title_3',
    'onb_body_3',
  ),
];

class OnboardingScreen extends GetView<OnboardingController> {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  end: AppSpacing.lg,
                  top: AppSpacing.sm,
                ),
                child: Obx(
                      () => AnimatedOpacity(
                    duration: const Duration(milliseconds: 150),
                    opacity: controller.isLastPage ? 0 : 1,
                    child: TextButton(
                      onPressed: controller.isLastPage ? null : controller.finish,
                      child: Text('skip'.tr),
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: controller.pageController,
                onPageChanged: controller.onPageChanged,
                itemCount: _slides.length,
                itemBuilder: (_, i) => _SlideView(slide: _slides[i]),
              ),
            ),
            Obx(
                  () => Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(_slides.length, (i) {
                  final active = i == controller.currentPage.value;
                  return AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: active ? 20 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: active ? AppColors.primary : AppColors.outline,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  );
                }),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.pageMargin),
              child: Obx(
                    () => ElevatedButton(
                  onPressed: controller.next,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        (controller.isLastPage ? 'get_started' : 'next').tr,
                        style: text.labelLarge?.copyWith(
                          color: AppColors.onPrimary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      // Arrow mirrors automatically in RTL.
                      const Icon(Icons.arrow_forward_rounded, size: 18),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  const _SlideView({required this.slide});

  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.pageMargin),
      child: Column(
        children: [
          const SizedBox(height: AppSpacing.lg),
          Container(
            height: 280,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.xl),
              gradient: const LinearGradient(
                begin: AlignmentDirectional.topStart,
                end: AlignmentDirectional.bottomEnd,
                colors: [AppColors.primaryContainer, AppColors.surfaceMedium],
              ),
            ),
            child: Center(
              child: Container(
                width: 132,
                height: 132,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
                child: Icon(slide.icon, size: 64, color: AppColors.onPrimary),
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: AppSpacing.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.accentContainer,
              borderRadius: BorderRadius.circular(AppRadius.full),
            ),
            child: Text(
              slide.tagKey.tr,
              style: text.labelSmall?.copyWith(
                color: AppColors.onAccentContainer,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            slide.titleKey.tr,
            textAlign: TextAlign.center,
            style: text.headlineLarge,
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            slide.bodyKey.tr,
            textAlign: TextAlign.center,
            style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
        ],
      ),
    );
  }
}

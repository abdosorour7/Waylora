import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/onboarding/data/interest.dart';
import 'package:waylora/features/onboarding/presentation/controllers/interest_controller.dart';
import 'package:waylora/features/onboarding/presentation/widgets/interest_card.dart';
import 'package:waylora/theme/app_theme.dart';

class InterestSelectionScreen extends GetView<InterestController> {
  const InterestSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;

    return Scaffold(
      appBar: controller.fromSettings
          ? AppBar(title: Text('settings_interests'.tr, style: text.titleLarge))
          : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.pageMargin,
            AppSpacing.lg,
            AppSpacing.pageMargin,
            AppSpacing.pageMargin,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (!controller.fromSettings) ...[
                const SizedBox(height: AppSpacing.lg),
                Text('interests_title'.tr, style: text.headlineLarge),
                const SizedBox(height: AppSpacing.sm),
              ],
              Text(
                'interests_subtitle'.tr,
                style: text.bodyMedium?.copyWith(color: AppColors.textSecondary),
              ),
              const SizedBox(height: AppSpacing.xl),
              Expanded(
                child: Obx(() {
                  final selectedIds = controller.selected.toSet();
                  return GridView.builder(
                    itemCount: Interest.all.length,
                    gridDelegate:
                    const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      mainAxisSpacing: AppSpacing.md,
                      crossAxisSpacing: AppSpacing.md,
                      childAspectRatio: 1.3,
                    ),
                    itemBuilder: (_, i) {
                      final interest = Interest.all[i];
                      return InterestCard(
                        interest: interest,
                        selected: selectedIds.contains(interest.id),
                        onTap: () => controller.toggle(interest.id),
                      );
                    },
                  );
                }),
              ),
              const SizedBox(height: AppSpacing.md),
              Obx(
                    () => Column(
                  children: [
                    Center(
                      child: Text(
                        controller.selected.isEmpty
                            ? 'interests_pick_one'.tr
                            : 'interests_selected'.trParams({
                          'n': '${controller.selected.length}',
                        }),
                        style: text.bodySmall,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    ElevatedButton(
                      onPressed: controller.canContinue
                          ? controller.submit
                          : null,
                      child: controller.isSaving.value
                          ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onPrimary,
                        ),
                      )
                          : Text(
                        (controller.fromSettings ? 'save' : 'continue').tr,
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
  }
}

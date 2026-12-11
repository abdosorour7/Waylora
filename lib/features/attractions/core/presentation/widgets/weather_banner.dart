import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

class WeatherBanner extends StatelessWidget {
  final int temperatureCelsius;
  final VoidCallback onTap;

  const WeatherBanner({
    super.key,
    this.temperatureCelsius = 38,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AttractionsColors.accentContainer,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AttractionsColors.accent.withValues(alpha: 0.3),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AttractionsColors.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.wb_sunny_outlined,
                  color: AttractionsColors.accent,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'home_weather_today'.trParams({'temp': '$temperatureCelsius'}),
                      style: AttractionsTextStyles.titleSm.copyWith(
                        color: AttractionsColors.onAccentContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'home_weather_try_indoor'.tr,
                      style: AttractionsTextStyles.bodySm.copyWith(
                        color: AttractionsColors.onAccentContainer.withValues(
                          alpha: 0.9,
                        ),
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.chevron_right_rounded,
                color: AttractionsColors.onAccentContainer,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

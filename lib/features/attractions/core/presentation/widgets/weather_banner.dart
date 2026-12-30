import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/attractions/core/data/datascources/weather_remote_datasource.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

class WeatherBanner extends StatelessWidget {
  final WeatherInfo? weather;
  final VoidCallback onTap;

  const WeatherBanner({
    super.key,
    required this.weather,
    required this.onTap,
  });

  IconData _resolveIcon() {
    final w = weather;
    if (w == null) return Icons.wb_sunny_outlined;
    if (w.isRainy) return Icons.umbrella_outlined;
    if (w.weatherCode >= 1 && w.weatherCode <= 3) {
      return Icons.cloud_outlined;
    }
    return w.isDay ? Icons.wb_sunny_outlined : Icons.nights_stay_outlined;
  }

  String _resolveTitle() {
    final w = weather;
    if (w == null) return 'home_weather_checking'.tr;
    return 'home_weather_now'.trParams({'temp': '${w.temperatureCelsius}'});
  }

  String _resolveSubtitle() {
    final w = weather;
    if (w == null) return 'home_weather_tap_indoor'.tr;
    if (w.isHot) return 'home_weather_try_indoor'.tr;
    if (w.isRainy) return 'home_weather_rainy'.tr;
    return 'home_weather_great'.tr;
  }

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
                child: Icon(
                  _resolveIcon(),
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
                      _resolveTitle(),
                      style: AttractionsTextStyles.titleSm.copyWith(
                        color: AttractionsColors.onAccentContainer,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _resolveSubtitle(),
                      style: AttractionsTextStyles.bodySm.copyWith(
                        color: AttractionsColors.onAccentContainer.withValues(
                          alpha: 0.9,
                        ),
                      ),
                      maxLines: 2,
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
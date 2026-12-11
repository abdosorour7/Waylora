import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';

class AppPrefs extends GetxService {
  static const _boxName = 'app_prefs';
  static const _kLanguage = 'language_code';
  static const _kOnboardingDone = 'onboarding_done';
  static const _kInterestsDone = 'interests_done';
  static const _kInterests = 'interests';
  static const _kNearbyAlerts = 'nearby_alerts_enabled';

  late final Box _box;
  Future<AppPrefs> init() async {
    _box = await Hive.openBox(_boxName);
    return this;
  }

  String? get languageCode => _box.get(_kLanguage) as String?;
  bool get hasChosenLanguage => languageCode != null;
  Future<void> setLanguageCode(String code) => _box.put(_kLanguage, code);

  bool get onboardingDone => _box.get(_kOnboardingDone, defaultValue: false);
  Future<void> setOnboardingDone() => _box.put(_kOnboardingDone, true);

  bool get interestsDone => _box.get(_kInterestsDone, defaultValue: false);
  Future<void> setInterestsDone() => _box.put(_kInterestsDone, true);

  // Interests (ids such as 'History', 'Food' they match the Home categories)
  List<String> get interests =>
      List<String>.from((_box.get(_kInterests) as List?) ?? const []);
  Future<void> setInterests(Iterable<String> ids) =>
      _box.put(_kInterests, ids.toList());

  // Nearby-attraction notifications (Member 5 reads this before notifying)
  bool get nearbyAlertsEnabled =>
      _box.get(_kNearbyAlerts, defaultValue: true);
  Future<void> setNearbyAlertsEnabled(bool value) =>
      _box.put(_kNearbyAlerts, value);
}
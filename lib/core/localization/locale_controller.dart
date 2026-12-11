import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/theme/app_theme.dart';

import '../../services/app_prefs.dart';

class LocaleController extends GetxController {
  LocaleController(this._prefs);

  final AppPrefs _prefs;

  static const supportedLocales = [Locale('en', 'US'), Locale('ar', 'EG')];
  static const fallbackLocale = Locale('en', 'US');

  late final Rx<Locale> locale = initialLocale().obs;

  bool get isArabic => locale.value.languageCode == 'ar';

  Locale initialLocale() {
    final code =
        _prefs.languageCode ?? ui.PlatformDispatcher.instance.locale.languageCode;
    return _localeFor(code);
  }

  Locale _localeFor(String code) => supportedLocales.firstWhere(
        (l) => l.languageCode == code,
    orElse: () => fallbackLocale,
  );

  Future<void> setLanguage(String code) async {
    final next = _localeFor(code);
    locale.value = next;
    Get.updateLocale(next);
    Get.changeTheme(AppTheme.forLocale(next));
    await _prefs.setLanguageCode(next.languageCode);
  }
}

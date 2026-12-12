import 'package:get/get.dart';
import 'package:waylora/core/localization/translations/auth_translations.dart';
import 'package:waylora/core/localization/translations/details_translations.dart';
import 'package:waylora/core/localization/translations/home_translations.dart';
import 'package:waylora/core/localization/translations/list_map_translations.dart';
import 'package:waylora/core/localization/translations/ai_chat_translations.dart';
import 'package:waylora/core/localization/translations/profile_translations.dart';


class AppTranslations extends Translations {
  @override
  Map<String, Map<String, String>> get keys => {
    'en_US': {..._en, ...authEn, ...homeEn, ...detailsEn, ...listMapEn, ...profileEn, ...aiChatEn},
    'ar_EG': {..._ar, ...authAr, ...homeAr, ...detailsAr, ...listMapAr, ...profileAr, ...aiChatAr},
  };

  static const _en = <String, String>{
    // Common
    'continue': 'Continue',
    'next': 'Next',
    'skip': 'Skip',
    'cancel': 'Cancel',
    'save': 'Save',
    'get_started': 'Get Started',

    // Language
    'language_title': 'Choose your language',
    'language_subtitle': 'You can change this anytime from Settings.',
    'language_en': 'English',
    'language_ar': 'العربية',
    'language_en_hint': 'English',
    'language_ar_hint': 'Arabic',

    // Onboarding
    'onb_tag_1': 'EXPLORE',
    'onb_title_1': 'Discover hidden gems & iconic sights',
    'onb_body_1':
    'Browse curated attractions, places, and local spots tailored to your pace and the places you love.',
    'onb_tag_2': 'AI GUIDE',
    'onb_title_2': 'Your personal AI tour guide',
    'onb_body_2':
    'Ask anything about a landmark and get stories, tips, and history in your language, instantly.',
    'onb_tag_3': 'NEARBY',
    'onb_title_3': 'Never miss what is around you',
    'onb_body_3':
    'Get a gentle alert when you are close to an attraction, and keep a visit list of the places you want to see.',

    // Interests
    'interests_title': 'What do you love?',
    'interests_subtitle':
    'Pick a few interests so Waylora can personalize your daily recommendations.',
    'interests_selected': '@n selected',
    'interests_pick_one': 'Pick at least one to continue',
    'interest_History': 'History',
    'interest_Food': 'Food',
    'interest_Nature': 'Nature',
    'interest_Photography': 'Photography',
    'interest_Museums': 'Museums',
    'interest_Religious Sites': 'Religious Sites',
    'interest_Adventure': 'Adventure',
    'interest_Shopping': 'Shopping',
    'interests_saved': 'Interests updated',

    // Settings
    'settings_title': 'Settings',
    'settings_preferences': 'Preferences',
    'settings_language': 'Language',
    'settings_interests': 'My interests',
    'settings_interests_count': '@n selected',
    'settings_notifications': 'Notifications',
    'settings_nearby_alerts': 'Nearby attraction alerts',
    'settings_nearby_alerts_desc':
    'Get notified when you are close to an attraction.',
    'settings_about': 'About',
    'settings_version': 'Version',
    'settings_logout': 'Log out',
    'settings_logout_confirm_title': 'Log out?',
    'settings_logout_confirm_body':
    'You will need to sign in again to see your account data.',
  };

  static const _ar = <String, String>{
    // Common
    'continue': 'متابعة',
    'next': 'التالي',
    'skip': 'تخطي',
    'cancel': 'إلغاء',
    'save': 'حفظ',
    'get_started': 'ابدأ الآن',

    // Language
    'language_title': 'اختر لغتك',
    'language_subtitle': 'تقدر تغيّرها في أي وقت من الإعدادات.',
    'language_en': 'English',
    'language_ar': 'العربية',
    'language_en_hint': 'الإنجليزية',
    'language_ar_hint': 'العربية',

    // Onboarding
    'onb_tag_1': 'استكشف',
    'onb_title_1': 'اكتشف الأماكن المخفية والمعالم الشهيرة',
    'onb_body_1':
    'تصفح معالم وأماكن مختارة بعناية تناسب اهتماماتك وإيقاعك في السفر.',
    'onb_tag_2': 'مرشد ذكي',
    'onb_title_2': 'مرشدك السياحي بالذكاء الاصطناعي',
    'onb_body_2':
    'اسأل عن أي معلم واحصل فورا على القصص والنصائح والتاريخ بلغتك.',
    'onb_tag_3': 'بالقرب منك',
    'onb_title_3': 'ما يفوتك أي مكان حواليك',
    'onb_body_3':
    'هيجيلك تنبيه لطيف لما تقرب من أي معلم، وتقدر تحتفظ بقائمة زيارات للأماكن اللي عايز تشوفها.',

    // Interests
    'interests_title': 'إيه اللي بتحبه؟',
    'interests_subtitle':
    'اختر بعض الاهتمامات عشان يقدر Waylora يخصص لك الترشيحات اليومية.',
    'interests_selected': 'تم اختيار @n',
    'interests_pick_one': 'اختر اهتماما واحدا على الأقل للمتابعة',
    'interest_History': 'التاريخ',
    'interest_Food': 'الطعام',
    'interest_Nature': 'الطبيعة',
    'interest_Photography': 'التصوير',
    'interest_Museums': 'المتاحف',
    'interest_Religious Sites': 'المعالم الدينية',
    'interest_Adventure': 'المغامرة',
    'interest_Shopping': 'التسوق',
    'interests_saved': 'تم تحديث الاهتمامات',

    // Settings
    'settings_title': 'الإعدادات',
    'settings_preferences': 'التفضيلات',
    'settings_language': 'اللغة',
    'settings_interests': 'اهتماماتي',
    'settings_interests_count': 'تم اختيار @n',
    'settings_notifications': 'الإشعارات',
    'settings_nearby_alerts': 'تنبيهات المعالم القريبة',
    'settings_nearby_alerts_desc': 'هيجيلك إشعار لما تقرب من أي معلم.',
    'settings_about': 'عن التطبيق',
    'settings_version': 'الإصدار',
    'settings_logout': 'تسجيل الخروج',
    'settings_logout_confirm_title': 'تسجيل الخروج؟',
    'settings_logout_confirm_body':
    'هتحتاج تسجل الدخول تاني عشان تشوف بيانات حسابك.',
  };
}

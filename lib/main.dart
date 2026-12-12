import 'package:waylora/core/navigation/main_tabs.dart';
import 'dart:async';

import 'package:waylora/services/app_prefs.dart';
import 'package:waylora/services/network_service.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/map/data/repositories/spatial_repository.dart';
import 'package:waylora/features/map/presentation/map_routes.dart';
import 'package:waylora/dev/firestore_emulator.dart';
import 'package:waylora/features/attraction_details/presentation/attraction_details_routes.dart';
import 'package:waylora/features/visit_list/presentation/bindings/visit_list_binding.dart';
import 'package:waylora/features/visit_list/presentation/visit_list_routes.dart';
import 'package:waylora/features/attractions/core/presentation/bindings/attractions_binding.dart';
import 'package:waylora/features/attractions/core/presentation/screens/home_screen.dart';
import 'package:waylora/features/profile/profile_routes.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:app_links/app_links.dart';
import 'package:waylora/screens/auth/login_screen.dart';
import 'core/localization/app_translations.dart';
import 'core/localization/locale_controller.dart';
import 'features/ai_chat/presentation/ai_chat_routes.dart';
import 'features/ai_chat/presentation/bindings/ai_chat_binding.dart';
import 'features/attractions/core/presentation/widgets/waylora_bottom_nav.dart';
import 'features/onboarding/presentation/onboarding_routes.dart';
import 'features/settings/presentation/settings_routes.dart';
import 'theme/app_theme.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

final AppLinks _appLinks = AppLinks();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  debugPrint('========== START MAIN ==========');

  try {
    debugPrint('STEP 1: Firebase initialization');
    await Firebase.initializeApp();
    debugPrint('STEP 1 DONE');

    debugPrint('STEP 2: Firestore emulator');
    connectToFirestoreEmulatorIfEnabled();
    debugPrint('STEP 2 DONE');

    debugPrint('STEP 3: Hive initialization');
    await Hive.initFlutter();
    debugPrint('STEP 3 DONE');

    debugPrint('STEP 4: Hive adapter');

    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(AttractionModelAdapter());
    }

    debugPrint('STEP 4 DONE');

    debugPrint('STEP 5: SpatialRepository initialization');

    final spatialRepository = SpatialRepository();
    await spatialRepository.init();

    debugPrint('STEP 5 DONE');

    Get.put<SpatialRepository>(
      spatialRepository,
      permanent: true,
    );

    debugPrint('STEP 6: AppPrefs initialization');

    final prefs = await Get.putAsync<AppPrefs>(
          () => AppPrefs().init(),
      permanent: true,
    );

    debugPrint('STEP 6 DONE');

    debugPrint('STEP 7: LocaleController');

    Get.put<LocaleController>(
      LocaleController(prefs),
      permanent: true,
    );

    debugPrint('STEP 7 DONE');

    debugPrint('STEP 8: NetworkService');

    Get.put(NetworkService(), permanent: true);

    debugPrint('STEP 8 DONE');

    debugPrint('STEP 9: RUN APP');

    runApp(const MyApp());

    debugPrint('RUN APP CALLED');

  } catch (e, stackTrace) {
    debugPrint('INITIALIZATION ERROR: $e');
    debugPrint('$stackTrace');
  }
}


class MyApp extends StatefulWidget {
  const MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  StreamSubscription<Uri>? _linkSubscription;
  bool _resetDialogShown = false;

  @override
  void initState() {
    super.initState();

    // Listen for links while the app is running
    _linkSubscription = _appLinks.uriLinkStream.listen(_handleIncomingLink);

    // Check if the app was opened through a link
    _handleInitialLink();
  }

  Future<void> _handleInitialLink() async {
    final initialUri = await _appLinks.getInitialLink();

    if (initialUri != null) {
      _handleIncomingLink(initialUri);
    }
  }

  void _handleIncomingLink(Uri uri) {
    Uri? destinationUri;

    // Firebase intermediate link
    if (uri.host == 'waylora-4a845.firebaseapp.com' &&
        uri.path == '/__/auth/links') {
      final nestedLink = uri.queryParameters['link'];

      if (nestedLink == null) return;

      destinationUri = Uri.tryParse(nestedLink);
    } else {
      destinationUri = uri;
    }

    // Check the final destination
    if (destinationUri == null ||
        destinationUri.host != 'waylora-4a845.web.app' ||
        !destinationUri.path.startsWith('/reset-success')) {
      return;
    }

    if (_resetDialogShown) return;
    _resetDialogShown = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;

      Get.offAllNamed('/login');

      Future.delayed(const Duration(milliseconds: 500), () {
        if (!mounted) return;

        Get.snackbar(
          'auth_password_updated_title'.tr,
          'auth_password_updated_msg'.tr,
          snackPosition: SnackPosition.TOP,
          backgroundColor: AppColors.success,
          colorText: Colors.white,
          duration: const Duration(seconds: 4),
          margin: const EdgeInsets.all(16),
          borderRadius: 12,
        );
      });
    });
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Waylora',
      // Arabic needs its own font (Cairo), so the theme follows the saved locale.
      theme: AppTheme.forLocale(Get.find<LocaleController>().locale.value),
      themeMode: ThemeMode.light,
      translations: AppTranslations(),
      locale: Get.find<LocaleController>().locale.value,
      fallbackLocale: LocaleController.fallbackLocale,
      supportedLocales: LocaleController.supportedLocales,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      initialRoute: OnboardingRoutes.initialRoute,
      initialBinding: BindingsBuilder(() {
        VisitListBinding().dependencies();
        AiChatBinding().dependencies();
      }),
      getPages: [
        GetPage(name: '/login', page: () => LoginScreen()),
        ...OnboardingRoutes.pages,
        ...SettingsRoutes.pages,
        GetPage(
          name: '/home',
          page: () => const HomeScreen(
            onAttractionTap: AttractionDetailsRoutes.open,
            onNavTap: _onHomeNavTap,
            onProfileTap: ProfileRoutes.open,
            onAssistantTap: AiChatRoutes.open,
          ),
          binding: AttractionsBinding(),
        ),
        ...AttractionDetailsRoutes.pages,
        ...VisitListRoutes.pages,
        ...MapRoutes.pages,
        ...ProfileRoutes.pages,
        ...AiChatRoutes.pages,
      ],
    );
  }
}

/// Bottom-nav taps on Home.
void _onHomeNavTap(int index) =>
    MainTabs.go(index, from: WayloraBottomNav.homeIndex);

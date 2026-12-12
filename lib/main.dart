import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:get/get.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:waylora/core/navigation/main_tabs.dart';
import 'package:waylora/dev/firestore_emulator.dart';
import 'package:waylora/features/attraction_details/presentation/attraction_details_routes.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';
import 'package:waylora/features/attractions/core/presentation/bindings/attractions_binding.dart';
import 'package:waylora/features/attractions/core/presentation/screens/home_screen.dart';
import 'package:waylora/features/attractions/core/presentation/widgets/waylora_bottom_nav.dart';
import 'package:waylora/features/map/data/repositories/spatial_repository.dart';
import 'package:waylora/features/map/data/services/geofence_service.dart';
import 'package:waylora/features/map/data/services/location_service.dart';
import 'package:waylora/features/map/data/services/proximity_notification_service.dart';
import 'package:waylora/features/map/presentation/map_routes.dart';
import 'package:waylora/features/profile/profile_routes.dart';
import 'package:waylora/features/visit_list/presentation/bindings/visit_list_binding.dart';
import 'package:waylora/features/visit_list/presentation/visit_list_routes.dart';
import 'package:waylora/screens/auth/login_screen.dart';
import 'package:waylora/services/app_prefs.dart';
import 'package:waylora/services/network_service.dart';

import 'core/localization/app_translations.dart';
import 'core/localization/locale_controller.dart';
import 'features/ai_chat/presentation/ai_chat_routes.dart';
import 'features/ai_chat/presentation/bindings/ai_chat_binding.dart';
import 'features/onboarding/presentation/onboarding_routes.dart';
import 'features/settings/presentation/settings_routes.dart';
import 'theme/app_theme.dart';

final AppLinks _appLinks = AppLinks();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp();
    connectToFirestoreEmulatorIfEnabled();

    await Hive.initFlutter();
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(AttractionModelAdapter());
    }

    final spatialRepository = SpatialRepository();
    await spatialRepository.init();
    Get.put<SpatialRepository>(spatialRepository, permanent: true);

    await ProximityNotificationService.initializeChannels();

    final locationService = Get.put<LocationService>(
      LocationService(),
      permanent: true,
    );

    Get.put<ProximityNotificationService>(
      ProximityNotificationService(
        spatialRepository: spatialRepository,
        locationService: locationService,
      ),
      permanent: true,
    );

    final geofenceService = WayloraGeofenceService(
      spatialRepository: spatialRepository,
    );
    await geofenceService.init();
    Get.put<WayloraGeofenceService>(geofenceService, permanent: true);

    final prefs = await Get.putAsync<AppPrefs>(
          () => AppPrefs().init(),
      permanent: true,
    );

    Get.put<LocaleController>(
      LocaleController(prefs),
      permanent: true,
    );

    Get.put(NetworkService(), permanent: true);

    runApp(const MyApp());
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

    // Start proximity monitoring after the first frame so Android's Activity
    // window is ready for runtime permission dialogs on a fresh boot/wipe.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrapProximityMonitoring();
    });

    // Listen for links while the app is running
    _linkSubscription = _appLinks.uriLinkStream.listen(_handleIncomingLink);

    // Check if the app was opened through a link
    _handleInitialLink();
  }

  Future<void> _bootstrapProximityMonitoring() async {
    if (!Get.isRegistered<ProximityNotificationService>()) return;
    await Get.find<ProximityNotificationService>().startForegroundMonitoring();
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
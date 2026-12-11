import 'dart:async';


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
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:app_links/app_links.dart';
import 'package:waylora/screens/auth/login_screen.dart';
import 'package:waylora/services/app_prefs.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'core/localization/app_translations.dart';
import 'core/localization/locale_controller.dart';
import 'features/onboarding/presentation/onboarding_routes.dart';
import 'features/settings/presentation/settings_routes.dart';
import 'theme/app_theme.dart';

final AppLinks _appLinks = AppLinks();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  connectToFirestoreEmulatorIfEnabled();

  await Hive.initFlutter();
  if (!Hive.isAdapterRegistered(0)) {
    Hive.registerAdapter(AttractionModelAdapter());
  }
  final spatialRepository = SpatialRepository();
  await spatialRepository.init();
  Get.put<SpatialRepository>(spatialRepository, permanent: true);

  final prefs = await Get.putAsync<AppPrefs>(
        () => AppPrefs().init(),
    permanent: true,
  );
  Get.put<LocaleController>(LocaleController(prefs), permanent: true);

  runApp(const MyApp());
}

String _initialRoute() {
  final prefs = Get.find<AppPrefs>();
  if (!prefs.hasChosenLanguage) return OnboardingRoutes.language;
  if (!prefs.onboardingDone) return OnboardingRoutes.onboarding;
  if (!prefs.interestsDone) return OnboardingRoutes.interests;
  return '/login';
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

      Get.offAll(() => LoginScreen());

      Future.delayed(const Duration(milliseconds: 500), () {
        if (!mounted) return;

        Get.snackbar(
          'Password Updated Successfully!',
          'You can now log in using your new password.',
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
      theme: AppTheme.lightTheme,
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
      //home: LoginScreen(),
      initialRoute: _initialRoute(),
      initialBinding: VisitListBinding(),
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
      ],
    );
  }
}

/// Bottom-nav taps on Home. Other tabs get wired as their screens land.
void _onHomeNavTap(int index) {
  const mapTab = 1;
  const myListTab = 2;
  if (index == mapTab) MapRoutes.open();
  if (index == myListTab) VisitListRoutes.open();
}

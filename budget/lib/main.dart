import 'dart:io';
import 'package:window_manager/legacy.dart';
import 'package:budget/widgets/windowsWindowFrame.dart';
import 'package:budget/functions.dart';
import 'package:budget/pages/accountsPage.dart';
import 'package:budget/pages/autoTransactionsPageEmail.dart';
import 'package:budget/struct/currencyFunctions.dart';
import 'package:budget/struct/iconObjects.dart';
import 'package:budget/struct/keyboardIntents.dart';
import 'package:budget/struct/logging.dart';
import 'package:budget/widgets/fadeIn.dart';
import 'package:budget/struct/languageMap.dart';
import 'package:budget/struct/initializeBiometrics.dart';
import 'package:budget/widgets/util/appLinks.dart';
import 'package:budget/widgets/util/onAppResume.dart';
import 'package:budget/widgets/util/watchForDayChange.dart';
import 'package:budget/widgets/watchAllWallets.dart';
import 'package:budget/database/tables.dart';
import 'package:budget/struct/databaseGlobal.dart';
import 'package:budget/struct/settings.dart';
import 'package:budget/struct/pocketbaseService.dart';
import 'package:budget/struct/notificationsGlobal.dart';
import 'package:budget/widgets/navigationSidebar.dart';
import 'package:budget/widgets/globalLoadingProgress.dart';
import 'package:budget/struct/scrollBehaviorOverride.dart';
import 'package:budget/widgets/globalSnackbar.dart';
import 'package:budget/struct/initializeNotifications.dart';
import 'package:budget/widgets/navigationFramework.dart';
import 'package:budget/widgets/restartApp.dart';
import 'package:budget/struct/customDelayedCurve.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:budget/colors.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:easy_localization/easy_localization.dart';

// Requires hot restart when changed
bool enableDevicePreview = false && kDebugMode;
bool allowDebugFlags = true || kIsWeb;
bool allowDangerousDebugFlags = kDebugMode;

void main() async {
  captureLogs(() async {
    WidgetsFlutterBinding.ensureInitialized();
    await EasyLocalization.ensureInitialized();
    sharedPreferences = await SharedPreferences.getInstance();
    database = await constructDb('db');
    if (sharedPreferences.getBool("has_reset_upcoming_v1") != true) {
      await database.resetAllUpcomingTransactionsToDefault();
      await sharedPreferences.setBool("has_reset_upcoming_v1", true);
    }
    notificationPayload = await initializeNotifications();
    entireAppLoaded = false;
    await loadCurrencyJSON();
    await loadLanguageNamesJSON();
    await initializeSettings();
    await pocketBaseService.init();
    tz.initializeTimeZones();
    try {
      final String? locationName = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(locationName ?? "America/New_York"));
    } catch (e) {
      print("Could not determine local timezone: $e");
    }

    if (!kIsWeb && (Platform.isWindows || Platform.isLinux)) {
      await windowManager.ensureInitialized();
      WindowOptions windowOptions = WindowOptions(
        size: const Size(1280, 780),
        minimumSize: const Size(800, 600),
        center: true,
        skipTaskbar: false,
        titleBarStyle: TitleBarStyle.hidden,
      );
      windowManager.waitUntilReadyToShow(windowOptions, () async {
        await windowManager.setPreventClose(true);
        await windowManager.show();
        await windowManager.focus();
      });
    }


    iconObjects.sort((a, b) => (a.mostLikelyCategoryName ?? a.icon)
        .compareTo((b.mostLikelyCategoryName ?? b.icon)));
    setHighRefreshRate();
    runApp(
      InitializeLocalizations(
        child: RestartApp(
          child: InitializeApp(key: appStateKey),
        ),
      ),
    );
  });
}

GlobalKey<_InitializeAppState> appStateKey = GlobalKey();
GlobalKey<PageNavigationFrameworkState> pageNavigationFrameworkKey =
    GlobalKey();

class InitializeApp extends StatefulWidget {
  InitializeApp({Key? key}) : super(key: key);

  @override
  State<InitializeApp> createState() => _InitializeAppState();
}

class _InitializeAppState extends State<InitializeApp> {
  @override
  void initState() {
    super.initState();
  }

  void refreshAppState() {
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return App(key: ValueKey("Main App"));
  }
}

class App extends StatelessWidget {
  const App({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    print("Rebuilt Material App");
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      showPerformanceOverlay: kProfileMode,
      localizationsDelegates: context.localizationDelegates,
      supportedLocales: context.supportedLocales,
      locale: context.locale,
      shortcuts: shortcuts,
      actions: keyboardIntents,
      themeAnimationDuration: Duration(milliseconds: 400),
      themeAnimationCurve: CustomDelayedCurve(),
      key: ValueKey('CashonAppMain'),
      title: 'Cashon',
      theme: getLightTheme(),
      darkTheme: getDarkTheme(),
      scrollBehavior: ScrollBehaviorOverride(),
      themeMode: getSettingConstants(appStateSettings)["theme"],
      home: HandleWillPopScope(
        child: Builder(
          builder: (context) {
            final bool isDesktopOrWebShell =
                kIsWeb || Platform.isWindows || Platform.isLinux;
            final theme = Theme.of(context);
            final bool isDark = theme.brightness == Brightness.dark;
            final Color outerBgColor = isDark
                ? const Color(0xFF0F1115)
                : const Color(0xFFE8EBF0);
            final Color borderColor = isDark
                ? Colors.white.withOpacity(0.08)
                : Colors.black.withOpacity(0.06);

            final Widget bodyContent = Stack(
              children: [
                InitialPageRouteNavigator(),
                GlobalSnackbar(key: snackbarKey),
              ],
            );

            final Widget separatedBody = isDesktopOrWebShell
                ? Padding(
                    padding: EdgeInsets.only(
                      right: 10,
                      bottom: 10,
                      top: kIsWeb ? 10 : 0,
                      left: getWidthNavigationSidebar(context) > 0 ? 0 : 10,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        color: theme.canvasColor,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: borderColor, width: 1.0),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: RepaintBoundary(child: bodyContent),
                    ),
                  )
                : bodyContent;

            return ColoredBox(
              color: isDesktopOrWebShell ? outerBgColor : Colors.transparent,
              child: Stack(
                children: [
                  Row(
                    children: [
                      ListenableBuilder(
                        listenable: pocketBaseService,
                        builder: (context, _) =>
                            NavigationSidebar(key: sidebarStateKey),
                      ),
                      Expanded(child: separatedBody),
                    ],
                  ),
                  EnableSignInWithGoogleFlyIn(),
                  GlobalLoadingIndeterminate(key: loadingIndeterminateKey),
                  GlobalLoadingProgress(key: loadingProgressKey),
                ],
              ),
            );
          },
        ),
      ),
      builder: (context, child) {
        if (kReleaseMode) {
          ErrorWidget.builder = (FlutterErrorDetails errorDetails) {
            return Container(color: Colors.transparent);
          };
        }

        Widget mainWidget = OnAppResume(
          updateGlobalAppLifecycleState: true,
          onAppResume: () async {
            await setHighRefreshRate();
            if (pocketBaseService.isLoggedIn) {
              await pocketBaseService.refreshToken();
            }
          },
          child: InitializeBiometrics(
            child: InitializeNotificationService(
              child: InitializeAppLinks(
                child: WatchForDayChange(
                  child: WatchSelectedWalletPk(
                    child: WatchAllWallets(
                      child: child ?? SizedBox.shrink(),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        if (kIsWeb) {
          return FadeIn(
              duration: Duration(milliseconds: 1000), child: mainWidget);
        } else if (Platform.isWindows || Platform.isLinux) {
          return WindowsWindowFrame(child: mainWidget);
        } else {
          return mainWidget;
        }
      },
      // ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:frontend/providers/theme_provider.dart';
import 'package:frontend/services/walkthrough_service.dart';
import 'package:provider/provider.dart';
import 'package:camera/camera.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'themes/themes.dart';
import 'providers/auth_provider.dart';
import 'providers/socket_provider.dart';
import 'providers/inspection_history_provider.dart';
import 'providers/vehicle_provider.dart';
import 'providers/inspection_provider.dart';
import 'package:showcaseview/showcaseview.dart';
import 'screens/splash_screen.dart';

late final List<CameraDescription> cameras;
late final SharedPreferences sharedPreferences;

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  sharedPreferences = await SharedPreferences.getInstance();
  cameras = await availableCameras();
  await WalkthroughService.init();

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(
          create: (context) =>
              SocketProvider(authProvider: context.read<AuthProvider>()),
        ),
        ChangeNotifierProvider(
          create: (context) => InspectionHistoryProvider(
            authProvider: context.read<AuthProvider>(),
            socketProvider: context.read<SocketProvider>(),
          ),
        ),
        ChangeNotifierProvider(create: (_) => VehicleProvider()),
        ChangeNotifierProvider(
          create: (context) =>
              InspectionProvider(authProvider: context.read<AuthProvider>()),
        ),
      ],
      child: const RootApp(),
    ),
  );
}

class RootApp extends StatelessWidget {
  const RootApp({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = context.watch<ThemeProvider>();

    return MaterialApp(
      title: 'DriveCheck',
      navigatorKey: navigatorKey,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode:
          themeProvider.isDarkMode ? ThemeMode.dark : ThemeMode.light,
      debugShowCheckedModeBanner: false,
      home: const SplashScreen(),
    );
  }
}

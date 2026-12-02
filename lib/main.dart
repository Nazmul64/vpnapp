import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'core/theme/app_theme.dart';
import 'core/constants/app_colors.dart';
import 'core/constants/app_constants.dart';
import 'providers/vpn_provider.dart';
import 'providers/config_provider.dart';
import 'providers/settings_provider.dart';
import 'screens/tunnel/xj_home_screen.dart';
import 'services/vpn_ad_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Catch any synchronous or async Flutter framework errors cleanly instead of crashing
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('FlutterError: ${details.exceptionAsString()}');
  };

  // Set system UI overlay style matching screenshot (Green header & navigation)
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: AppColors.headerGreen,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.bottomBarGreen,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  runZonedGuarded(
    () {
      runApp(const MkTunnelApp());
      // Initialize Google Mobile Ads non-blocking after first frame renders
      Future.delayed(const Duration(milliseconds: 600), () {
        VpnAdService.ensureInitialized();
      });
    },
    (error, stack) {
      debugPrint('Uncaught zone error: $error');
    },
  );
}

class MkTunnelApp extends StatelessWidget {
  const MkTunnelApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => VpnProvider()),
        ChangeNotifierProvider(create: (_) => ConfigProvider()),
        ChangeNotifierProvider(create: (_) => SettingsProvider()),
      ],
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,
        theme: AppTheme.lightTheme,
        home: const MkMainScreen(),
      ),
    );
  }
}

/// Backward compatibility alias
typedef XjTunnelApp = MkTunnelApp;

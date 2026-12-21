import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (!kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS)) {
    MobileAds.instance.initialize().then((_) {}, onError: (_) {});
  }
  runApp(const WhereAmIApp());
}

class WhereAmIApp extends StatelessWidget {
  final Widget? homeOverride;

  const WhereAmIApp({super.key, this.homeOverride});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Where Am I?',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: homeOverride ??
          const SplashScreen(
            nextScreen: HomeScreen(),
          ),
    );
  }
}

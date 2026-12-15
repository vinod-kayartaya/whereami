import 'package:material_ui/material_ui.dart';
import 'screens/home_screen.dart';
import 'screens/splash_screen.dart';
import 'theme/app_theme.dart';

void main() {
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

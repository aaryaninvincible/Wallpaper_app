import 'package:go_router/go_router.dart';
import '../../features/wallpaper/domain/models/wallpaper_model.dart';
import '../../features/wallpaper/presentation/screens/splash_screen.dart';
import '../../features/wallpaper/presentation/screens/onboarding_screen.dart';
import '../../features/wallpaper/presentation/screens/home_screen.dart';
import '../../features/wallpaper/presentation/screens/detail_screen.dart';
import '../../features/wallpaper/presentation/screens/editor_screen.dart';
import '../../features/wallpaper/presentation/screens/settings_screen.dart';

class AppRoutes {
  static final router = GoRouter(
    initialLocation: '/',
    routes: [
      GoRoute(
        path: '/',
        builder: (context, state) => const SplashScreen(),
      ),
      GoRoute(
        path: '/onboarding',
        builder: (context, state) => const OnboardingScreen(),
      ),
      GoRoute(
        path: '/home',
        builder: (context, state) => const HomeScreen(),
      ),
      GoRoute(
        path: '/detail',
        builder: (context, state) {
          if (state.extra is Map<String, dynamic>) {
            final args = state.extra as Map<String, dynamic>;
            final wallpapers = args['wallpapers'] as List<WallpaperModel>;
            final initialIndex = args['initialIndex'] as int;
            return DetailScreen(wallpapers: wallpapers, initialIndex: initialIndex);
          } else {
            final wallpaper = state.extra as WallpaperModel;
            return DetailScreen(wallpapers: [wallpaper], initialIndex: 0);
          }
        },
      ),
      GoRoute(
        path: '/editor',
        builder: (context, state) {
          final wallpaper = state.extra as WallpaperModel;
          return EditorScreen(wallpaper: wallpaper);
        },
      ),
      GoRoute(
        path: '/settings',
        builder: (context, state) => const SettingsScreen(),
      ),
    ],
  );
}

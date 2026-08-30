import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/storage/local_storage_manager.dart';
import 'core/themes/app_theme.dart';
import 'core/routes/app_routes.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Initialize LocalStorageManager (Hive)
  final storage = LocalStorageManager();
  await storage.init();

  runApp(
    const ProviderScope(
      child: LiveWallXApp(),
    ),
  );
}

class LiveWallXApp extends StatelessWidget {
  const LiveWallXApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'LiveWall X',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.darkTheme,
      routerConfig: AppRoutes.router,
    );
  }
}

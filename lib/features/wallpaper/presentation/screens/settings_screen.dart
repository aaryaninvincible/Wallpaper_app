import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../common/widgets/glass_card.dart';
import '../../../../common/widgets/glass_button.dart';
import '../../../../core/themes/app_theme.dart';
import '../providers/wallpaper_providers.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final downloads = ref.watch(downloadsProvider);
    final favorites = ref.watch(favoritesProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text("SETTINGS"),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Branding Header
            Center(
              child: Column(
                children: [
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppTheme.accentRed, width: 2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      "LW X",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    "LiveWall X Premium",
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    "Version 1.0.0 (Release Build)",
                    style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 12),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Section: App Settings
            const Text(
              "Preferences",
              style: TextStyle(color: AppTheme.accentRed, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5),
            ),
            const SizedBox(height: 10),
            
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  SwitchListTile(
                    title: const Text("AMOLED Pure Black Theme", style: TextStyle(color: Colors.white)),
                    value: true,
                    activeColor: AppTheme.accentRed,
                    onChanged: (val) {
                      // Already pure black
                    },
                  ),
                  const Divider(color: Colors.white10, height: 1),
                  SwitchListTile(
                    title: const Text("Reduce Motion & Physics", style: TextStyle(color: Colors.white)),
                    subtitle: const Text("Disables heavy particles to save battery", style: TextStyle(color: Colors.white30, fontSize: 12)),
                    value: false,
                    activeColor: AppTheme.accentRed,
                    onChanged: (val) {
                      // Toggle energy features
                    },
                  ),
                  const Divider(color: Colors.white10, height: 1),
                  ListTile(
                    title: const Text("Engine Provider", style: TextStyle(color: Colors.white)),
                    trailing: Text(
                      ref.read(apiProvider.notifier).displayName,
                      style: const TextStyle(color: AppTheme.accentRed, fontWeight: FontWeight.bold),
                    ),
                    onTap: () {
                      final current = ref.read(apiProvider);
                      final next = current == 'wallhaven' ? 'pexels_mock' : 'wallhaven';
                      ref.read(apiProvider.notifier).setProvider(next);
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Section: Storage Cache
            const Text(
              "Local Cache",
              style: TextStyle(color: AppTheme.accentRed, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5),
            ),
            const SizedBox(height: 10),
            
            GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(
                children: [
                  ListTile(
                    title: const Text("Offline Wallpapers Cache", style: TextStyle(color: Colors.white)),
                    trailing: Text("${downloads.length} Files", style: const TextStyle(color: Colors.white60)),
                  ),
                  const Divider(color: Colors.white10, height: 1),
                  ListTile(
                    title: const Text("Favorites Saved", style: TextStyle(color: Colors.white)),
                    trailing: Text("${favorites.length} items", style: const TextStyle(color: Colors.white60)),
                  ),
                  const Divider(color: Colors.white10, height: 1),
                  ListTile(
                    title: const Text("Clear Temporary Cache", style: TextStyle(color: Color(0xFFFF5555), fontWeight: FontWeight.bold)),
                    subtitle: const Text("Deletes all downloaded wallpapers & favorites", style: TextStyle(color: Colors.white30, fontSize: 11)),
                    trailing: const Icon(Icons.delete_outline, color: Color(0xFFFF5555)),
                    onTap: () async {
                      // Wipe local caches
                      for (final dl in downloads) {
                        await ref.read(downloadsProvider.notifier).delete(dl.id);
                      }
                      for (final fav in favorites) {
                        await ref.read(favoritesProvider.notifier).toggle(fav);
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("All local wallpaper caches cleared."),
                            backgroundColor: Colors.green,
                          ),
                        );
                      }
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),

            // Section: Developer Info Card (Nothing OS styling)
            const Text(
              "About Developer",
              style: TextStyle(color: AppTheme.accentRed, fontSize: 12, fontWeight: FontWeight.bold, letterSpacing: 1.5),
            ),
            const SizedBox(height: 10),
            
            GlassCard(
              padding: const EdgeInsets.all(24),
              bordercolor: AppTheme.accentRed.withOpacity(0.3),
              bgcolor: AppTheme.accentRed.withOpacity(0.04),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Red LED style dot representing developer status
                      Container(
                        width: 12,
                        height: 12,
                        decoration: const BoxDecoration(
                          color: AppTheme.accentRed,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: AppTheme.accentRed, blurRadius: 6, spreadRadius: 1),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        "Dev AaryanInvincible",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    "A Senior Software Architect and Interactive UI developer creating high-performance graphical engines and premium fluid apps.",
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.7),
                      fontSize: 13,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 20),
                  
                  // Links / Buttons
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          "Portfolio Website:",
                          style: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 11),
                        ),
                      ),
                      GestureDetector(
                        onTap: () async {
                          final uri = Uri.parse('https://aaryaninvincible-portfolio.vercel.app');
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          }
                        },
                        child: Text(
                          "aaryaninvincible-portfolio.vercel.app",
                          style: TextStyle(
                            color: AppTheme.accentRed.withOpacity(0.9),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 48),

            // Share App Button
            Row(
              children: [
                Expanded(
                  child: GlassButton(
                    onTap: () {
                      Share.share("Set gorgeous live wallpapers with LiveWall X! Check the developer portfolio at aaryaninvincible-portfolio.vercel.app");
                    },
                    child: const Text(
                      "SHARE LIVEWALL X",
                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.0),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }
}

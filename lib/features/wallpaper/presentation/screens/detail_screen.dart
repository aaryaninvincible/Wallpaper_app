import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../common/widgets/glass_card.dart';
import '../../../../common/widgets/glass_button.dart';
import '../../../../core/themes/app_theme.dart';
import '../../domain/models/wallpaper_model.dart';
import '../providers/wallpaper_providers.dart';

class DetailScreen extends ConsumerStatefulWidget {
  final List<WallpaperModel> wallpapers;
  final int initialIndex;

  const DetailScreen({
    Key? key,
    required this.wallpapers,
    required this.initialIndex,
  }) : super(key: key);

  @override
  ConsumerState<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends ConsumerState<DetailScreen> {
  late PageController _pageController;
  late int _currentIndex;
  bool _isPreviewFitCover = false;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.wallpapers.isEmpty) {
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(
          child: Text("No wallpapers available", style: TextStyle(color: Colors.white)),
        ),
      );
    }

    final wallpaper = widget.wallpapers[_currentIndex];

    // Watch download & favorite states
    final downloaderStates = ref.watch(downloaderProvider);
    final downloadState = downloaderStates[wallpaper.id];
    final isDownloading = downloadState?.isDownloading ?? false;
    final progress = downloadState?.progress ?? 0.0;
    
    final isDownloaded = ref.watch(downloadsProvider.notifier).isDownloaded(wallpaper.id);
    final isFavorite = ref.watch(favoritesProvider.notifier).isFavorite(wallpaper.id);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Full Screen Wallpaper Swipeable Preview
          PageView.builder(
            controller: _pageController,
            itemCount: widget.wallpapers.length,
            onPageChanged: (index) {
              setState(() {
                _currentIndex = index;
              });
            },
            itemBuilder: (context, index) {
              final wp = widget.wallpapers[index];
              return CachedNetworkImage(
                imageUrl: wp.url,
                fit: _isPreviewFitCover ? BoxFit.cover : BoxFit.contain,
                placeholder: (context, url) => Container(
                  color: Colors.black,
                  child: const Center(
                    child: CircularProgressIndicator(color: AppTheme.accentRed),
                  ),
                ),
                errorWidget: (context, url, error) {
                  // Check if local file exists (in case of local imports)
                  final path = ref.read(downloadsProvider.notifier).getPath(wp.id);
                  if (path != null && File(path).existsSync()) {
                    return Image.file(File(path), fit: _isPreviewFitCover ? BoxFit.cover : BoxFit.contain);
                  }
                  return Container(
                    color: const Color(0xFF0F0F0F),
                    child: const Center(
                      child: Icon(Icons.broken_image, color: Colors.white24, size: 64),
                    ),
                  );
                },
              );
            },
          ),
          
          // Back Button
          Positioned(
            top: 40,
            left: 16,
            child: CircleAvatar(
              backgroundColor: Colors.black45,
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                onPressed: () => context.pop(),
              ),
            ),
          ),

          // Aspect Ratio Toggle Button (top right, left of favorite)
          Positioned(
            top: 40,
            right: 70,
            child: CircleAvatar(
              backgroundColor: Colors.black45,
              child: IconButton(
                icon: Icon(
                  _isPreviewFitCover ? Icons.aspect_ratio : Icons.fullscreen,
                  color: Colors.white,
                  size: 20,
                ),
                tooltip: "Toggle View Fit",
                onPressed: () {
                  setState(() {
                    _isPreviewFitCover = !_isPreviewFitCover;
                  });
                },
              ),
            ),
          ),

          // Favorite Button (top right)
          Positioned(
            top: 40,
            right: 16,
            child: CircleAvatar(
              backgroundColor: Colors.black45,
              child: IconButton(
                icon: Icon(
                  isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: isFavorite ? AppTheme.accentRed : Colors.white,
                ),
                onPressed: () {
                  ref.read(favoritesProvider.notifier).toggle(wallpaper);
                },
              ),
            ),
          ),
          
          // Glassmorphic Info and Actions Card at the Bottom
          Positioned(
            left: 16,
            right: 16,
            bottom: 40,
            child: GlassCard(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Title and Category
                  Text(
                    wallpaper.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Category: ${wallpaper.category ?? 'Uncategorized'}",
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 14,
                    ),
                  ),
                  
                  const SizedBox(height: 16),
                  
                  // Metadata Grid (Resolution, Size, Views)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _buildMetaChip(Icons.aspect_ratio, wallpaper.resolution ?? "Auto Res"),
                      _buildMetaChip(Icons.storage, wallpaper.fileSize ?? "Unknown Size"),
                      if (wallpaper.views != null)
                        _buildMetaChip(Icons.remove_red_eye_outlined, "${wallpaper.views} Views")
                      else
                        _buildMetaChip(Icons.flash_on, "Live Playback"),
                    ],
                  ),
                  
                  const SizedBox(height: 24),
                  
                  // Action buttons
                  Row(
                    children: [
                      // Download or Set Action
                      Expanded(
                        child: isDownloaded
                            ? GlassButton(
                                onTap: () {
                                  // Open wallpaper customization editor!
                                  context.push('/editor', extra: wallpaper);
                                },
                                glowColor: AppTheme.accentRed,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: const [
                                    Icon(Icons.brush, color: Colors.white),
                                    SizedBox(width: 8),
                                    Text(
                                      "CUSTOMIZE & APPLY",
                                      style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                              )
                            : isDownloading
                                ? Container(
                                    height: 50,
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(16),
                                      border: Border.all(color: Colors.white24),
                                    ),
                                    child: Center(
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              value: progress,
                                              strokeWidth: 2,
                                              color: AppTheme.accentRed,
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(
                                            "DOWNLOADING ${(progress * 100).toInt()}%",
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 14,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  )
                                : GlassButton(
                                    onTap: () async {
                                      final path = await ref.read(downloaderProvider.notifier).downloadWallpaper(wallpaper);
                                      if (path != null) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text("Wallpaper cached offline successfully!"),
                                            backgroundColor: Colors.green,
                                          ),
                                        );
                                      }
                                    },
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: const [
                                        Icon(Icons.download, color: Colors.white),
                                        SizedBox(width: 8),
                                        Text(
                                          "DOWNLOAD WALLPAPER",
                                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                  ),
                      ),
                      
                      const SizedBox(width: 12),
                      
                      // Share Button
                      Container(
                        width: 50,
                        height: 50,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.white.withOpacity(0.15)),
                        ),
                        child: IconButton(
                          icon: const Icon(Icons.share, color: Colors.white),
                          onPressed: () {
                            Share.share("Check out this premium live wallpaper on LiveWall X! ${wallpaper.url}");
                          },
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          
          // Left & Right Swipe Helpers
          Positioned(
            left: 8,
            top: MediaQuery.of(context).size.height / 2 - 20,
            child: IgnorePointer(
              child: Icon(Icons.chevron_left, color: Colors.white.withOpacity(0.25), size: 40),
            ),
          ),
          Positioned(
            right: 8,
            top: MediaQuery.of(context).size.height / 2 - 20,
            child: IgnorePointer(
              child: Icon(Icons.chevron_right, color: Colors.white.withOpacity(0.25), size: 40),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetaChip(IconData icon, String text) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: Colors.white70, size: 20),
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:shimmer/shimmer.dart';
import 'package:image_picker/image_picker.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../../../../common/widgets/glass_card.dart';
import '../../../../common/widgets/nothing_dot_loader.dart';
import '../../../../core/themes/app_theme.dart';
import '../../data/api/api_manager.dart';
import '../../domain/models/wallpaper_model.dart';
import '../providers/wallpaper_providers.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({Key? key}) : super(key: key);

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  int _currentTab = 0; // 0: Discover, 1: Live Videos, 2: Library, 3: Favorites
  
  // Search state
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String? _selectedCategory;
  String? _selectedColor;
  
  // Pagination
  int _apiPage = 1;
  List<WallpaperModel> _apiWallpapers = [];
  bool _isLoadingApi = false;
  
  // Categories list
  final List<String> _categories = ['All', 'Anime', 'General', 'People', 'Minimal', 'Cyberpunk', 'Space', 'Nature'];
  
  // Colors list for Wallhaven query (Hex codes)
  final List<Map<String, String>> _colors = [
    {'name': 'Red', 'hex': '#ff0000'},
    {'name': 'Cyan', 'hex': '#00ffff'},
    {'name': 'Black', 'hex': '#000000'},
    {'name': 'White', 'hex': '#ffffff'},
    {'name': 'Purple', 'hex': '#800080'},
    {'name': 'Yellow', 'hex': '#ffff00'},
  ];

  // Preset Live Video Wallpapers
  final List<WallpaperModel> _liveVideoPresets = [
    WallpaperModel(
      id: 'live_1',
      title: 'Neon Liquid Wave',
      type: 'video',
      url: 'https://assets.mixkit.co/videos/preview/mixkit-liquid-blue-and-pink-wave-40118-large.mp4',
      thumbnailUrl: 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?w=400',
      category: 'Abstract',
    ),
    WallpaperModel(
      id: 'live_2',
      title: 'Cyberpunk Neon Alley',
      type: 'video',
      url: 'https://assets.mixkit.co/videos/preview/mixkit-cyberpunk-city-street-with-neon-lights-40127-large.mp4',
      thumbnailUrl: 'https://images.unsplash.com/photo-1509198397868-475647b2a1e5?w=400',
      category: 'Cyberpunk',
    ),
    WallpaperModel(
      id: 'live_3',
      title: 'Cosmic Quantum Tunnel',
      type: 'video',
      url: 'https://assets.mixkit.co/videos/preview/mixkit-abstract-glowing-dots-in-tunnel-43026-large.mp4',
      thumbnailUrl: 'https://images.unsplash.com/photo-1464802686167-b939a6910659?w=400',
      category: 'Space',
    ),
    WallpaperModel(
      id: 'live_4',
      title: 'Rain Drops on Glass',
      type: 'video',
      url: 'https://assets.mixkit.co/videos/preview/mixkit-rain-drops-falling-on-a-glass-surface-40228-large.mp4',
      thumbnailUrl: 'https://images.unsplash.com/photo-1428908728789-d2de25dbd4e2?w=400',
      category: 'Nature',
    ),
  ];

  @override
  void initState() {
    super.initState();
    Future.microtask(() => _fetchApiWallpapers(reset: true));
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _fetchApiWallpapers({bool reset = false}) async {
    if (_isLoadingApi) return;
    setState(() {
      _isLoadingApi = true;
      if (reset) {
        _apiPage = 1;
        _apiWallpapers.clear();
      }
    });

    final apiMgr = ApiManager();
    List<WallpaperModel> results = [];
    
    try {
      if (_searchQuery.isNotEmpty) {
        results = await apiMgr.searchWallpapers(
          query: _searchQuery,
          page: _apiPage,
          category: _selectedCategory == 'All' ? null : _selectedCategory,
          color: _selectedColor,
        );
      } else if (_selectedCategory != null && _selectedCategory != 'All') {
        results = await apiMgr.fetchByCategory(_selectedCategory!, page: _apiPage);
      } else {
        results = await apiMgr.fetchFeatured(page: _apiPage);
      }

      setState(() {
        _apiWallpapers.addAll(results);
        _apiPage++;
      });
    } catch (e) {
      print("Error fetching wallpapers: $e");
    } finally {
      setState(() {
        _isLoadingApi = false;
      });
    }
  }

  Future<void> _importLocalWallpaper() async {
    final picker = ImagePicker();
    
    // Choose media type
    final choice = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF0F0F0F),
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.image, color: Colors.white),
                title: const Text("Import Local Image", style: TextStyle(color: Colors.white)),
                onTap: () => Navigator.pop(context, 'image'),
              ),
              ListTile(
                leading: const Icon(Icons.video_library, color: Colors.white),
                title: const Text("Import Local Video (Live)", style: TextStyle(color: Colors.white)),
                onTap: () => Navigator.pop(context, 'video'),
              ),
            ],
          ),
        );
      },
    );

    if (choice == null) return;

    XFile? pickedFile;
    if (choice == 'image') {
      pickedFile = await picker.pickImage(source: ImageSource.gallery);
    } else {
      pickedFile = await picker.pickVideo(source: ImageSource.gallery);
    }

    if (pickedFile != null) {
      final localWallpaper = WallpaperModel(
        id: 'local_${DateTime.now().millisecondsSinceEpoch}',
        title: 'Local Wall ${choice.toUpperCase()}',
        type: choice,
        url: pickedFile.path, // Store local path in url
        thumbnailUrl: choice == 'video' ? 'local_video_placeholder' : pickedFile.path,
        localPath: pickedFile.path,
      );

      // Open in editor directly!
      context.push('/editor', extra: localWallpaper);
    }
  }

  void _showAddOnlineUrlBottomSheet() {
    final TextEditingController urlController = TextEditingController();
    final TextEditingController titleController = TextEditingController();
    String selectedType = 'auto';
    bool isDownloading = false;
    double downloadProgress = 0.0;
    String? errorText;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: GlassCard(
                borderRadius: 24,
                bgcolor: const Color(0xFF0F0F0F).withOpacity(0.95),
                bordercolor: Colors.white10,
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "Add Wallpaper from Link",
                      style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: urlController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: "Paste YouTube link or direct image/video URL",
                        hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                        filled: true,
                        fillColor: Colors.black45,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: titleController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: "Title (Optional)",
                        hintStyle: TextStyle(color: Colors.white.withOpacity(0.3)),
                        filled: true,
                        fillColor: Colors.black45,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text("Select Content Type", style: TextStyle(color: Colors.white70, fontSize: 12)),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: ['auto', 'image', 'video', 'youtube'].map((type) {
                        final isSelected = selectedType == type;
                        return ChoiceChip(
                          label: Text(type.toUpperCase()),
                          selected: isSelected,
                          selectedColor: AppTheme.accentRed,
                          backgroundColor: Colors.black54,
                          onSelected: (selected) {
                            if (selected) {
                              setModalState(() {
                                selectedType = type;
                              });
                            }
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 24),
                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.accentRed,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            onPressed: () async {
                              final rawUrl = urlController.text.trim();
                              if (rawUrl.isEmpty) return;

                              var type = selectedType;
                              var url = rawUrl;
                              var title = titleController.text.trim();
                              if (title.isEmpty) title = "Web Wallpaper";

                              var thumbUrl = url;

                              // Parse YouTube links
                              if (type == 'youtube' || type == 'auto') {
                                final ytRegExp = RegExp(
                                  r"(?:youtube\.com\/(?:[^\/\n\s]+\/\S+\/|(?:v|e(?:mbed)?)\/|shorts\/|watch\?v=)|youtu\.be\/)([a-zA-Z0-9_-]{11})",
                                  caseSensitive: false,
                                );
                                final match = ytRegExp.firstMatch(rawUrl);
                                if (match != null) {
                                  final videoId = match.group(1);
                                  if (videoId != null) {
                                    type = 'video';
                                    url = rawUrl;
                                    thumbUrl = 'https://img.youtube.com/vi/$videoId/maxresdefault.jpg';
                                    title = title == "Web Wallpaper" ? "YT: $videoId" : title;
                                  }
                                }
                              }

                              // Auto-detect type
                              if (type == 'auto') {
                                if (url.endsWith('.mp4') || url.endsWith('.webm') || url.contains('video')) {
                                  type = 'video';
                                } else {
                                  type = 'image';
                                }
                              }

                              setModalState(() {
                                isDownloading = true;
                                downloadProgress = 0.0;
                                errorText = null;
                              });

                              try {
                                final appDir = await getApplicationDocumentsDirectory();
                                final id = 'web_${DateTime.now().millisecondsSinceEpoch}';
                                
                                // Parse extension
                                final uri = Uri.parse(url);
                                String extension = '.jpg';
                                if (uri.path.contains('.')) {
                                  final ext = uri.path.substring(uri.path.lastIndexOf('.'));
                                  if (ext.length >= 3 && ext.length <= 5) {
                                    extension = ext;
                                  }
                                } else {
                                  extension = type == 'video' ? '.mp4' : '.jpg';
                                }

                                final savePath = '${appDir.path}/wallpaper_$id$extension';

                                final ytRegExp = RegExp(
                                  r"(?:youtube\.com\/(?:[^\/\n\s]+\/\S+\/|(?:v|e(?:mbed)?)\/|shorts\/|watch\?v=)|youtu\.be\/)([a-zA-Z0-9_-]{11})",
                                  caseSensitive: false,
                                );
                                final isYt = ytRegExp.hasMatch(url);

                                if (isYt) {
                                  final match = ytRegExp.firstMatch(url)!;
                                  final videoId = match.group(1)!;
                                  final yt = YoutubeExplode();
                                  try {
                                    final manifest = await yt.videos.streamsClient.getManifest(videoId);
                                    StreamInfo? streamInfo = manifest.muxed.withHighestBitrate();
                                    if (streamInfo == null) {
                                      streamInfo = manifest.videoOnly.withHighestBitrate();
                                    }
                                    if (streamInfo == null) {
                                      throw Exception("No playable stream found");
                                    }
                                    final stream = yt.videos.streamsClient.get(streamInfo);
                                    final file = File(savePath);
                                    if (file.existsSync()) {
                                      await file.delete();
                                    }
                                    final output = file.openWrite(mode: FileMode.writeOnlyAppend);
                                    final totalSize = streamInfo.size.totalBytes;
                                    int downloaded = 0;
                                    await for (final data in stream) {
                                      output.add(data);
                                      downloaded += data.length;
                                      setModalState(() {
                                        downloadProgress = downloaded / totalSize;
                                      });
                                    }
                                    await output.flush();
                                    await output.close();
                                  } finally {
                                    yt.close();
                                  }
                                } else {
                                  final dio = Dio();
                                  await dio.download(
                                    url,
                                    savePath,
                                    onReceiveProgress: (received, total) {
                                      if (total != -1) {
                                        setModalState(() {
                                          downloadProgress = received / total;
                                        });
                                      }
                                    },
                                  );
                                }

                                final model = WallpaperModel(
                                  id: id,
                                  title: title,
                                  type: type,
                                  url: url,
                                  thumbnailUrl: thumbUrl,
                                  localPath: savePath,
                                  isDownloaded: true,
                                );

                                await ref.read(downloadsProvider.notifier).add(model, savePath);
                                
                                if (context.mounted) {
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text("Added '$title' to Library!"),
                                      backgroundColor: Colors.green,
                                    ),
                                  );
                                }
                              } catch (e) {
                                if (context.mounted) {
                                  setModalState(() {
                                    isDownloading = false;
                                    errorText = "Download failed: Ensure URL is valid.";
                                  });
                                }
                              }
                            },
                            child: isDownloading
                                ? SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      value: downloadProgress,
                                      strokeWidth: 2,
                                      color: Colors.white,
                                    ),
                                  )
                                : const Text("ADD TO LIBRARY", style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ],
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 12),
                      Text(errorText!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Watch active state
    ref.watch(favoritesProvider);
    ref.watch(downloadsProvider);
    final activeApi = ref.watch(apiProvider);

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(
          "LIVEWALL X",
          style: TextStyle(letterSpacing: 2, fontSize: 20),
        ),
        actions: [
          // Switch API engine button
          IconButton(
            icon: const Icon(Icons.api, color: Colors.white),
            onPressed: () {
              final current = ref.read(apiProvider);
              final next = current == 'wallhaven' ? 'pexels_mock' : 'wallhaven';
              ref.read(apiProvider.notifier).setProvider(next);
              
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text("Switched Engine to: ${ref.read(apiProvider.notifier).displayName}"),
                  backgroundColor: AppTheme.accentRed,
                ),
              );
              _fetchApiWallpapers(reset: true);
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings, color: Colors.white),
            onPressed: () => context.push('/settings'),
          ),
        ],
      ),
      body: Stack(
        children: [
          // Main Scrollable Tabs
          Padding(
            padding: const EdgeInsets.only(bottom: 70), // Keep room for floating nav bar
            child: IndexedStack(
              index: _currentTab,
              children: [
                _buildDiscoverTab(activeApi),
                _buildLiveVideosTab(),
                _buildLibraryTab(),
                _buildFavoritesTab(),
              ],
            ),
          ),
          
          // Floating Bottom Navigation Bar
          Positioned(
            left: 20,
            right: 20,
            bottom: 20,
            child: GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 8),
              borderRadius: 30,
              bgcolor: Colors.black.withOpacity(0.4),
              bordercolor: Colors.white.withOpacity(0.15),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _buildNavItem(0, Icons.explore, "Discover"),
                  _buildNavItem(1, Icons.play_circle_outline, "Live Video"),
                  _buildNavItem(2, Icons.folder_open, "Library"),
                  _buildNavItem(3, Icons.favorite_border, "Favorites"),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem(int tabIndex, IconData icon, String label) {
    final isSelected = _currentTab == tabIndex;
    return GestureDetector(
      onTap: () {
        setState(() {
          _currentTab = tabIndex;
        });
      },
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: isSelected ? AppTheme.accentRed : Colors.grey[500],
            size: 24,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: isSelected ? Colors.white : Colors.grey[600],
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  // --- DISCOVER TAB (API WALLPAPERS) ---
  Widget _buildDiscoverTab(String activeApi) {
    return Column(
      children: [
        // Custom search bar
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
          child: Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _searchController,
                  onSubmitted: (val) {
                    setState(() {
                      _searchQuery = val;
                    });
                    _fetchApiWallpapers(reset: true);
                  },
                  decoration: InputDecoration(
                    hintText: "Search Wallhaven...",
                    prefixIcon: const Icon(Icons.search, color: Colors.white54),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear, color: Colors.white54),
                            onPressed: () {
                              _searchController.clear();
                              setState(() {
                                _searchQuery = '';
                              });
                              _fetchApiWallpapers(reset: true);
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.grey[900]?.withOpacity(0.5),
                    contentPadding: const EdgeInsets.symmetric(vertical: 0),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(30),
                      borderSide: BorderSide.none,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        
        // Color Filter bar
        if (_searchQuery.isNotEmpty)
          SizedBox(
            height: 40,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: _colors.length,
              itemBuilder: (context, index) {
                final col = _colors[index];
                final isSelected = _selectedColor == col['hex'];
                return Padding(
                  padding: const EdgeInsets.only(right: 8.0),
                  child: FilterChip(
                    label: Text(col['name']!),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        _selectedColor = selected ? col['hex'] : null;
                      });
                      _fetchApiWallpapers(reset: true);
                    },
                    selectedColor: AppTheme.accentRed.withOpacity(0.3),
                    backgroundColor: Colors.grey[900],
                  ),
                );
              },
            ),
          ),
        
        // Categories list
        SizedBox(
          height: 48,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            itemCount: _categories.length,
            itemBuilder: (context, index) {
              final cat = _categories[index];
              final isSelected = _selectedCategory == cat || (_selectedCategory == null && cat == 'All');
              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: ChoiceChip(
                  label: Text(cat),
                  selected: isSelected,
                  onSelected: (selected) {
                    setState(() {
                      _selectedCategory = selected ? cat : 'All';
                    });
                    _fetchApiWallpapers(reset: true);
                  },
                  selectedColor: AppTheme.accentRed,
                  backgroundColor: const Color(0xFF0F0F0F),
                  labelStyle: TextStyle(
                    color: isSelected ? Colors.white : Colors.grey[400],
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              );
            },
          ),
        ),
        
        // Staggered grid
        Expanded(
          child: _apiWallpapers.isEmpty && _isLoadingApi
              ? const Center(child: NothingDotLoader())
              : NotificationListener<ScrollNotification>(
                  onNotification: (ScrollNotification scrollInfo) {
                    if (scrollInfo.metrics.pixels == scrollInfo.metrics.maxScrollExtent) {
                      _fetchApiWallpapers();
                    }
                    return true;
                  },
                  child: GridView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      childAspectRatio: 0.65,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 12,
                    ),
                    itemCount: _apiWallpapers.length + (_isLoadingApi ? 2 : 0),
                    itemBuilder: (context, index) {
                      if (index >= _apiWallpapers.length) {
                        return _buildShimmerPlaceholder();
                      }
                      return _buildWallpaperGridCard(_apiWallpapers, index);
                    },
                  ),
                ),
        ),
      ],
    );
  }

  // --- LIVE VIDEOS TAB ---
  Widget _buildLiveVideosTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.all(16.0),
          child: Text(
            "Premium Live Video Loops",
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              childAspectRatio: 0.65,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
            ),
            itemCount: _liveVideoPresets.length,
            itemBuilder: (context, index) {
              return _buildWallpaperGridCard(_liveVideoPresets, index);
            },
          ),
        ),
      ],
    );
  }

  // --- LIBRARY TAB (DOWNLOADS & IMPORTS) ---
  Widget _buildLibraryTab() {
    final downloads = ref.watch(downloadsProvider);
    
    return Column(
      children: [
        // Options row: Local import vs. Web import
        Padding(
          padding: const EdgeInsets.all(16.0),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _importLocalWallpaper,
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    bordercolor: AppTheme.accentRed.withOpacity(0.3),
                    bgcolor: AppTheme.accentRed.withOpacity(0.05),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.add_photo_alternate, color: AppTheme.accentRed, size: 24),
                        SizedBox(height: 8),
                        Text(
                          "Local File",
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: _showAddOnlineUrlBottomSheet,
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    bordercolor: const Color(0x3300F0FF),
                    bgcolor: const Color(0x0A00F0FF),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: const [
                        Icon(Icons.link, color: Color(0xFF00F0FF), size: 24),
                        SizedBox(height: 8),
                        Text(
                          "Add Web/YT Link",
                          style: TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        
        // Downloads header
        const Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
            child: Text(
              "Offline Cache",
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ),
        ),
        
        // Downloads grid
        Expanded(
          child: downloads.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.cloud_download_outlined, size: 64, color: Colors.grey[700]),
                      const SizedBox(height: 16),
                      Text(
                        "No downloads yet",
                        style: TextStyle(color: Colors.grey[500], fontSize: 14),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.65,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: downloads.length,
                  itemBuilder: (context, index) {
                    return _buildWallpaperGridCard(downloads, index);
                  },
                ),
        ),
      ],
    );
  }

  // --- FAVORITES TAB ---
  Widget _buildFavoritesTab() {
    final favorites = ref.watch(favoritesProvider);
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.all(16.0),
          child: Text(
            "My Favorites",
            style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
          ),
        ),
        Expanded(
          child: favorites.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.favorite_outline, size: 64, color: Colors.grey[700]),
                      const SizedBox(height: 16),
                      Text(
                        "No favorites marked",
                        style: TextStyle(color: Colors.grey[500], fontSize: 14),
                      ),
                    ],
                  ),
                )
              : GridView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    childAspectRatio: 0.65,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                  ),
                  itemCount: favorites.length,
                  itemBuilder: (context, index) {
                    return _buildWallpaperGridCard(favorites, index);
                  },
                ),
        ),
      ],
    );
  }

  // Card widget helper
  Widget _buildWallpaperGridCard(List<WallpaperModel> list, int index) {
    final wallpaper = list[index];
    final isDownloaded = ref.read(downloadsProvider.notifier).isDownloaded(wallpaper.id);
    final localPath = isDownloaded ? ref.read(downloadsProvider.notifier).getPath(wallpaper.id) : null;
    
    final ImageProvider imgProvider;
    if (localPath != null && wallpaper.type == 'image') {
      imgProvider = FileImage(File(localPath));
    } else {
      imgProvider = CachedNetworkImageProvider(wallpaper.thumbnailUrl);
    }

    return Hero(
      tag: wallpaper.id,
      child: GestureDetector(
        onTap: () {
          // Go to Details screen with full list context
          context.push('/detail', extra: {
            'wallpapers': list,
            'initialIndex': index,
          });
        },
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            fit: StackFit.expand,
            children: [
              // Wallpaper thumbnail image
              wallpaper.thumbnailUrl == 'local_video_placeholder'
                  ? Container(
                      color: Colors.grey[900],
                      child: const Center(
                        child: Icon(Icons.videocam, color: Colors.white54, size: 40),
                      ),
                    )
                  : Image(
                      image: imgProvider,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) => Container(
                        color: Colors.grey[900],
                        child: const Icon(Icons.broken_image, color: Colors.white24),
                      ),
                    ),
              
              // Bottom overlay labels
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.transparent, Colors.black.withOpacity(0.8)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          wallpaper.title,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (wallpaper.type == 'video')
                        const Icon(Icons.play_circle_filled, color: AppTheme.accentRed, size: 16)
                      else if (isDownloaded)
                        const Icon(Icons.offline_pin, color: Colors.green, size: 16),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Shimmer loader placeholder
  Widget _buildShimmerPlaceholder() {
    return Shimmer.fromColors(
      baseColor: Colors.grey[900]!,
      highlightColor: Colors.grey[800]!,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.black,
          borderRadius: BorderRadius.circular(16),
        ),
      ),
    );
  }
}

import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:youtube_explode_dart/youtube_explode_dart.dart';
import '../../../../core/storage/local_storage_manager.dart';
import '../../../../core/services/native_wallpaper_service.dart';
import '../../data/api/api_manager.dart';
import '../../domain/models/wallpaper_model.dart';

// --- API Switching Provider ---
class ApiNotifier extends StateNotifier<String> {
  final ApiManager _manager = ApiManager();
  ApiNotifier() : super('wallhaven');

  void setProvider(String key) {
    _manager.setActiveProvider(key);
    state = key;
  }

  String get displayName => _manager.displayName;
  List<String> get providers => _manager.availableProviders;
}

final apiProvider = StateNotifierProvider<ApiNotifier, String>((ref) => ApiNotifier());

// --- Favorites State Notifier ---
class FavoritesNotifier extends StateNotifier<List<WallpaperModel>> {
  final _storage = LocalStorageManager();
  FavoritesNotifier() : super([]) {
    load();
  }

  void load() {
    state = _storage.getFavorites();
  }

  Future<void> toggle(WallpaperModel wallpaper) async {
    await _storage.toggleFavorite(wallpaper);
    load();
  }

  bool isFavorite(String id) => _storage.isFavorite(id);
}

final favoritesProvider = StateNotifierProvider<FavoritesNotifier, List<WallpaperModel>>((ref) => FavoritesNotifier());

// --- Downloads State Notifier ---
class DownloadsNotifier extends StateNotifier<List<WallpaperModel>> {
  final _storage = LocalStorageManager();
  DownloadsNotifier() : super([]) {
    load();
  }

  void load() {
    state = _storage.getDownloads();
  }

  Future<void> add(WallpaperModel wallpaper, String localPath) async {
    await _storage.addDownload(wallpaper, localPath);
    load();
  }

  Future<void> delete(String id) async {
    final path = _storage.getDownloadedPath(id);
    if (path != null) {
      final file = File(path);
      if (await file.exists()) {
        await file.delete();
      }
    }
    await _storage.deleteDownload(id);
    load();
  }

  bool isDownloaded(String id) => _storage.isDownloaded(id);
  String? getPath(String id) => _storage.getDownloadedPath(id);
}

final downloadsProvider = StateNotifierProvider<DownloadsNotifier, List<WallpaperModel>>((ref) => DownloadsNotifier());

// --- Active Wallpaper Configuration Notifier ---
class ActiveConfigNotifier extends StateNotifier<Map<String, dynamic>> {
  final _storage = LocalStorageManager();
  ActiveConfigNotifier() : super({}) {
    state = _storage.getActiveWallpaperConfig();
  }

  Future<void> updateField(String key, dynamic value) async {
    final updated = Map<String, dynamic>.from(state);
    updated[key] = value;
    state = updated;
    await _storage.saveActiveWallpaperConfig(updated);
  }

  Future<void> applyNewWallpaper(WallpaperModel wallpaper, String localPath) async {
    final updated = Map<String, dynamic>.from(state);
    updated['wallpaper_type'] = wallpaper.type;
    updated['wallpaper_path'] = localPath;
    
    // Default to clean state for new wallpapers
    updated['blur_radius'] = 0;
    updated['ripple_enabled'] = wallpaper.type == 'image' ? false : false;
    updated['effect_type'] = 'none';
    updated['playback_speed'] = 1.0;
    updated['is_muted'] = true;
    updated['scale_type'] = 'fill';
    
    state = updated;
    await _storage.saveActiveWallpaperConfig(updated);
  }

  Future<void> saveActiveWallpaperConfig(Map<String, dynamic> config) async {
    state = config;
    await _storage.saveActiveWallpaperConfig(config);
  }

  Future<void> syncConfigToNative() async {
    await NativeWallpaperService.setWallpaperConfig(state);
  }
}

final activeConfigProvider = StateNotifierProvider<ActiveConfigNotifier, Map<String, dynamic>>((ref) => ActiveConfigNotifier());

// --- Downloader Progress State Notifier ---
class DownloaderState {
  final String id;
  final double progress; // 0.0 to 1.0
  final bool isDownloading;
  final bool isCompleted;
  final String? error;

  DownloaderState({
    required this.id,
    required this.progress,
    required this.isDownloading,
    required this.isCompleted,
    this.error,
  });

  factory DownloaderState.initial() => DownloaderState(id: '', progress: 0.0, isDownloading: false, isCompleted: false);
}

class DownloaderNotifier extends StateNotifier<Map<String, DownloaderState>> {
  final Ref _ref;
  final Dio _dio = Dio();

  DownloaderNotifier(this._ref) : super({});

  Future<String?> downloadWallpaper(WallpaperModel wallpaper) async {
    final id = wallpaper.id;
    
    // Set downloading state
    state = {
      ...state,
      id: DownloaderState(id: id, progress: 0.0, isDownloading: true, isCompleted: false),
    };

    try {
      final appDir = await getApplicationDocumentsDirectory();
      
      // Check if it is a YouTube URL
      final ytRegExp = RegExp(
        r"(?:youtube\.com\/(?:[^\/\n\s]+\/\S+\/|(?:v|e(?:mbed)?)\/|shorts\/|watch\?v=)|youtu\.be\/)([a-zA-Z0-9_-]{11})",
        caseSensitive: false,
      );
      final match = ytRegExp.firstMatch(wallpaper.url);
      final isYoutube = match != null;

      String savePath;
      if (isYoutube) {
        final videoId = match.group(1)!;
        savePath = p.join(appDir.path, 'wallpaper_$id.mp4');
        
        final yt = YoutubeExplode();
        try {
          final manifest = await yt.videos.streamsClient.getManifest(videoId);
          // Try to get a high quality video stream or muxed stream
          StreamInfo? streamInfo = manifest.muxed.withHighestBitrate();
          if (streamInfo == null) {
            streamInfo = manifest.videoOnly.withHighestBitrate();
          }
          if (streamInfo == null) {
            throw Exception("No playable streams found for video: $videoId");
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
            final progress = downloaded / totalSize;
            state = {
              ...state,
              id: DownloaderState(id: id, progress: progress, isDownloading: true, isCompleted: false),
            };
          }

          await output.flush();
          await output.close();
        } finally {
          yt.close();
        }
      } else {
        final uri = Uri.parse(wallpaper.url);
        var extension = p.extension(uri.path);
        if (extension.isEmpty) {
          extension = wallpaper.type == 'video' ? '.mp4' : '.jpg';
        }
        savePath = p.join(appDir.path, 'wallpaper_$id$extension');

        await _dio.download(
          wallpaper.url,
          savePath,
          onReceiveProgress: (received, total) {
            if (total != -1) {
              final progress = received / total;
              state = {
                ...state,
                id: DownloaderState(id: id, progress: progress, isDownloading: true, isCompleted: false),
              };
            }
          },
        );
      }

      // Save to Hive Database
      final savedModel = wallpaper.copyWith(
        type: isYoutube ? 'video' : wallpaper.type,
        localPath: savePath,
        isDownloaded: true,
      );
      await _ref.read(downloadsProvider.notifier).add(savedModel, savePath);

      // Set completed state
      state = {
        ...state,
        id: DownloaderState(id: id, progress: 1.0, isDownloading: false, isCompleted: true),
      };

      return savePath;
    } catch (e) {
      state = {
        ...state,
        id: DownloaderState(id: id, progress: 0.0, isDownloading: false, isCompleted: false, error: e.toString()),
      };
      return null;
    }
  }

  Future<bool> saveToDeviceGallery(WallpaperModel wallpaper) async {
    final path = _ref.read(downloadsProvider.notifier).getPath(wallpaper.id);
    if (path == null) return false;
    
    final mimeType = wallpaper.type == 'video' ? 'video/mp4' : 'image/jpeg';
    return await NativeWallpaperService.saveToGallery(path, mimeType);
  }
}

final downloaderProvider = StateNotifierProvider<DownloaderNotifier, Map<String, DownloaderState>>((ref) => DownloaderNotifier(ref));

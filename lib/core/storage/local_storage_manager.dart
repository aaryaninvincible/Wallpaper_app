import 'package:hive_flutter/hive_flutter.dart';
import '../../features/wallpaper/domain/models/wallpaper_model.dart';
import '../services/native_wallpaper_service.dart';

class LocalStorageManager {
  static final LocalStorageManager _instance = LocalStorageManager._internal();
  factory LocalStorageManager() => _instance;

  late Box _favoritesBox;
  late Box _downloadsBox;
  late Box _settingsBox;

  LocalStorageManager._internal();

  Future<void> init() async {
    await Hive.initFlutter();
    _favoritesBox = await Hive.openBox('favorites');
    _downloadsBox = await Hive.openBox('downloads');
    _settingsBox = await Hive.openBox('settings');
  }

  // --- Favorites Management ---

  List<WallpaperModel> getFavorites() {
    try {
      return _favoritesBox.values
          .map((item) => WallpaperModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (e) {
      print("Error loading favorites: $e");
      return [];
    }
  }

  Future<void> toggleFavorite(WallpaperModel wallpaper) async {
    final key = wallpaper.id;
    if (_favoritesBox.containsKey(key)) {
      await _favoritesBox.delete(key);
    } else {
      final updated = wallpaper.copyWith(isFavorite: true);
      await _favoritesBox.put(key, updated.toJson());
    }
  }

  bool isFavorite(String id) {
    return _favoritesBox.containsKey(id);
  }

  // --- Downloads Management ---

  List<WallpaperModel> getDownloads() {
    try {
      return _downloadsBox.values
          .map((item) => WallpaperModel.fromJson(Map<String, dynamic>.from(item)))
          .toList();
    } catch (e) {
      print("Error loading downloads: $e");
      return [];
    }
  }

  Future<void> addDownload(WallpaperModel wallpaper, String localPath) async {
    final downloaded = wallpaper.copyWith(
      isDownloaded: true,
      localPath: localPath,
    );
    await _downloadsBox.put(wallpaper.id, downloaded.toJson());
  }

  Future<void> deleteDownload(String id) async {
    await _downloadsBox.delete(id);
  }

  bool isDownloaded(String id) {
    return _downloadsBox.containsKey(id);
  }

  String? getDownloadedPath(String id) {
    final data = _downloadsBox.get(id);
    if (data != null) {
      final model = WallpaperModel.fromJson(Map<String, dynamic>.from(data));
      return model.localPath;
    }
    return null;
  }

  // --- Active Wallpaper Configurations ---

  Map<String, dynamic> getActiveWallpaperConfig() {
    final Map<dynamic, dynamic>? data = _settingsBox.get('active_config');
    if (data != null) {
      return Map<String, dynamic>.from(data);
    }
    return {
      'wallpaper_type': 'solid',
      'wallpaper_path': '',
      'blur_radius': 0,
      'ripple_enabled': false,
      'effect_type': 'none',
      'playback_speed': 1.0,
      'is_muted': true,
      'scale_type': 'fill',
      'ripple_damping': 0.95,
      'ripple_strength': 5.0,
    };
  }

  Future<void> saveActiveWallpaperConfig(Map<String, dynamic> config) async {
    await _settingsBox.put('active_config', config);
    // Push settings directly to native live wallpaper engine!
    await NativeWallpaperService.setWallpaperConfig(config);
  }
}

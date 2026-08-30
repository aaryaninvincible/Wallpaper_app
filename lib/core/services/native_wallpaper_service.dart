import 'package:flutter/services.dart';

class NativeWallpaperService {
  static const MethodChannel _channel = MethodChannel('com.aaryaninvincible.livewallx/wallpaper');

  /// Set the config (blur, path, ripple, speed, etc.) of the wallpaper service
  static Future<bool> setWallpaperConfig(Map<String, dynamic> config) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('setWallpaperConfig', config);
      return success ?? false;
    } on PlatformException catch (e) {
      print("Error setting wallpaper config: ${e.message}");
      return false;
    }
  }

  /// Launch the Android Wallpaper Picker directly showcasing our live wallpaper
  static Future<bool> activateLiveWallpaper() async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('activateLiveWallpaper');
      return success ?? false;
    } on PlatformException catch (e) {
      print("Error activating live wallpaper: ${e.message}");
      return false;
    }
  }

  /// Check if LiveWall X is the currently active system wallpaper
  static Future<bool> isLiveWallpaperActive() async {
    try {
      final bool? isActive = await _channel.invokeMethod<bool>('isLiveWallpaperActive');
      return isActive ?? false;
    } on PlatformException catch (e) {
      print("Error checking active wallpaper: ${e.message}");
      return false;
    }
  }

  /// Save a downloaded image or video to the public device gallery (Pictures/Movies)
  static Future<bool> saveToGallery(String path, String mimeType) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('saveToGallery', {
        'path': path,
        'mimeType': mimeType,
      });
      return success ?? false;
    } on PlatformException catch (e) {
      print("Error saving to gallery: ${e.message}");
      return false;
    }
  }

  /// Set a static wallpaper directly (home, lock or both)
  static Future<bool> setStaticWallpaper(String path, String location) async {
    try {
      final bool? success = await _channel.invokeMethod<bool>('setStaticWallpaper', {
        'path': path,
        'location': location,
      });
      return success ?? false;
    } on PlatformException catch (e) {
      print("Error setting static wallpaper: ${e.message}");
      return false;
    }
  }
}

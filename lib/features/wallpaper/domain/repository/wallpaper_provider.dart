import '../models/wallpaper_model.dart';

abstract class WallpaperProvider {
  String get name;
  String get displayName;

  Future<List<WallpaperModel>> fetchFeatured({int page = 1});
  
  Future<List<WallpaperModel>> fetchTrending({int page = 1});
  
  Future<List<WallpaperModel>> searchWallpapers({
    required String query, 
    int page = 1, 
    String? category, 
    String? color,
  });
  
  Future<List<WallpaperModel>> fetchByCategory(String category, {int page = 1});
}

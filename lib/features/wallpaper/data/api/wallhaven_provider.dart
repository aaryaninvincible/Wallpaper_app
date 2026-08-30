import 'package:dio/dio.dart';
import '../../domain/models/wallpaper_model.dart';
import '../../domain/repository/wallpaper_provider.dart';

class WallhavenProvider implements WallpaperProvider {
  final Dio _dio = Dio();
  final String _apiKey = '0W3ZVtNcLOED13JzO6gc7PUeaxLc6CpO';
  final String _baseUrl = 'https://wallhaven.cc/api/v1';

  @override
  String get name => 'wallhaven';

  @override
  String get displayName => 'Wallhaven Premium';

  @override
  Future<List<WallpaperModel>> fetchFeatured({int page = 1}) async {
    try {
      final response = await _dio.get(
        '$_baseUrl/search',
        queryParameters: {
          'apikey': _apiKey,
          'page': page,
          'sorting': 'toplist', // Featured / top wallpapers
          'purity': '100', // SFW only for app compliance
        },
      );
      return _parseResponse(response.data);
    } catch (e) {
      print("Wallhaven fetchFeatured error: $e");
      return [];
    }
  }

  @override
  Future<List<WallpaperModel>> fetchTrending({int page = 1}) async {
    try {
      final response = await _dio.get(
        '$_baseUrl/search',
        queryParameters: {
          'apikey': _apiKey,
          'page': page,
          'sorting': 'views', // Popular by views
          'purity': '100',
        },
      );
      return _parseResponse(response.data);
    } catch (e) {
      print("Wallhaven fetchTrending error: $e");
      return [];
    }
  }

  @override
  Future<List<WallpaperModel>> fetchByCategory(String category, {int page = 1}) async {
    // Categories binary logic: general/anime/people
    String categoriesBit = '111';
    if (category.toLowerCase() == 'anime') {
      categoriesBit = '010';
    } else if (category.toLowerCase() == 'people') {
      categoriesBit = '001';
    } else if (category.toLowerCase() == 'general') {
      categoriesBit = '100';
    }

    try {
      final response = await _dio.get(
        '$_baseUrl/search',
        queryParameters: {
          'apikey': _apiKey,
          'page': page,
          'categories': categoriesBit,
          'purity': '100',
        },
      );
      return _parseResponse(response.data);
    } catch (e) {
      print("Wallhaven fetchByCategory error: $e");
      return [];
    }
  }

  @override
  Future<List<WallpaperModel>> searchWallpapers({
    required String query,
    int page = 1,
    String? category,
    String? color,
  }) async {
    final Map<String, dynamic> params = {
      'apikey': _apiKey,
      'page': page,
      'q': query,
      'purity': '100',
    };

    if (category != null) {
      String categoriesBit = '111';
      if (category.toLowerCase() == 'anime') categoriesBit = '010';
      if (category.toLowerCase() == 'people') categoriesBit = '001';
      if (category.toLowerCase() == 'general') categoriesBit = '100';
      params['categories'] = categoriesBit;
    }

    if (color != null) {
      // Wallhaven supports hex colors like 660000, 000000
      params['colors'] = color.replaceAll('#', '');
    }

    try {
      final response = await _dio.get(
        '$_baseUrl/search',
        queryParameters: params,
      );
      return _parseResponse(response.data);
    } catch (e) {
      print("Wallhaven searchWallpapers error: $e");
      return [];
    }
  }

  List<WallpaperModel> _parseResponse(dynamic data) {
    if (data == null || data['data'] == null) return [];
    final List<dynamic> list = data['data'] as List<dynamic>;
    return list.map((item) => WallpaperModel.fromWallhaven(item as Map<String, dynamic>)).toList();
  }
}

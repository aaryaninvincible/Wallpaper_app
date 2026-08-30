import '../../domain/models/wallpaper_model.dart';
import '../../domain/repository/wallpaper_provider.dart';
import 'wallhaven_provider.dart';

class ApiManager implements WallpaperProvider {
  static final ApiManager _instance = ApiManager._internal();
  factory ApiManager() => _instance;

  final Map<String, WallpaperProvider> _providers = {};
  String _activeProviderKey = 'wallhaven';

  ApiManager._internal() {
    // Register default providers
    registerProvider(WallhavenProvider());
    registerProvider(MockProvider());
  }

  @override
  String get name => 'api_manager';

  @override
  String get displayName => 'API Manager';

  void registerProvider(WallpaperProvider provider) {
    _providers[provider.name] = provider;
  }

  void setActiveProvider(String key) {
    if (_providers.containsKey(key)) {
      _activeProviderKey = key;
    } else {
      throw Exception("Provider '$key' is not registered.");
    }
  }

  List<String> get availableProviders => _providers.keys.toList();
  
  String get activeProviderKey => _activeProviderKey;

  WallpaperProvider get _activeProvider => _providers[_activeProviderKey]!;

  @override
  Future<List<WallpaperModel>> fetchFeatured({int page = 1}) {
    return _activeProvider.fetchFeatured(page: page);
  }

  @override
  Future<List<WallpaperModel>> fetchTrending({int page = 1}) {
    return _activeProvider.fetchTrending(page: page);
  }

  @override
  Future<List<WallpaperModel>> fetchByCategory(String category, {int page = 1}) {
    return _activeProvider.fetchByCategory(category, page: page);
  }

  @override
  Future<List<WallpaperModel>> searchWallpapers({
    required String query,
    int page = 1,
    String? category,
    String? color,
  }) {
    return _activeProvider.searchWallpapers(
      query: query,
      page: page,
      category: category,
      color: color,
    );
  }
}

/// A Mock Provider that can be switched to, demonstrating Unsplash / Pexels or local admin support
class MockProvider implements WallpaperProvider {
  @override
  String get name => 'pexels_mock';

  @override
  String get displayName => 'Pexels Premium (Demo)';

  final List<WallpaperModel> _mockItems = [
    WallpaperModel(
      id: 'mock_1',
      title: 'Neon Liquid Glass',
      type: 'image',
      url: 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?w=1080',
      thumbnailUrl: 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?w=400',
      resolution: '1080x1920',
      category: 'Minimal',
      colors: ['#000000', '#FF007F', '#00F0FF'],
    ),
    WallpaperModel(
      id: 'mock_2',
      title: 'Cyberpunk Tokyo',
      type: 'image',
      url: 'https://images.unsplash.com/photo-1509198397868-475647b2a1e5?w=1080',
      thumbnailUrl: 'https://images.unsplash.com/photo-1509198397868-475647b2a1e5?w=400',
      resolution: '1440x2560',
      category: 'Cyberpunk',
      colors: ['#000000', '#FF0055', '#FFCC00'],
    ),
    WallpaperModel(
      id: 'mock_3',
      title: 'AMOLED Space Rift',
      type: 'image',
      url: 'https://images.unsplash.com/photo-1464802686167-b939a6910659?w=1080',
      thumbnailUrl: 'https://images.unsplash.com/photo-1464802686167-b939a6910659?w=400',
      resolution: '2160x3840',
      category: 'Space',
      colors: ['#000000', '#5500AA', '#99CCFF'],
    ),
  ];

  @override
  Future<List<WallpaperModel>> fetchFeatured({int page = 1}) async {
    return _mockItems;
  }

  @override
  Future<List<WallpaperModel>> fetchTrending({int page = 1}) async {
    return _mockItems.reversed.toList();
  }

  @override
  Future<List<WallpaperModel>> fetchByCategory(String category, {int page = 1}) async {
    return _mockItems.where((element) => element.category?.toLowerCase() == category.toLowerCase()).toList();
  }

  @override
  Future<List<WallpaperModel>> searchWallpapers({
    required String query,
    int page = 1,
    String? category,
    String? color,
  }) async {
    return _mockItems.where((element) => 
      element.title.toLowerCase().contains(query.toLowerCase()) || 
      (element.category?.toLowerCase().contains(query.toLowerCase()) ?? false)
    ).toList();
  }
}

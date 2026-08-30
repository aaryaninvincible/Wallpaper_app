class WallpaperModel {
  final String id;
  final String title;
  final String type; // "image", "video", "gif", "youtube"
  final String url; // direct link for image/video or youtube URL
  final String thumbnailUrl; // preview image URL
  final String? localPath; // path if saved locally
  final String? resolution;
  final String? category;
  final int? views;
  final int? favorites;
  final List<String>? colors;
  final bool isFavorite;
  final bool isDownloaded;
  final String? fileSize;

  WallpaperModel({
    required this.id,
    required this.title,
    required this.type,
    required this.url,
    required this.thumbnailUrl,
    this.localPath,
    this.resolution,
    this.category,
    this.views,
    this.favorites,
    this.colors,
    this.isFavorite = false,
    this.isDownloaded = false,
    this.fileSize,
  });

  WallpaperModel copyWith({
    String? id,
    String? title,
    String? type,
    String? url,
    String? thumbnailUrl,
    String? localPath,
    String? resolution,
    String? category,
    int? views,
    int? favorites,
    List<String>? colors,
    bool? isFavorite,
    bool? isDownloaded,
    String? fileSize,
  }) {
    return WallpaperModel(
      id: id ?? this.id,
      title: title ?? this.title,
      type: type ?? this.type,
      url: url ?? this.url,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      localPath: localPath ?? this.localPath,
      resolution: resolution ?? this.resolution,
      category: category ?? this.category,
      views: views ?? this.views,
      favorites: favorites ?? this.favorites,
      colors: colors ?? this.colors,
      isFavorite: isFavorite ?? this.isFavorite,
      isDownloaded: isDownloaded ?? this.isDownloaded,
      fileSize: fileSize ?? this.fileSize,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'type': type,
      'url': url,
      'thumbnailUrl': thumbnailUrl,
      'localPath': localPath,
      'resolution': resolution,
      'category': category,
      'views': views,
      'favorites': favorites,
      'colors': colors,
      'isFavorite': isFavorite,
      'isDownloaded': isDownloaded,
      'fileSize': fileSize,
    };
  }

  factory WallpaperModel.fromJson(Map<String, dynamic> json) {
    return WallpaperModel(
      id: json['id'] as String,
      title: json['title'] as String? ?? 'Wallpaper ${json['id']}',
      type: json['type'] as String? ?? 'image',
      url: json['url'] as String,
      thumbnailUrl: json['thumbnailUrl'] as String? ?? json['url'] as String,
      localPath: json['localPath'] as String?,
      resolution: json['resolution'] as String?,
      category: json['category'] as String?,
      views: json['views'] as int?,
      favorites: json['favorites'] as int?,
      colors: (json['colors'] as List<dynamic>?)?.map((e) => e.toString()).toList(),
      isFavorite: json['isFavorite'] as bool? ?? false,
      isDownloaded: json['isDownloaded'] as bool? ?? false,
      fileSize: json['fileSize'] as String?,
    );
  }

  factory WallpaperModel.fromWallhaven(Map<String, dynamic> json) {
    return WallpaperModel(
      id: json['id'].toString(),
      title: 'Wallhaven ${json['id']}',
      type: 'image',
      url: json['path'] as String,
      thumbnailUrl: (json['thumbs'] as Map<String, dynamic>?)?['large'] as String? ?? json['path'] as String,
      resolution: json['resolution'] as String?,
      category: json['category'] as String?,
      views: json['views'] as int?,
      favorites: json['favorites'] as int?,
      colors: (json['colors'] as List<dynamic>?)?.map((e) => e.toString()).toList(),
      fileSize: _formatBytes(json['file_size'] as int?),
    );
  }

  static String? _formatBytes(int? bytes) {
    if (bytes == null) return null;
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
}

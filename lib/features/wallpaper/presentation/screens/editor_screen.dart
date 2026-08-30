import 'dart:io';
import 'dart:math';
import 'dart:ui' show ImageFilter;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:video_player/video_player.dart';
import '../../../../common/widgets/glass_card.dart';
import '../../../../common/widgets/glass_button.dart';
import '../../../../core/themes/app_theme.dart';
import '../../../../core/services/native_wallpaper_service.dart';
import '../../domain/models/wallpaper_model.dart';
import '../providers/wallpaper_providers.dart';

class PreviewRipple {
  final Offset position;
  final DateTime startTime;
  PreviewRipple(this.position, this.startTime);
}

class EditorScreen extends ConsumerStatefulWidget {
  final WallpaperModel wallpaper;

  const EditorScreen({Key? key, required this.wallpaper}) : super(key: key);

  @override
  ConsumerState<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends ConsumerState<EditorScreen> with SingleTickerProviderStateMixin {
  VideoPlayerController? _videoController;
  bool _isVideoInitialized = false;

  // Local settings mirroring active configs
  int _blurRadius = 0;
  bool _rippleEnabled = false;
  String _effectType = 'none';
  double _playbackSpeed = 1.0;
  bool _isMuted = true;
  String _scaleType = 'fill';

  // Animation controller for driving real-time preview animations (particles and ripples)
  late AnimationController _previewAnimationController;

  // Dart interactive ripple representation for preview
  final List<PreviewRipple> _previewRipples = [];

  @override
  void initState() {
    super.initState();
    _previewAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..repeat();
    _loadCurrentConfig();
  }

  void _loadCurrentConfig() {
    final activeConfig = ref.read(activeConfigProvider);
    
    setState(() {
      _blurRadius = activeConfig['blur_radius'] as int? ?? 0;
      _rippleEnabled = activeConfig['ripple_enabled'] as bool? ?? false;
      _effectType = activeConfig['effect_type'] as String? ?? 'none';
      _playbackSpeed = (activeConfig['playback_speed'] as num? ?? 1.0).toDouble();
      _isMuted = activeConfig['is_muted'] as bool? ?? true;
      _scaleType = activeConfig['scale_type'] as String? ?? 'fill';
    });

    if (widget.wallpaper.type == 'video') {
      _initVideoPlayer();
    }
  }

  void _initVideoPlayer() {
    final localPath = ref.read(downloadsProvider.notifier).getPath(widget.wallpaper.id) ?? widget.wallpaper.url;
    
    final file = File(localPath);
    if (file.existsSync()) {
      _videoController = VideoPlayerController.file(file);
    } else {
      _videoController = VideoPlayerController.networkUrl(Uri.parse(widget.wallpaper.url));
    }

    _videoController?.initialize().then((_) {
      if (mounted) {
        setState(() {
          _isVideoInitialized = true;
        });
        _videoController?.setLooping(true);
        _videoController?.setVolume(_isMuted ? 0.0 : 1.0);
        _videoController?.setPlaybackSpeed(_playbackSpeed);
        _videoController?.play();
      }
    });
  }

  @override
  void dispose() {
    _previewAnimationController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _applyWallpaper() async {
    final downloadsNotifier = ref.read(downloadsProvider.notifier);
    final localPath = downloadsNotifier.getPath(widget.wallpaper.id) ?? widget.wallpaper.url;

    final configMap = {
      'wallpaper_type': widget.wallpaper.type,
      'wallpaper_path': localPath,
      'blur_radius': _blurRadius,
      'ripple_enabled': _rippleEnabled,
      'effect_type': _effectType,
      'playback_speed': _playbackSpeed,
      'is_muted': _isMuted,
      'scale_type': _scaleType,
      'ripple_damping': 0.95,
      'ripple_strength': 5.0,
    };

    if (widget.wallpaper.type == 'video') {
      // Videos must use Live Wallpaper Service
      await ref.read(activeConfigProvider.notifier).saveActiveWallpaperConfig(configMap);
      await ref.read(activeConfigProvider.notifier).syncConfigToNative();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text("Applying live video! Select 'LiveWall X' in the system picker."),
            backgroundColor: AppTheme.accentRed,
          ),
        );
        await NativeWallpaperService.activateLiveWallpaper();
      }
      return;
    }

    // Images can be set either as Live Wallpaper (with ripples/effects) or as a static wallpaper directly
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return GlassCard(
          borderRadius: 24,
          bgcolor: const Color(0xFF0F0F0F).withOpacity(0.95),
          bordercolor: Colors.white10,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "Apply Wallpaper",
                style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.flash_on, color: AppTheme.accentRed),
                title: const Text("Set as Live Wallpaper", style: TextStyle(color: Colors.white)),
                subtitle: const Text("Enables fluid ripples & particle effects", style: TextStyle(color: Colors.white30, fontSize: 11)),
                onTap: () async {
                  Navigator.pop(context);
                  await ref.read(activeConfigProvider.notifier).saveActiveWallpaperConfig(configMap);
                  await ref.read(activeConfigProvider.notifier).syncConfigToNative();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Applying settings! Select 'LiveWall X' in the system picker."),
                        backgroundColor: AppTheme.accentRed,
                      ),
                    );
                    await NativeWallpaperService.activateLiveWallpaper();
                  }
                },
              ),
              const Divider(color: Colors.white10),
              ListTile(
                leading: const Icon(Icons.home, color: Colors.white70),
                title: const Text("Set Static Home Screen", style: TextStyle(color: Colors.white)),
                onTap: () async {
                  Navigator.pop(context);
                  final success = await NativeWallpaperService.setStaticWallpaper(localPath, 'home');
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(success ? "Static Home Screen wallpaper set successfully!" : "Failed to set wallpaper."),
                        backgroundColor: success ? Colors.green : Colors.redAccent,
                      ),
                    );
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.lock_outline, color: Colors.white70),
                title: const Text("Set Static Lock Screen", style: TextStyle(color: Colors.white)),
                onTap: () async {
                  Navigator.pop(context);
                  final success = await NativeWallpaperService.setStaticWallpaper(localPath, 'lock');
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(success ? "Static Lock Screen wallpaper set successfully!" : "Failed to set wallpaper."),
                        backgroundColor: success ? Colors.green : Colors.redAccent,
                      ),
                    );
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.mobile_screen_share, color: Colors.white70),
                title: const Text("Set Both (Home & Lock Screen)", style: TextStyle(color: Colors.white)),
                onTap: () async {
                  Navigator.pop(context);
                  final success = await NativeWallpaperService.setStaticWallpaper(localPath, 'both');
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(success ? "Static wallpapers applied successfully!" : "Failed to set wallpapers."),
                        backgroundColor: success ? Colors.green : Colors.redAccent,
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final localPath = ref.read(downloadsProvider.notifier).getPath(widget.wallpaper.id);
    
    final ImageProvider imgProvider;
    if (localPath != null && widget.wallpaper.type == 'image') {
      imgProvider = FileImage(File(localPath));
    } else {
      imgProvider = NetworkImage(widget.wallpaper.thumbnailUrl);
    }

    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        elevation: 0,
        title: const Text(
          "WALLPAPER EDITOR",
          style: TextStyle(letterSpacing: 2, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.pop(),
        ),
      ),
      body: Column(
        children: [
          // Live Preview Area (fits top half)
          Expanded(
            flex: 5,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 12.0),
              child: Center(
                child: AspectRatio(
                  aspectRatio: 9 / 18.5, // Screen Mockup ratio
                  child: Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(36),
                      boxShadow: [
                        BoxShadow(
                          color: AppTheme.accentRed.withOpacity(0.08),
                          blurRadius: 30,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(32),
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.black,
                          border: Border.all(color: Colors.white12, width: 2),
                        ),
                        child: GestureDetector(
                          onTapDown: (details) {
                            if (_rippleEnabled && widget.wallpaper.type == 'image') {
                              setState(() {
                                _previewRipples.add(PreviewRipple(details.localPosition, DateTime.now()));
                              });
                            }
                          },
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // Base Wallpaper background (image or video)
                              widget.wallpaper.type == 'video'
                                  ? (_isVideoInitialized
                                      ? FittedBox(
                                          fit: _scaleType == 'fill'
                                              ? BoxFit.cover
                                              : _scaleType == 'fit'
                                                  ? BoxFit.contain
                                                  : _scaleType == 'stretch'
                                                      ? BoxFit.fill
                                                      : BoxFit.none,
                                          child: SizedBox(
                                            width: _videoController!.value.size.width,
                                            height: _videoController!.value.size.height,
                                            child: VideoPlayer(_videoController!),
                                          ),
                                        )
                                      : const Center(child: CircularProgressIndicator(color: AppTheme.accentRed)))
                                  : ImageFiltered(
                                      imageFilter: ImageFilter.blur(
                                        sigmaX: _blurRadius / 5.0,
                                        sigmaY: _blurRadius / 5.0,
                                      ),
                                      child: Image(
                                        image: imgProvider,
                                        fit: _scaleType == 'fill'
                                            ? BoxFit.cover
                                            : _scaleType == 'fit'
                                                ? BoxFit.contain
                                                : _scaleType == 'stretch'
                                                    ? BoxFit.fill
                                                    : BoxFit.none,
                                      ),
                                    ),
                              
                              // Real-Time Animated Ripples & Particles Painter
                              AnimatedBuilder(
                                animation: _previewAnimationController,
                                builder: (context, child) {
                                  final now = DateTime.now();
                                  // Keep only active ripples
                                  _previewRipples.removeWhere((r) => now.difference(r.startTime).inMilliseconds > 800);

                                  return Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      if (_rippleEnabled && _previewRipples.isNotEmpty)
                                        ..._previewRipples.map((ripple) {
                                          final age = now.difference(ripple.startTime).inMilliseconds / 800.0;
                                          return CustomPaint(
                                            painter: RipplePreviewPainter(center: ripple.position, progress: age),
                                          );
                                        }),
                                      if (_effectType != 'none')
                                        CustomPaint(
                                          painter: ParticlePreviewPainter(
                                            type: _effectType,
                                            time: _previewAnimationController.value * 60.0,
                                          ),
                                        ),
                                    ],
                                  );
                                },
                              ),
                              
                              // Interactive Tag Overlay
                              Positioned(
                                top: 16,
                                left: 0,
                                right: 0,
                                child: Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.black.withOpacity(0.75),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(color: Colors.white12),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 6,
                                          height: 6,
                                          decoration: const BoxDecoration(
                                            color: Colors.greenAccent,
                                            shape: BoxShape.circle,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Text(
                                          _rippleEnabled ? "Touch screen to ripple" : "Interactive Live Preview",
                                          style: const TextStyle(color: Colors.white70, fontSize: 10, fontWeight: FontWeight.bold),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          
          // Editor Controls Area (fits bottom half)
          Expanded(
            flex: 6,
            child: GlassCard(
              borderRadius: 36,
              bgcolor: const Color(0xFF0F0F0F).withOpacity(0.92),
              bordercolor: Colors.white.withOpacity(0.08),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          "Customization Engine",
                          style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppTheme.accentRed.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppTheme.accentRed.withOpacity(0.2)),
                          ),
                          child: Text(
                            widget.wallpaper.type.toUpperCase(),
                            style: const TextStyle(color: AppTheme.accentRed, fontSize: 10, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    
                    // Gaussian Glass Blur
                    if (widget.wallpaper.type == 'image') ...[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text("Frosted Glass Blur", style: TextStyle(color: Colors.white70, fontSize: 14)),
                              Text("$_blurRadius%", style: const TextStyle(color: AppTheme.accentRed, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          Slider(
                            value: _blurRadius.toDouble(),
                            min: 0,
                            max: 100,
                            divisions: 100,
                            activeColor: AppTheme.accentRed,
                            inactiveColor: Colors.grey[900],
                            onChanged: (val) {
                              setState(() {
                                _blurRadius = val.toInt();
                              });
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],

                    // Particle Overlays
                    const Text("Ambient Particle Overlays", style: TextStyle(color: Colors.white70, fontSize: 14)),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: ['none', 'rain', 'snow', 'fireflies', 'matrix'].map((effect) {
                          final isSelected = _effectType == effect;
                          return Padding(
                            padding: const EdgeInsets.only(right: 8.0),
                            child: ChoiceChip(
                              label: Text(effect == 'none' ? 'None' : effect.toUpperCase()),
                              selected: isSelected,
                              selectedColor: AppTheme.accentRed,
                              backgroundColor: Colors.grey[900],
                              labelStyle: TextStyle(
                                color: isSelected ? Colors.white : Colors.white60,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                              onSelected: (selected) {
                                if (selected) {
                                  setState(() {
                                    _effectType = effect;
                                  });
                                }
                              },
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 16),
                    
                    // Scale Alignment
                    const Text("Scale Alignment", style: TextStyle(color: Colors.white70, fontSize: 14)),
                    const SizedBox(height: 10),
                    Row(
                      children: ['fill', 'fit', 'stretch'].map((scale) {
                        final isSelected = _scaleType == scale;
                        String labelText = 'FILL (CROP)';
                        if (scale == 'fit') labelText = 'FIT';
                        if (scale == 'stretch') labelText = 'STRETCH';
                        
                        return Padding(
                          padding: const EdgeInsets.only(right: 8.0),
                          child: ChoiceChip(
                            label: Text(labelText),
                            selected: isSelected,
                            selectedColor: AppTheme.accentRed,
                            backgroundColor: Colors.grey[900],
                            labelStyle: TextStyle(
                              color: isSelected ? Colors.white : Colors.white60,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                            onSelected: (selected) {
                              if (selected) {
                                setState(() {
                                  _scaleType = scale;
                                });
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 16),
                    
                    // Video specific controls
                    if (widget.wallpaper.type == 'video') ...[
                      const Divider(color: Colors.white10),
                      const SizedBox(height: 8),
                      
                      // Mute Switch
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text("Mute Wallpaper Audio", style: TextStyle(color: Colors.white70, fontSize: 14)),
                        value: _isMuted,
                        activeColor: AppTheme.accentRed,
                        onChanged: (val) {
                          setState(() {
                            _isMuted = val;
                            _videoController?.setVolume(val ? 0.0 : 1.0);
                          });
                        },
                      ),
                      
                      // Playback Speed Slider
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text("Playback Velocity", style: TextStyle(color: Colors.white70, fontSize: 14)),
                              Text("${_playbackSpeed.toStringAsFixed(1)}x", style: const TextStyle(color: AppTheme.accentRed, fontWeight: FontWeight.bold)),
                            ],
                          ),
                          Slider(
                            value: _playbackSpeed,
                            min: 0.5,
                            max: 2.0,
                            divisions: 3,
                            activeColor: AppTheme.accentRed,
                            inactiveColor: Colors.grey[900],
                            onChanged: (val) {
                              setState(() {
                                _playbackSpeed = val;
                                _videoController?.setPlaybackSpeed(val);
                              });
                            },
                          ),
                        ],
                      ),
                    ] else ...[
                      // Image specific controls - Ripples!
                      const Divider(color: Colors.white10),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text("Liquid Fluid Dynamics", style: TextStyle(color: Colors.white70, fontSize: 14)),
                        subtitle: const Text("Simulate interactive surface water ripples", style: TextStyle(color: Colors.white30, fontSize: 11)),
                        value: _rippleEnabled,
                        activeColor: AppTheme.accentRed,
                        onChanged: (val) {
                          setState(() {
                            _rippleEnabled = val;
                          });
                        },
                      ),
                    ],
                    
                    const SizedBox(height: 28),
                    
                    // Apply Button
                    Row(
                      children: [
                        Expanded(
                          child: GlassButton(
                            onTap: _applyWallpaper,
                            glowColor: AppTheme.accentRed,
                            child: const Text(
                              "APPLY LIVE WALLPAPER",
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- Dynamic Ripple Preview Custom Painter ---
class RipplePreviewPainter extends CustomPainter {
  final Offset center;
  final double progress;
  RipplePreviewPainter({required this.center, required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final opacity = (1.0 - progress).clamp(0.0, 1.0);
    final radius = progress * 60.0;
    
    final paint = Paint()
      ..color = Colors.white.withOpacity(opacity * 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.drawCircle(center, radius, paint);
    
    paint.color = Colors.white.withOpacity(opacity * 0.15);
    paint.strokeWidth = 4.0;
    canvas.drawCircle(center, radius * 1.3, paint);
  }

  @override
  bool shouldRepaint(covariant RipplePreviewPainter oldDelegate) => 
      oldDelegate.center != center || oldDelegate.progress != progress;
}

// --- Dynamic Particles Preview Custom Painter ---
class ParticlePreviewPainter extends CustomPainter {
  final String type;
  final double time;
  ParticlePreviewPainter({required this.type, required this.time});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..isAntiAlias = true;
    
    for (int i = 0; i < 15; i++) {
      final startX = (i * 0.07 + 0.03) * size.width;
      final startY = (i * 0.06 + 0.05) * size.height;
      
      if (type == 'rain') {
        final speed = 400.0 + (i % 3) * 100.0;
        final py = (startY + time * speed) % size.height;
        final px = (startX - (time * speed * 0.1)) % size.width;
        
        paint.color = const Color(0x66B0D2FF);
        paint.strokeWidth = 1.5;
        canvas.drawLine(Offset(px, py), Offset(px - 2, py + 12), paint);
      } else if (type == 'snow') {
        final speed = 60.0 + (i % 4) * 20.0;
        final py = (startY + time * speed) % size.height;
        final sway = sin(time * 2.0 + i) * 15.0;
        final px = (startX + sway) % size.width;
        
        paint.color = Colors.white.withOpacity(0.5);
        canvas.drawCircle(Offset(px, py), 3.0 + (i % 3), paint);
      } else if (type == 'fireflies') {
        final speed = 30.0 + (i % 3) * 10.0;
        final py = (startY - time * speed) % size.height;
        final sway = cos(time * 1.5 + i) * 20.0;
        final px = (startX + sway) % size.width;
        
        final blink = (sin(time * 3.0 + i) + 1.0) / 2.0;
        final opacity = 0.2 + blink * 0.6;
        
        paint.color = const Color(0xFFFFCC00).withOpacity(opacity);
        canvas.drawCircle(Offset(px, py), 4.0, paint);
        
        paint.color = const Color(0xFFFF9900).withOpacity(opacity * 0.3);
        canvas.drawCircle(Offset(px, py), 10.0, paint);
      } else if (type == 'matrix') {
        final speed = 120.0 + (i % 3) * 50.0;
        final py = (startY + time * speed) % size.height;
        final px = (startX) % size.width;
        
        final charIndex = ((time * 10).toInt() + i) % 10;
        final char = charIndex.toString();
        
        final textPainter = TextPainter(
          text: TextSpan(
            text: char, 
            style: const TextStyle(color: Color(0xFF00FF66), fontSize: 11, fontFamily: 'monospace', fontWeight: FontWeight.bold)
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        textPainter.paint(canvas, Offset(px, py));
      }
    }
  }

  @override
  bool shouldRepaint(covariant ParticlePreviewPainter oldDelegate) => 
      oldDelegate.type != type || oldDelegate.time != time;
}

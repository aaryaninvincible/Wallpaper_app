import 'package:flutter/material.dart';
import 'glass_card.dart';

class GlassButton extends StatefulWidget {
  final Widget child;
  final VoidCallback onTap;
  final double borderRadius;
  final Color? glowColor;
  final bool animate;

  const GlassButton({
    Key? key,
    required this.child,
    required this.onTap,
    this.borderRadius = 16.0,
    this.glowColor,
    this.animate = true,
  }) : super(key: key);

  @override
  State<GlassButton> createState() => _GlassButtonState();
}

class _GlassButtonState extends State<GlassButton> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTapDown: (_) => widget.animate ? _controller.forward() : null,
      onTapUp: (_) {
        if (widget.animate) _controller.reverse();
        widget.onTap();
      },
      onTapCancel: () => widget.animate ? _controller.reverse() : null,
      child: ScaleTransition(
        scale: _scaleAnimation,
        child: GlassCard(
          borderRadius: widget.borderRadius,
          bgcolor: const Color(0x1AFFFFFF), // Slightly more opaque white
          bordercolor: widget.glowColor?.withOpacity(0.4) ?? const Color(0x33FFFFFF),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          child: Center(child: widget.child),
        ),
      ),
    );
  }
}

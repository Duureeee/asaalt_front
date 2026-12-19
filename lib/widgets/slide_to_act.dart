import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../theme.dart';

/// Drag the thumb to the end to confirm ("Гулсуулж асаах").
class SlideToAct extends StatefulWidget {
  const SlideToAct({
    super.key,
    required this.label,
    required this.onSubmit,
    this.icon = LucideIcons.power,
    this.color = AppColors.accent,
    this.dark = true,
    this.height = 60,
  });
  final String label;
  final IconData icon;
  final Color color;

  /// Glassy dark track over photos; a plain card-coloured one otherwise.
  final bool dark;
  final double height;
  final VoidCallback onSubmit;

  @override
  State<SlideToAct> createState() => _SlideToActState();
}

class _SlideToActState extends State<SlideToAct>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pos = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  void _end() {
    if (_pos.value > 0.85) {
      HapticFeedback.heavyImpact();
      widget.onSubmit();
      _pos.animateTo(1).then((_) => _pos.animateBack(0));
    } else {
      _pos.animateBack(0, curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.height;
    final onThumb = widget.color == AppColors.accent
        ? AppColors.onAccent
        : Colors.white;
    return LayoutBuilder(
      builder: (context, c) {
        final travel = c.maxWidth - h;
        return GestureDetector(
          onHorizontalDragUpdate: (d) =>
              _pos.value = (_pos.value + d.delta.dx / travel).clamp(0, 1),
          onHorizontalDragEnd: (_) => _end(),
          child: AnimatedBuilder(
            animation: _pos,
            builder: (_, _) => Container(
              width: c.maxWidth,
              height: h,
              decoration: BoxDecoration(
                color: widget.dark
                    ? Colors.black.withValues(alpha: 0.45)
                    : AppColors.dark,
                borderRadius: BorderRadius.circular(h / 2),
                border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
              ),
              child: Stack(
                children: [
                  // Fill behind the thumb.
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: h + travel * _pos.value,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: widget.color.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(h / 2),
                      ),
                    ),
                  ),
                  Positioned.fill(
                    child: Opacity(
                      opacity: (1 - _pos.value * 1.6).clamp(0, 1),
                      child: Row(
                        children: [
                          SizedBox(width: h),
                          Expanded(
                            child: Text(
                              widget.label,
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppColors.text,
                                fontSize: 14.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.only(right: 18),
                            child: Icon(
                              LucideIcons.chevronsRight,
                              size: 18,
                              color: Colors.white.withValues(alpha: 0.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: travel * _pos.value,
                    child: Container(
                      width: h,
                      height: h,
                      padding: const EdgeInsets.all(5),
                      child: Container(
                        decoration: BoxDecoration(
                          color: widget.color,
                          gradient: widget.color == AppColors.accent
                              ? kAccentGradient
                              : null,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: widget.color.withValues(alpha: 0.5),
                              blurRadius: 14,
                            ),
                          ],
                        ),
                        child: Icon(widget.icon, color: onThumb, size: 20),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

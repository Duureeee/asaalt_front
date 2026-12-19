import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme.dart';

/// Drag the thumb to the end to confirm (Ford/Viper-style "slide to start").
class SlideToAct extends StatefulWidget {
  const SlideToAct({
    super.key,
    required this.label,
    required this.onSubmit,
    this.icon = Icons.power_settings_new,
    this.color = AppColors.accent,
    this.dark = true,
  });
  final String label;
  final IconData icon;
  final Color color;

  /// Dark track for dark screens; light grey track on white cards.
  final bool dark;
  final VoidCallback onSubmit;

  @override
  State<SlideToAct> createState() => _SlideToActState();
}

class _SlideToActState extends State<SlideToAct>
    with SingleTickerProviderStateMixin {
  static const _height = 64.0;
  late final AnimationController _pos = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  );

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  void _end(double travel) {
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
    return LayoutBuilder(
      builder: (context, c) {
        final travel = c.maxWidth - _height;
        return GestureDetector(
          onHorizontalDragUpdate: (d) =>
              _pos.value = (_pos.value + d.delta.dx / travel).clamp(0, 1),
          onHorizontalDragEnd: (_) => _end(travel),
          child: AnimatedBuilder(
            animation: _pos,
            builder: (_, _) => Container(
              height: _height,
              decoration: BoxDecoration(
                color: widget.dark
                    ? AppColors.darkSurface
                    : AppColors.background,
                borderRadius: BorderRadius.circular(_height / 2),
                border: Border.all(
                  color: widget.dark ? Colors.white12 : AppColors.divider,
                ),
              ),
              child: Stack(
                children: [
                  // Fill behind the thumb.
                  Container(
                    width: _height + travel * _pos.value,
                    decoration: BoxDecoration(
                      color: widget.color.withValues(alpha: 0.35),
                      borderRadius: BorderRadius.circular(_height / 2),
                    ),
                  ),
                  Center(
                    child: Opacity(
                      opacity: (1 - _pos.value * 1.6).clamp(0, 1),
                      child: Padding(
                        padding: const EdgeInsets.only(left: _height * 0.6),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              widget.label,
                              style: TextStyle(
                                color: widget.dark
                                    ? Colors.white70
                                    : AppColors.text,
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.keyboard_double_arrow_right,
                              color: widget.dark
                                  ? Colors.white38
                                  : AppColors.muted,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: travel * _pos.value,
                    child: Container(
                      width: _height,
                      height: _height,
                      padding: const EdgeInsets.all(5),
                      child: Container(
                        decoration: BoxDecoration(
                          color: widget.color,
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: widget.color.withValues(alpha: 0.5),
                              blurRadius: 12,
                            ),
                          ],
                        ),
                        child: Icon(widget.icon, color: Colors.white),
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

import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../theme.dart';

/// The car picture: the user's own photo when set, otherwise the default
/// top-down car. A soft glow behind it shows state: green while the engine
/// runs, red when a door/hood/trunk is open.
class CarDiagram extends StatelessWidget {
  const CarDiagram({
    super.key,
    required this.hoodOpen,
    required this.doorsOpen,
    required this.trunkOpen,
    required this.engineOn,
    this.photo,
    this.height = 200,
  });
  final bool hoodOpen;
  final bool doorsOpen;
  final bool trunkOpen;
  final bool engineOn;
  final Uint8List? photo;
  final double height;

  @override
  Widget build(BuildContext context) {
    final open = hoodOpen || doorsOpen || trunkOpen;
    // Engine running wins over an open panel for the glow colour.
    final glow = engineOn
        ? AppColors.accent
        : open
        ? AppColors.red
        : null;
    final photo = this.photo;
    return SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween(end: glow == null ? 0.0 : 1.0),
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOut,
            builder: (_, t, _) => IgnorePointer(
              child: Container(
                width: height * (photo == null ? 0.6 : 1.2),
                height: height * 0.6,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(height),
                  boxShadow: [
                    if (glow != null)
                      BoxShadow(
                        color: glow.withValues(alpha: 0.32 * t),
                        blurRadius: 46,
                        spreadRadius: 8,
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (photo == null)
            Image.asset(
              'assets/car_top.png',
              height: height,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
            )
          else
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: height * 1.6),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(kRadius),
                child: Image.memory(
                  photo,
                  height: height,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  gaplessPlayback: true,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

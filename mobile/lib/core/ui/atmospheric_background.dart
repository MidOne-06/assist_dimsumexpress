import 'dart:ui';

import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Fondo ambiental ligero: aporta profundidad sin convertir cada tarjeta en
/// glassmorphism ni penalizar el rendimiento de dispositivos medios.
class AtmosphericBackground extends StatelessWidget {
  const AtmosphericBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final background = dark ? AppColors.background : const Color(0xfff7f9fc);
    final mid = dark ? const Color(0xff172a3c) : const Color(0xfff2f6fb);
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [background, mid, background],
            ),
          ),
        ),
        Positioned(
          left: -100,
          bottom: 80,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 64, sigmaY: 64),
            child: Container(
              width: 240,
              height: 240,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color:
                    (dark ? const Color(0xff35566c) : const Color(0xff91acce))
                        .withValues(alpha: dark ? .18 : .04),
              ),
            ),
          ),
        ),
        Positioned(
          top: -100,
          right: -100,
          child: ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 48, sigmaY: 48),
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: dark ? const Color(0x331d5d73) : const Color(0x09a0bad6),
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}

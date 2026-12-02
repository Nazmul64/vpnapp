import 'package:flutter/material.dart';

class MkLogoWidget extends StatelessWidget {
  final double size;
  final bool withGlow;
  final BorderRadius? borderRadius;

  const MkLogoWidget({
    super.key,
    this.size = 40,
    this.withGlow = false,
    this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final radius = borderRadius ?? BorderRadius.circular(size * 0.22);

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: withGlow
            ? [
                BoxShadow(
                  color: const Color(0xFF00E676).withValues(alpha: 0.45),
                  blurRadius: size * 0.25,
                  spreadRadius: 1.5,
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: Image.asset(
          'assets/images/app_logo.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              color: const Color(0xFF0D1B2A),
              alignment: Alignment.center,
              child: Text(
                'MK',
                style: TextStyle(
                  color: const Color(0xFF00E676),
                  fontSize: size * 0.4,
                  fontWeight: FontWeight.w900,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Backward compatibility aliases
typedef XjLogoWidget = MkLogoWidget;
typedef MkTunnelLogoWidget = MkLogoWidget;

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';

class DashboardBackground extends StatelessWidget {
  final Widget child;

  const DashboardBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      children: [
        // 1. Base Background Color
        Container(
          color: isDark ? AppTheme.darkBackground : AppTheme.lightBackground,
        ),

        // 2. Aura Decor (Gradient Blobs) - Increased Opacity for Visibility
        Positioned(
          top: -100.h,
          right: -50.w,
          child: _buildAuraBlob(
            color: AppTheme.primaryColor.withValues(alpha: isDark ? 0.25 : 0.15),
            size: 400.r,
          ),
        ),
        Positioned(
          bottom: 100.h,
          left: -80.w,
          child: _buildAuraBlob(
            color: AppTheme.secondaryColor.withValues(alpha: isDark ? 0.2 : 0.12),
            size: 350.r,
          ),
        ),

        // 3. Motif Pattern (Dots/Grid) - Increased Opacity to 0.1
        Positioned.fill(
          child: CustomPaint(
            painter: _BackgroundPatternPainter(
              color: isDark ? Colors.white.withValues(alpha: 0.08) : Colors.black.withValues(alpha: 0.06),
            ),
          ),
        ),

        // 4. Additional Decor: Aesthetic Lines
        Positioned(
          top: 200.h,
          right: -20.w,
          child: Transform.rotate(
            angle: -0.5,
            child: Container(
              width: 2.w,
              height: 150.h,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    AppTheme.primaryColor.withValues(alpha: 0),
                    AppTheme.primaryColor.withValues(alpha: 0.2),
                    AppTheme.primaryColor.withValues(alpha: 0),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),
          ),
        ),

        // 5. Actual Page Content
        child,
      ],
    );
  }

  Widget _buildAuraBlob({required Color color, required double size}) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: RadialGradient(
          colors: [
            color,
            color.withValues(alpha: 0),
          ],
        ),
      ),
    );
  }
}

class _BackgroundPatternPainter extends CustomPainter {
  final Color color;

  _BackgroundPatternPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1.0
      ..style = PaintingStyle.fill;

    // Premium Dot Grid
    const double spacing = 40.0;
    const double dotSize = 1.2;

    for (double x = 20; x < size.width; x += spacing) {
      for (double y = 20; y < size.height; y += spacing) {
        // Subtle offset for a more dynamic look
        canvas.drawCircle(Offset(x, y), dotSize, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

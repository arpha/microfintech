import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({super.key});

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage>
    with TickerProviderStateMixin {
  final _pageController = PageController();
  int _currentPage = 0;

  late AnimationController _backgroundController;
  late AnimationController _floatingController;
  late AnimationController _pulseController;

  final List<_OnboardingData> _pages = [
    _OnboardingData(
      icon: Icons.groups_rounded,
      title: 'Selamat Datang!',
      description:
          'Kelola grup Anda dengan mudah.\nSatu aplikasi untuk semua kebutuhan grup.',
      primaryColor: const Color(0xFF6366F1),
      secondaryColor: const Color(0xFF8B5CF6),
      gradientColors: [
        const Color(0xFF6366F1),
        const Color(0xFF8B5CF6),
        const Color(0xFFA855F7),
      ],
    ),
    _OnboardingData(
      icon: Icons.payments_rounded,
      title: 'Kelola Iuran',
      description:
          'Bayar iuran bulanan dengan mudah.\nPantau riwayat pembayaran kapan saja.',
      primaryColor: const Color(0xFF10B981),
      secondaryColor: const Color(0xFF059669),
      gradientColors: [
        const Color(0xFF10B981),
        const Color(0xFF059669),
        const Color(0xFF047857),
      ],
    ),
    _OnboardingData(
      icon: Icons.notifications_active_rounded,
      title: 'Tetap Terhubung',
      description:
          'Terima pengumuman penting langsung.\nTombol darurat untuk keadaan mendesak.',
      primaryColor: const Color(0xFFF59E0B),
      secondaryColor: const Color(0xFFEA580C),
      gradientColors: [
        const Color(0xFFF59E0B),
        const Color(0xFFF97316),
        const Color(0xFFEA580C),
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _backgroundController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();

    _floatingController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat(reverse: true);
  }

  Future<void> _finishOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('has_seen_onboarding', true);
    if (mounted) {
      context.go('/login');
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _backgroundController.dispose();
    _floatingController.dispose();
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentPageData = _pages[_currentPage];

    return Scaffold(
      body: AnimatedBuilder(
        animation: _backgroundController,
        builder: (context, child) {
          return Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(0xFF0F172A),
                        const Color(0xFF1E293B),
                        Color.lerp(
                          const Color(0xFF1E293B),
                          currentPageData.primaryColor.withOpacity(0.3),
                          0.3,
                        )!,
                      ]
                    : [
                        Colors.white,
                        currentPageData.primaryColor.withOpacity(0.05),
                        currentPageData.secondaryColor.withOpacity(0.1),
                      ],
              ),
            ),
            child: child,
          );
        },
        child: Stack(
          children: [
            // Floating particles
            ...List.generate(6, (index) => _buildFloatingParticle(index)),

            // Main content
            SafeArea(
              child: Column(
                children: [
                  // Skip button with glassmorphism
                  Padding(
                    padding: EdgeInsets.all(16.w),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        // Logo/Brand indicator
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 6.h,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                currentPageData.primaryColor.withOpacity(0.2),
                                currentPageData.secondaryColor.withOpacity(0.1),
                              ],
                            ),
                            borderRadius: BorderRadius.circular(20.r),
                            border: Border.all(
                              color: currentPageData.primaryColor.withOpacity(0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.account_balance_wallet_rounded,
                                size: 16.sp,
                                color: currentPageData.primaryColor,
                              ),
                              SizedBox(width: 6.w),
                              Text(
                                'Guyub',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w600,
                                  color: currentPageData.primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Skip button
                        TextButton(
                          onPressed: _finishOnboarding,
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16.w,
                              vertical: 8.h,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Lewati',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: isDark
                                      ? Colors.grey[400]
                                      : Colors.grey[600],
                                ),
                              ),
                              SizedBox(width: 4.w),
                              Icon(
                                Icons.arrow_forward_ios_rounded,
                                size: 12.sp,
                                color: isDark
                                    ? Colors.grey[400]
                                    : Colors.grey[600],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Page content
                  Expanded(
                    child: PageView.builder(
                      controller: _pageController,
                      itemCount: _pages.length,
                      onPageChanged: (index) =>
                          setState(() => _currentPage = index),
                      itemBuilder: (context, index) {
                        final page = _pages[index];
                        return _buildOnboardingContent(page, isDark);
                      },
                    ),
                  ),

                  // Bottom section
                  _buildBottomSection(isDark, currentPageData),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingParticle(int index) {
    final random = math.Random(index);
    final size = (random.nextDouble() * 80 + 40).w;
    final startX = random.nextDouble() * 400;
    final startY = random.nextDouble() * 800;

    return AnimatedBuilder(
      animation: _floatingController,
      builder: (context, child) {
        final offset = math.sin(_floatingController.value * math.pi * 2 + index) * 20;
        return Positioned(
          left: startX + offset,
          top: startY + offset * 0.5,
          child: Opacity(
            opacity: 0.1 + (random.nextDouble() * 0.1),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    _pages[_currentPage].primaryColor.withOpacity(0.3),
                    _pages[_currentPage].primaryColor.withOpacity(0.0),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildOnboardingContent(_OnboardingData page, bool isDark) {
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Animated icon container
            AnimatedBuilder(
              animation: _pulseController,
              builder: (context, child) {
                final scale = 1.0 + (_pulseController.value * 0.05);
                return Transform.scale(
                  scale: scale,
                  child: child,
                );
              },
              child: Container(
                width: 140.w,
                height: 140.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: page.gradientColors,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: page.primaryColor.withOpacity(0.4),
                      blurRadius: 30,
                      spreadRadius: 0,
                      offset: const Offset(0, 10),
                    ),
                    BoxShadow(
                      color: page.secondaryColor.withOpacity(0.2),
                      blurRadius: 50,
                      spreadRadius: 5,
                      offset: const Offset(0, 15),
                    ),
                  ],
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    // Inner glow effect
                    Container(
                      width: 120.w,
                      height: 120.w,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: Colors.white.withOpacity(0.3),
                          width: 2,
                        ),
                      ),
                    ),
                    // Icon
                    Icon(
                      page.icon,
                      size: 60.sp,
                      color: Colors.white,
                    ),
                  ],
                ),
              ),
            ),

            SizedBox(height: 40.h),

            // Glassmorphism card for text content
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: 20.w,
                vertical: 24.h,
              ),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withOpacity(0.05)
                    : Colors.white.withOpacity(0.7),
                borderRadius: BorderRadius.circular(24.r),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withOpacity(0.1)
                      : page.primaryColor.withOpacity(0.2),
                ),
                boxShadow: [
                  BoxShadow(
                    color: page.primaryColor.withOpacity(0.1),
                    blurRadius: 30,
                    spreadRadius: 0,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Title with gradient
                  ShaderMask(
                    shaderCallback: (bounds) => LinearGradient(
                      colors: page.gradientColors,
                    ).createShader(bounds),
                    child: Text(
                      page.title,
                      style: TextStyle(
                        fontSize: 28.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),

                  SizedBox(height: 12.h),

                  // Description
                  Text(
                    page.description,
                    style: TextStyle(
                      fontSize: 15.sp,
                      color: isDark ? Colors.grey[300] : Colors.grey[700],
                      height: 1.5,
                      letterSpacing: 0.2,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomSection(bool isDark, _OnboardingData currentPageData) {
    return Container(
      padding: EdgeInsets.fromLTRB(24.w, 20.h, 24.w, 32.h),
      child: Column(
        children: [
          // Premium dots indicator
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_pages.length, (index) {
              final isActive = _currentPage == index;
              return AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                curve: Curves.easeOutCubic,
                margin: EdgeInsets.symmetric(horizontal: 4.w),
                width: isActive ? 32.w : 10.w,
                height: 10.h,
                decoration: BoxDecoration(
                  gradient: isActive
                      ? LinearGradient(
                          colors: currentPageData.gradientColors,
                        )
                      : null,
                  color: isActive
                      ? null
                      : (isDark ? Colors.grey[700] : Colors.grey.shade300),
                  borderRadius: BorderRadius.circular(5.r),
                  boxShadow: isActive
                      ? [
                          BoxShadow(
                            color:
                                currentPageData.primaryColor.withOpacity(0.4),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ]
                      : null,
                ),
              );
            }),
          ),

          SizedBox(height: 28.h),

          // Premium action button
          Container(
            width: double.infinity,
            height: 58.h,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: currentPageData.gradientColors,
              ),
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: currentPageData.primaryColor.withOpacity(0.4),
                  blurRadius: 20,
                  spreadRadius: 0,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: () {
                  if (_currentPage < _pages.length - 1) {
                    _pageController.nextPage(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutCubic,
                    );
                  } else {
                    _finishOnboarding();
                  }
                },
                borderRadius: BorderRadius.circular(16.r),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 24.w),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _currentPage < _pages.length - 1
                            ? 'Lanjut'
                            : 'Mulai Sekarang',
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                      ),
                      SizedBox(width: 10.w),
                      AnimatedRotation(
                        turns: _currentPage < _pages.length - 1 ? 0 : 0.5,
                        duration: const Duration(milliseconds: 300),
                        child: Container(
                          padding: EdgeInsets.all(6.w),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            _currentPage < _pages.length - 1
                                ? Icons.arrow_forward_rounded
                                : Icons.check_rounded,
                            size: 18.sp,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          SizedBox(height: 16.h),

          // Page indicator text
          Text(
            '${_currentPage + 1} dari ${_pages.length}',
            style: TextStyle(
              fontSize: 12.sp,
              color: isDark ? Colors.grey[500] : Colors.grey[500],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingData {
  final IconData icon;
  final String title;
  final String description;
  final Color primaryColor;
  final Color secondaryColor;
  final List<Color> gradientColors;

  _OnboardingData({
    required this.icon,
    required this.title,
    required this.description,
    required this.primaryColor,
    required this.secondaryColor,
    required this.gradientColors,
  });
}

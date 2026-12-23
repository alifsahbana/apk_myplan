import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/motion_system.dart';
import '../theme/app_theme.dart';

/// Splash Screen MyPlan berdasarkan referensi visual resmi:
/// - Background putih bersih dengan aksen gelombang cyan-biru lembut (#2087D5)
/// - Ikon MyPlan di tengah (Fade + Scale)
/// - Wordmark MyPlan (Fade In)
/// - Tagline "Smart Planning, Simplified." (Delayed Fade In)
/// - Segera berpindah ke Beranda begitu inisialisasi selesai tanpa jeda buatan.
class SplashScreen extends StatefulWidget {
  final Future<void> Function()? onInitialize;

  const SplashScreen({super.key, this.onInitialize});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _bgFade;
  late final Animation<double> _iconFade;
  late final Animation<double> _iconScale;
  late final Animation<double> _titleFade;
  late final Animation<double> _taglineFade;

  bool _navigated = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 480),
    );

    _bgFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.0, 0.45, curve: AppMotion.enter),
    );
    _iconFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.05, 0.75, curve: AppMotion.enter),
    );
    _iconScale = Tween<double>(begin: 0.88, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.05, 0.80, curve: AppMotion.enter),
      ),
    );
    _titleFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.28, 0.88, curve: AppMotion.enter),
    );
    _taglineFade = CurvedAnimation(
      parent: _controller,
      curve: const Interval(0.48, 1.0, curve: AppMotion.enter),
    );

    _startSplashFlow();
  }

  Future<void> _startSplashFlow() async {
    final animFuture = _controller.forward();
    final initFuture = widget.onInitialize?.call() ?? Future<void>.value();

    await Future.wait([animFuture, initFuture]);
    if (!mounted || _navigated) return;
    _navigated = true;
    context.go('/');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    const brandSplashBlue = Color(0xFF2087D5);

    return Scaffold(
      backgroundColor: isDark ? AppColors.secondaryDarkBlue : Colors.white,
      body: FadeTransition(
        opacity: _bgFade,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Subtle bottom wave glow matching reference
            Positioned(
              left: -60,
              right: -60,
              bottom: -110,
              child: Container(
                height: 260,
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    colors: [
                      brandSplashBlue.withValues(alpha: isDark ? 0.35 : 0.12),
                      AppColors.brandCyan.withValues(alpha: isDark ? 0.18 : 0.06),
                      Colors.transparent,
                    ],
                    radius: 0.9,
                  ),
                ),
              ),
            ),

            // Centered Branding
            SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Logo Icon (Fade + Scale)
                      FadeTransition(
                        opacity: _iconFade,
                        child: ScaleTransition(
                          scale: _iconScale,
                          child: Container(
                            width: 96,
                            height: 96,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(24),
                              boxShadow: [
                                BoxShadow(
                                  color: brandSplashBlue.withValues(alpha: 0.22),
                                  blurRadius: 24,
                                  offset: const Offset(0, 10),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(24),
                              child: Image.asset(
                                'assets/images/app_icon.png',
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Wordmark "MyPlan" (Fade In)
                      FadeTransition(
                        opacity: _titleFade,
                        child: ColorFiltered(
                          colorFilter: isDark
                              ? const ColorFilter.mode(
                                  Colors.white,
                                  BlendMode.srcIn,
                                )
                              : const ColorFilter.mode(
                                  Colors.transparent,
                                  BlendMode.dst,
                                ),
                          child: Image.asset(
                            'assets/images/wordmark_myplan.png',
                            height: 36,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),

                      // Tagline (Delayed Fade In)
                      FadeTransition(
                        opacity: _taglineFade,
                        child: Text(
                          'Smart Planning, Simplified.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w400,
                            letterSpacing: 0.2,
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.85)
                                : AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

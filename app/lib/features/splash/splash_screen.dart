import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/widgets/ln_brand_mark.dart';
import 'splash_controller.dart';

/// 1C Brass Accent Sync Splash Screen for Legacy Notebook.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen>
    with TickerProviderStateMixin {
  late final AnimationController _entranceController;
  late final AnimationController _loaderController;

  late final Animation<double> _markOpacity;
  late final Animation<double> _markScale;
  late final Animation<Offset> _markSlide;
  late final Animation<double> _textOpacity;
  late final Animation<Offset> _textSlide;

  static const _bgColor = Color(0xFF0A2E2B);
  static const _glowColor = Color(0xFF0F5D6B);
  static const _ivoryColor = Color(0xFFF8F5EE);
  static const _greenColor = Color(0xFF1F8A5B);
  static const _brassColor = Color(0xFFF2C88C);

  @override
  void initState() {
    super.initState();

    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: Brightness.light,
    ));

    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    );

    _markOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.0, 0.75, curve: Curves.easeOutCubic),
    );
    _markScale = Tween<double>(begin: 0.92, end: 1.0).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.8, curve: Curves.easeOutCubic),
      ),
    );
    _markSlide = Tween<Offset>(
      begin: const Offset(0, 0.08),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.0, 0.8, curve: Curves.easeOutCubic),
      ),
    );

    _textOpacity = CurvedAnimation(
      parent: _entranceController,
      curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
    );
    _textSlide = Tween<Offset>(
      begin: const Offset(0, 0.2),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _entranceController,
        curve: const Interval(0.22, 1.0, curve: Curves.easeOutCubic),
      ),
    );

    _loaderController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1350),
    )..repeat();

    _entranceController.forward();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(splashControllerProvider.notifier).startSplashTimer();
      }
    });
  }

  @override
  void dispose() {
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.dark,
      statusBarBrightness: Brightness.light,
    ));
    _entranceController.dispose();
    _loaderController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations = MediaQuery.of(context).disableAnimations;
    final bottomInset = MediaQuery.of(context).padding.bottom;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final markWidth = (screenWidth * 0.36).clamp(132.0, 176.0);
    final markHeight = markWidth * 0.84;

    return Scaffold(
      backgroundColor: _bgColor,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.12),
            radius: 0.72,
            colors: [
              _glowColor.withValues(alpha: 0.40),
              _bgColor,
            ],
          ),
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Centered 1C LN Mark
            AnimatedBuilder(
              animation: _entranceController,
              builder: (context, child) {
                final opacity = disableAnimations ? 1.0 : _markOpacity.value;
                final scale = disableAnimations ? 1.0 : _markScale.value;
                final offset = disableAnimations ? Offset.zero : _markSlide.value;
                return Opacity(
                  opacity: opacity,
                  child: FractionalTranslation(
                    translation: offset,
                    child: Transform.scale(
                      scale: scale,
                      child: child,
                    ),
                  ),
                );
              },
              child: LnBrandMark(
                width: markWidth,
                height: markHeight,
                lColor: _ivoryColor,
                nColor: _greenColor,
                dotColor: _brassColor,
              ),
            ),

            // Bottom Wordmark + Brass Pill Loader
            Positioned(
              bottom: 36 + bottomInset,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedBuilder(
                    animation: _entranceController,
                    builder: (context, child) {
                      final opacity = disableAnimations ? 1.0 : _textOpacity.value;
                      final offset = disableAnimations ? Offset.zero : _textSlide.value;
                      return Opacity(
                        opacity: opacity,
                        child: FractionalTranslation(
                          translation: offset,
                          child: child,
                        ),
                      );
                    },
                    child: Text(
                      'LEGACY NOTEBOOK',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 3.1,
                        color: _ivoryColor.withValues(alpha: 0.72),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: Container(
                      width: 56,
                      height: 2.5,
                      color: _ivoryColor.withValues(alpha: 0.14),
                      child: AnimatedBuilder(
                        animation: _loaderController,
                        builder: (context, _) {
                          final t = disableAnimations
                              ? 0.5
                              : Curves.easeInOut.transform(_loaderController.value);
                          return Align(
                            alignment: Alignment(-1.6 + (t * 3.2), 0),
                            child: Container(
                              width: 28,
                              height: 2.5,
                              decoration: BoxDecoration(
                                color: _brassColor,
                                borderRadius: BorderRadius.circular(99),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

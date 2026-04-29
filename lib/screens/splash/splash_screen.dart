import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../core/constants/app_colors.dart';
import '../../core/constants/app_text_styles.dart';
import '../home/home_screen.dart';
import '../onboarding/onboarding_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Timer(const Duration(seconds: 3), () async {
      final user = FirebaseAuth.instance.currentUser;
      if (!mounted) return;
      if (user != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const HomeScreen()),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const OnboardingScreen()),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: SafeArea(
        child: Stack(
          children: [
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Glowing green circle with bolt icon
                  Animate(
                    effects: [
                      FadeEffect(duration: 800.ms),
                      ScaleEffect(
                        duration: 800.ms,
                        begin: const Offset(0.7, 0.7),
                        end: const Offset(1.0, 1.0),
                      ),
                    ],
                    child: Container(
                      width: 90,
                      height: 90,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.accent.withOpacity(0.5),
                            blurRadius: 32,
                            spreadRadius: 8,
                          ),
                        ],
                        color: AppColors.surfaceLight,
                      ),
                      child: Center(
                        child: Icon(
                          Icons.bolt,
                          color: AppColors.accent,
                          size: 48,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 32),
                  // App name
                  Animate(
                    effects: [
                      SlideEffect(
                        begin: const Offset(0, 0.3),
                        end: Offset.zero,
                        duration: 600.ms,
                        delay: 400.ms,
                      ),
                      FadeEffect(duration: 600.ms, delay: 400.ms),
                    ],
                    child: Column(
                      children: [
                        Text(
                          'FitAI',
                          style: AppTextStyles.headingLarge.copyWith(
                            fontSize: 36,
                            fontWeight: FontWeight.bold,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Companion',
                          style: AppTextStyles.bodyLarge.copyWith(
                            fontFamily: 'DM Sans',
                            fontSize: 16,
                            fontWeight: FontWeight.normal,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 32),
                  // Animated loading bar
                  Animate(
                    effects: [FadeEffect(duration: 400.ms, delay: 600.ms)],
                    child: _AnimatedLoadingBar(),
                  ),
                ],
              ),
            ),
            // Bottom tagline
            Positioned(
              left: 0,
              right: 0,
              bottom: 32,
              child: Center(
                child: Text(
                  'Your Intelligent Fitness Partner',
                  style: AppTextStyles.labelText.copyWith(
                    fontFamily: 'DM Sans',
                    fontSize: 13,
                    fontWeight: FontWeight.normal,
                    color: AppColors.textSecondary,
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

class _AnimatedLoadingBar extends StatefulWidget {
  @override
  State<_AnimatedLoadingBar> createState() => _AnimatedLoadingBarState();
}

class _AnimatedLoadingBarState extends State<_AnimatedLoadingBar> {
  double _progress = 0;

  @override
  void initState() {
    super.initState();
    Future.delayed(600.ms, () {
      setState(() {
        _progress = 1;
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: 2.seconds,
      curve: Curves.easeInOut,
      width: 120,
      height: 8,
      decoration: BoxDecoration(
        color: AppColors.surfaceLight,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: _progress,
          child: Container(
            height: 8,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
    );
  }
}

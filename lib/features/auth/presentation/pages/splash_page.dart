import 'dart:math' as math;
import 'package:flutter/material.dart';

class SplashPage extends StatefulWidget {
  const SplashPage({super.key});

  @override
  State<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends State<SplashPage> with TickerProviderStateMixin {
  late AnimationController _logoPulseController;
  late AnimationController _logoRotationController;
  late AnimationController _shimmerController;
  Animation<double>? _pulseAnimation;
  Animation<double>? _rotationAnimation;
  Animation<double>? _shimmerAnimation;
  bool _isLogoPressed = false;

  @override
  void initState() {
    super.initState();
    _logoPulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2000),
    )..repeat(reverse: true);
    
    _logoRotationController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 8),
    )..repeat();
    
    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3000),
    )..repeat();
    
    _pulseAnimation = Tween<double>(
      begin: 0.95,
      end: 1.05,
    ).animate(CurvedAnimation(
      parent: _logoPulseController,
      curve: Curves.easeInOut,
    ));
    
    _rotationAnimation = Tween<double>(
      begin: 0.0,
      end: 2 * math.pi,
    ).animate(_logoRotationController);
    
    _shimmerAnimation = Tween<double>(
      begin: -2.0,
      end: 2.0,
    ).animate(CurvedAnimation(
      parent: _shimmerController,
      curve: Curves.linear,
    ));
  }

  @override
  void dispose() {
    _logoPulseController.dispose();
    _logoRotationController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    
    // Note: Navigation is handled by AppWrapper, not here
    // This page just displays the splash screen
    return Scaffold(
      body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: theme.brightness == Brightness.dark
                  ? [
                      const Color(0xFF1A1A2E),
                      const Color(0xFF16213E),
                      const Color(0xFF0F3460),
                    ]
                  : [
                      theme.primaryColor.withOpacity(0.1),
                      theme.primaryColor.withOpacity(0.05),
                      Colors.white,
                    ],
            ),
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                // Animated Logo
                _buildAnimatedLogo(theme),
                const SizedBox(height: 12),
                // App Name
                Text(
                  'StreamSync Lite',
                  style: theme.textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    letterSpacing: -0.5,
                  ),
                ),
                const SizedBox(height: 48),
                // Loading indicator
                CircularProgressIndicator(
                  valueColor: AlwaysStoppedAnimation<Color>(theme.primaryColor),
                ),
              ],
            ),
          ),
        ),
      );
  }

  Widget _buildAnimatedLogo(ThemeData theme) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeOutCubic,
      builder: (context, initialScale, child) {
        // Safety check: ensure controllers are initialized
        if (!mounted) {
          return const SizedBox.shrink();
        }
        
        return GestureDetector(
          onTapDown: (_) {
            if (mounted) {
              setState(() {
                _isLogoPressed = true;
              });
              try {
                _logoPulseController.stop();
                _logoPulseController.forward(from: 0.0);
                _logoPulseController.repeat(reverse: true);
              } catch (e) {
                // Controller not ready yet
              }
            }
          },
          onTapUp: (_) {
            if (mounted) {
              setState(() {
                _isLogoPressed = false;
              });
            }
          },
          onTapCancel: () {
            if (mounted) {
              setState(() {
                _isLogoPressed = false;
              });
            }
          },
          onLongPress: () {
            if (mounted) {
              try {
                // Trigger special animation on long press
                _logoRotationController.reset();
                _logoRotationController.forward();
              } catch (e) {
                // Controller not ready yet
              }
            }
          },
          child: (_pulseAnimation != null && _rotationAnimation != null && _shimmerAnimation != null)
              ? AnimatedBuilder(
                  animation: Listenable.merge([
                    _pulseAnimation!,
                    _rotationAnimation!,
                    _shimmerAnimation!,
                  ]),
                  builder: (context, child) {
                    final pulseScale = _pulseAnimation!.value;
                    final rotationAngle = _rotationAnimation!.value;
                    final shimmerPosition = _shimmerAnimation!.value;
                    
                    return Center(
                      child: Transform.scale(
                        scale: initialScale * (_isLogoPressed ? 0.9 : pulseScale),
                        child: Stack(
                          alignment: Alignment.center,
                          clipBehavior: Clip.none,
                          children: [
                            // Outer pulsing glow rings
                            ...List.generate(3, (index) {
                              final delay = index * 0.3;
                              // Use pulseScale normalized to 0-1 range for glow effect
                              final pulseNormalized = (pulseScale - 0.95) / (1.05 - 0.95);
                              final glowOpacity = (math.sin((pulseNormalized * 2 * math.pi) + delay) + 1) / 2;
                              return Container(
                                width: 160 + (index * 20),
                                height: 160 + (index * 20),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: RadialGradient(
                                    colors: [
                                      theme.primaryColor.withOpacity(0.2 * glowOpacity),
                                      theme.primaryColor.withOpacity(0.0),
                                    ],
                                  ),
                                ),
                              );
                            }),
                            // Rotating particle ring
                            ...List.generate(6, (index) {
                              final angle = (index * 2 * math.pi) / 6 + rotationAngle;
                              final radius = 90.0;
                              final x = radius * math.cos(angle);
                              final y = radius * math.sin(angle);
                              final pulseNormalized = (pulseScale - 0.95) / (1.05 - 0.95);
                              final particleOpacity = (math.sin(angle * 2 + pulseNormalized * 2 * math.pi) + 1) / 2;
                              
                              return Positioned(
                                left: 60 + x,
                                top: 60 + y,
                                child: Transform.scale(
                                  scale: 0.7 + (particleOpacity * 0.3),
                                  child: Container(
                                    width: 10,
                                    height: 10,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: RadialGradient(
                                        colors: [
                                          theme.primaryColor.withOpacity(0.9 * particleOpacity),
                                          theme.primaryColor.withOpacity(0.3 * particleOpacity),
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: theme.primaryColor.withOpacity(0.6 * particleOpacity),
                                          blurRadius: 12,
                                          spreadRadius: 2,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                            // Main logo container with glassmorphism
                            Container(
                              width: 120,
                              height: 120,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                gradient: LinearGradient(
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                  colors: [
                                    theme.primaryColor,
                                    theme.primaryColor.withOpacity(0.7),
                                    theme.primaryColor.withOpacity(0.9),
                                  ],
                                  stops: const [0.0, 0.5, 1.0],
                                ),
                                boxShadow: [
                                  BoxShadow(
                                    color: theme.primaryColor.withOpacity(0.6 * pulseScale),
                                    blurRadius: 30 * pulseScale,
                                    spreadRadius: 5 * pulseScale,
                                    offset: const Offset(0, 10),
                                  ),
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.2),
                                    blurRadius: 20,
                                    offset: const Offset(0, 5),
                                  ),
                                ],
                              ),
                              child: Stack(
                                children: [
                                  // Shimmer effect
                                  ClipOval(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment(shimmerPosition, -1),
                                          end: Alignment(shimmerPosition + 0.5, 1),
                                          colors: [
                                            Colors.transparent,
                                            Colors.white.withOpacity(0.3),
                                            Colors.white.withOpacity(0.5),
                                            Colors.white.withOpacity(0.3),
                                            Colors.transparent,
                                          ],
                                          stops: const [0.0, 0.3, 0.5, 0.7, 1.0],
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Glassmorphism overlay
                                  ClipOval(
                                    child: Container(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            Colors.white.withOpacity(0.3),
                                            Colors.white.withOpacity(0.0),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  // Inner shadow effect
                                  Container(
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white.withOpacity(0.3),
                                        width: 2,
                                      ),
                                    ),
                                  ),
                                  // Play icon with pulse animation
                                  Center(
                                    child: Transform.scale(
                                      scale: 0.9 + (pulseScale - 1.0) * 0.1,
                                      child: const Icon(
                                        Icons.play_circle_filled,
                                        size: 70,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                  // Ripple effect on tap
                                  if (_isLogoPressed)
                                    TweenAnimationBuilder<double>(
                                      tween: Tween(begin: 0.0, end: 1.0),
                                      duration: const Duration(milliseconds: 600),
                                      curve: Curves.easeOut,
                                      builder: (context, rippleValue, child) {
                                        return Container(
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: Colors.white.withOpacity(1 - rippleValue),
                                              width: 3 * (1 - rippleValue),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                ],
                              ),
                            ),
                            // Floating sparkles
                            ...List.generate(4, (index) {
                              final sparkleAngle = (index * 2 * math.pi) / 4 + rotationAngle * 0.5;
                              final pulseNormalized = (pulseScale - 0.95) / (1.05 - 0.95);
                              final sparkleRadius = 110.0 + (math.sin(pulseNormalized * 2 * math.pi + index) * 10);
                              final sparkleX = sparkleRadius * math.cos(sparkleAngle);
                              final sparkleY = sparkleRadius * math.sin(sparkleAngle);
                              final sparkleOpacity = (math.sin(pulseNormalized * 2 * math.pi + index) + 1) / 2;
                              
                              return Positioned(
                                left: 60 + sparkleX,
                                top: 60 + sparkleY,
                                child: Opacity(
                                  opacity: sparkleOpacity * 0.8,
                                  child: Transform.rotate(
                                    angle: sparkleAngle,
                                    child: Icon(
                                      Icons.star,
                                      size: 12,
                                      color: theme.primaryColor,
                                      shadows: [
                                        Shadow(
                                          color: theme.primaryColor.withOpacity(0.8),
                                          blurRadius: 8,
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ],
                        ),
                      ),
                    );
                  },
                )
                : Center(
                    child: Container(
                      width: 120,
                      height: 150,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            theme.primaryColor,
                            theme.primaryColor.withOpacity(0.7),
                          ],
                        ),
                      ),
                      child: const Icon(
                        Icons.play_circle_filled,
                        size: 70,
                        color: Colors.white,
                      ),
                    ),
                  ),
        );
      },
    );
  }
}

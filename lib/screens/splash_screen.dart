import 'package:flutter/material.dart';

import '../theme.dart';

/// Shown right after the native Android splash. The logo sits in exactly the same
/// spot and size as the native splash, so there is no jump. Only this splash follows
/// the phone's Light / Dark setting; the rest of the app stays light.
class SplashScreen extends StatelessWidget {
  final String? error;
  final VoidCallback? onRetry;
  const SplashScreen({super.key, this.error, this.onRetry});

  static const _logo = 128.0;

  @override
  Widget build(BuildContext context) {
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final bg = dark ? const Color(0xFF121212) : Colors.white;
        final sub = dark ? const Color(0xFFB8B8CC) : C.mute;
    final loader = dark ? const Color(0xFFA9ABFF) : C.indigo;

    return Scaffold(
      backgroundColor: bg,
      body: LayoutBuilder(
        builder: (context, box) => Stack(children: [
          // logo: dead centre, same as the native splash
          Center(
            child: Image.asset(
              'assets/splash_logo.png',
              width: _logo,
              height: _logo,
              errorBuilder: (_, __, ___) => Container(
                width: _logo,
                height: _logo,
                decoration: BoxDecoration(color: C.purpleTop, borderRadius: BorderRadius.circular(29)),
                child: const Center(child: Text('🌱', style: TextStyle(fontSize: 56))),
              ),
            ),
          ),
          // text + loader fade in just below the logo
          Positioned(
            left: 0,
            right: 0,
            top: box.maxHeight / 2 + _logo / 2 + 16,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: 1),
              duration: const Duration(milliseconds: 250),
              curve: Curves.easeOut,
              builder: (context, v, child) => Opacity(opacity: v, child: child),
              child: Column(children: [
                Text('Build habits, together', style: t(13, w: FontWeight.w700, color: sub)),
                const SizedBox(height: 22),
                if (error == null)
                  SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.6, color: loader),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 36),
                    child: Column(children: [
                      Text(error!, textAlign: TextAlign.center, style: t(12, color: C.pink)),
                      const SizedBox(height: 10),
                      if (onRetry != null)
                        GestureDetector(
                          onTap: onRetry,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                            decoration: BoxDecoration(
                              color: dark ? Colors.white : Colors.black,
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Text('Try again',
                                style: t(13, w: FontWeight.w800, color: dark ? Colors.black : Colors.white)),
                          ),
                        ),
                    ]),
                  ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }
}

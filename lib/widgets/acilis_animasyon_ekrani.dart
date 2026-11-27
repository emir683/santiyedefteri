import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../auth_gate.dart';

/// Sistem temasına (iOS & Android Koyu/Açık Mod) birebir uyumlu, 120 FPS akıcı açılış animasyonu:
/// Native LaunchScreen / SplashScreen ile sıfır renk sıçraması yaparak devralır,
/// yumuşak bir nefes alma + parıltı halkası ve sinematik genleşme ile uygulamayı açar.
class AcilisAnimasyonEkrani extends StatefulWidget {
  final VoidCallback? onAnimationComplete;
  final Duration duration;

  const AcilisAnimasyonEkrani({
    super.key,
    this.onAnimationComplete,
    this.duration = const Duration(milliseconds: 1180),
  });

  @override
  State<AcilisAnimasyonEkrani> createState() => _AcilisAnimasyonEkraniState();
}

class _AcilisAnimasyonEkraniState extends State<AcilisAnimasyonEkrani>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _fadeAnimation;
  late final Animation<double> _glowScaleAnimation;
  late final Animation<double> _glowOpacityAnimation;
  late final Animation<double> _titleOpacityAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    // 0.00 - 0.14: Native splash'ten kesintisiz devralma
    // 0.14 - 0.44: Yumuşak toparlanma ve hafif büyüme (1.0 -> 1.06 -> 0.88)
    // 0.44 - 1.00: Sinematik genleşme ile ana ekrana geçiş
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 12,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.06)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 16,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.06, end: 0.88)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 22,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.88, end: 11.5)
            .chain(CurveTween(curve: Curves.easeInExpo)),
        weight: 50,
      ),
    ]).animate(_controller);

    _glowScaleAnimation = Tween<double>(begin: 0.72, end: 1.85).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.08, 0.72, curve: Curves.easeOutCubic),
      ),
    );

    _glowOpacityAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 0.55)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 32,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.55, end: 0.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(0.0),
        weight: 26,
      ),
    ]).animate(_controller);

    _titleOpacityAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 1.0)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 24,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 24,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 22,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(0.0),
        weight: 30,
      ),
    ]).animate(_controller);

    _fadeAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.54, 0.98, curve: Curves.easeOutQuad),
      ),
    );

    _controller.forward().whenComplete(() {
      if (mounted) {
        widget.onAnimationComplete?.call();
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Sistem arayüzünün koyu/açık moduna göre dinamik açılış teması
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final isDark = platformBrightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF000000) : const Color(0xFFF8FAFC);
    final accent = isDark ? const Color(0xFF14B8A6) : const Color(0xFF0F7C86);
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final subtitleColor = isDark ? Colors.white60 : const Color(0xFF64748B);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: isDark
          ? SystemUiOverlayStyle.light.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: bgColor,
            )
          : SystemUiOverlayStyle.dark.copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: bgColor,
            ),
      child: FadeTransition(
        opacity: _fadeAnimation,
        child: Container(
          color: bgColor,
          width: double.infinity,
          height: double.infinity,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // Ortam parıltı halkası
              AnimatedBuilder(
                animation: _controller,
                builder: (_, __) {
                  return Transform.scale(
                    scale: _glowScaleAnimation.value,
                    child: Opacity(
                      opacity: _glowOpacityAnimation.value,
                      child: Container(
                        width: 190,
                        height: 190,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              accent.withValues(alpha: isDark ? 0.42 : 0.22),
                              accent.withValues(alpha: 0.0),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),

              // Merkez Logo (Koyu modda beyaz, açık modda siyah monokrom logo)
              ScaleTransition(
                scale: _scaleAnimation,
                child: SizedBox(
                  width: 112,
                  height: 112,
                  child: Image.asset(
                    'assets/spd_clean_icon.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    color: isDark ? Colors.white : Colors.black,
                    colorBlendMode: BlendMode.srcIn,
                    errorBuilder: (_, __, ___) {
                      return Image.asset(
                        'assets/notification_icon.png',
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                        color: isDark ? Colors.white : Colors.black,
                        colorBlendMode: BlendMode.srcIn,
                      );
                    },
                  ),
                ),
              ),

              // Alt marka etiketi (animasyonun ilk yarısında zarif görünür, genleşirken erir)
              Positioned(
                bottom: 56,
                left: 24,
                right: 24,
                child: FadeTransition(
                  opacity: _titleOpacityAnimation,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Şantiye Puantaj Defteri',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                          color: titleColor,
                          decoration: TextDecoration.none,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Saha Yönetimi & Akıllı Puantaj',
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: subtitleColor,
                          decoration: TextDecoration.none,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Uygulama açılış kapısı:
/// AuthGate (Wrapper + AnaMenuEkrani) animasyonun ALTINDA baştan yüklenir.
/// Böylece 1.18s'lik açılış animasyonu oynarken Firestore önbelleği ve ana panel
/// sessizce hazırlanır; animasyon eriyip bittiğinde arada hiçbir loading halkası
/// olmadan doğrudan hazır Ana Menü açılır.
class AppLaunchGate extends StatefulWidget {
  const AppLaunchGate({super.key});

  @override
  State<AppLaunchGate> createState() => _AppLaunchGateState();
}

class _AppLaunchGateState extends State<AppLaunchGate> {
  bool _animationFinished = false;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const AuthGate(key: ValueKey('main_auth_gate')),
        if (!_animationFinished)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: false,
              child: AcilisAnimasyonEkrani(
                key: const ValueKey('isolated_splash_screen'),
                onAnimationComplete: () {
                  if (mounted) {
                    setState(() {
                      _animationFinished = true;
                    });
                  }
                },
              ),
            ),
          ),
      ],
    );
  }
}

/// Açılış animasyonunun görsel diline birebir uyan, dönen halka karmaşası olmadan
/// pürüzsüz geçiş sağlayan minimalist yükleme ekranı.
class AcilisYuklemeEkrani extends StatelessWidget {
  final String? mesaj;

  const AcilisYuklemeEkrani({
    super.key,
    this.mesaj,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF000000) : const Color(0xFFF8FAFC);

    return Scaffold(
      backgroundColor: bgColor,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (mesaj != null && mesaj!.isNotEmpty) ...[
                SizedBox(
                  width: 72,
                  height: 72,
                  child: Image.asset(
                    'assets/spd_clean_icon.png',
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.high,
                    color: isDark ? Colors.white : Colors.black,
                    colorBlendMode: BlendMode.srcIn,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  mesaj!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

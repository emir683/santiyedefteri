import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../auth_gate.dart';
import '../tema_ayarlari.dart';

/// Sistem temasına (iOS & Android Koyu/Açık Mod) birebir uyumlu, 120 FPS akıcı açılış animasyonu:
/// Tüm hareketler GPU compositor katmanında (ScaleTransition / FadeTransition + RepaintBoundary)
/// çalışır; arka plan animasyonları açılış bitene kadar TickerMode ile duraklatılır.
class AcilisAnimasyonEkrani extends StatefulWidget {
  final VoidCallback? onAnimationComplete;
  final Duration duration;

  const AcilisAnimasyonEkrani({
    super.key,
    this.onAnimationComplete,
    this.duration = const Duration(milliseconds: 1050),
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

  bool _started = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: widget.duration,
    );

    // 0.00 - 0.14: Native splash'ten kesintisiz devralma
    // 0.14 - 0.50: Yumuşak nefes alma (1.0 -> 1.07 -> 0.94)
    // 0.50 - 1.00: GPU dostu pürüzsüz genleşme (0.94 -> 2.85) + erime
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: ConstantTween<double>(1.0),
        weight: 14,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 1.07)
            .chain(CurveTween(curve: Curves.easeOutCubic)),
        weight: 18,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.07, end: 0.94)
            .chain(CurveTween(curve: Curves.easeInOutCubic)),
        weight: 18,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.94, end: 2.85)
            .chain(CurveTween(curve: Curves.easeInOutCubicEmphasized)),
        weight: 50,
      ),
    ]).animate(_controller);

    _glowScaleAnimation = Tween<double>(begin: 0.78, end: 1.65).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.08, 0.74, curve: Curves.easeOutCubic),
      ),
    );

    _glowOpacityAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.0, end: 0.48)
            .chain(CurveTween(curve: Curves.easeOut)),
        weight: 34,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.48, end: 0.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 42,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(0.0),
        weight: 24,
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
        weight: 26,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.0, end: 0.0)
            .chain(CurveTween(curve: Curves.easeIn)),
        weight: 22,
      ),
      TweenSequenceItem(
        tween: ConstantTween<double>(0.0),
        weight: 28,
      ),
    ]).animate(_controller);

    _fadeAnimation = Tween<double>(begin: 1.0, end: 0.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.56, 1.0, curve: Curves.easeOutCubic),
      ),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    // Logoyu önceden belleğe çöz ve ilk kare oturduktan sonra animasyonu başlat
    precacheImage(const AssetImage('assets/spd_clean_icon.png'), context)
        .catchError((_) {})
        .whenComplete(() {
      if (!mounted) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _controller.forward().whenComplete(() {
          if (mounted) {
            widget.onAnimationComplete?.call();
          }
        });
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final platformBrightness = MediaQuery.platformBrightnessOf(context);
    final isDark = platformBrightness == Brightness.dark;
    final bgColor = isDark ? const Color(0xFF000000) : const Color(0xFFF8FAFC);
    final themePrimary = AppTheme.primary(context, listen: false);
    final themeGlow = AppTheme.glow(context, listen: false);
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
      child: RepaintBoundary(
        child: FadeTransition(
          opacity: _fadeAnimation,
          child: ColoredBox(
            color: bgColor,
            child: SizedBox.expand(
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Ortam parıltı halkası — aktif tema rengiyle saf GPU katmanı (sıfır rebuild)
                  FadeTransition(
                    opacity: _glowOpacityAnimation,
                    child: ScaleTransition(
                      scale: _glowScaleAnimation,
                      child: RepaintBoundary(
                        child: Container(
                          width: 240,
                          height: 240,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: RadialGradient(
                              stops: const [0.0, 0.48, 1.0],
                              colors: [
                                themePrimary.withValues(
                                  alpha: isDark ? 0.52 : 0.30,
                                ),
                                themeGlow.withValues(
                                  alpha: isDark ? 0.24 : 0.14,
                                ),
                                themeGlow.withValues(alpha: 0.0),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Merkez Logo — RepaintBoundary + düşük bellekli cacheWidth ile 120 FPS
                  ScaleTransition(
                    scale: _scaleAnimation,
                    child: RepaintBoundary(
                      child: SizedBox(
                        width: 112,
                        height: 112,
                        child: Image.asset(
                          'assets/spd_clean_icon.png',
                          cacheWidth: 256,
                          cacheHeight: 256,
                          fit: BoxFit.contain,
                          filterQuality: FilterQuality.medium,
                          color: isDark ? Colors.white : Colors.black,
                          colorBlendMode: BlendMode.srcIn,
                          errorBuilder: (_, __, ___) {
                            return Image.asset(
                              'assets/notification_icon.png',
                              cacheWidth: 256,
                              cacheHeight: 256,
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.medium,
                              color: isDark ? Colors.white : Colors.black,
                              colorBlendMode: BlendMode.srcIn,
                            );
                          },
                        ),
                      ),
                    ),
                  ),

                  // Alt marka etiketi
                  Positioned(
                    bottom: 56,
                    left: 24,
                    right: 24,
                    child: FadeTransition(
                      opacity: _titleOpacityAnimation,
                      child: RepaintBoundary(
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
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Uygulama açılış kapısı:
/// AuthGate (Wrapper + AnaMenuEkrani) animasyonun ALTINDA baştan yüklenir.
/// Açılış animasyonu oynarken alttaki tüm arka plan animasyonları (TickerMode)
/// duraklatılır; böylece GPU tamamen açılış animasyonuna odaklanır ve sıfır takılma olur.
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
        RepaintBoundary(
          child: TickerMode(
            enabled: _animationFinished,
            child: const AuthGate(key: ValueKey('main_auth_gate')),
          ),
        ),
        if (!_animationFinished)
          Positioned.fill(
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
                    cacheWidth: 192,
                    cacheHeight: 192,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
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

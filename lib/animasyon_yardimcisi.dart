import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:page_transition/page_transition.dart';
import 'format_yardimcisi.dart';

export 'package:page_transition/page_transition.dart' show PageTransitionType;

// ============================================
// 1. SAYFA GEÇİŞ ANİMASYONU (page_transition)
// ============================================

/// `page_transition` paketi tabanlı, hem iOS yerel geri kaydırma (interactive swipe-back)
/// hareketini hem de Shared-Axis / Fade+Slide / Scale / BottomToTop / Pop geçişlerini
/// destekleyen gelişmiş sayfa geçiş sınıfı.
class SayfaGecisi<T> extends PageTransition<T> {
  final Widget sayfa;

  SayfaGecisi({
    required this.sayfa,
    PageTransitionType tip = PageTransitionType.rightToLeftWithFade,
    Curve egri = Curves.easeOutCubic,
    Duration sure = const Duration(milliseconds: 280),
    Duration tersSure = const Duration(milliseconds: 240),
    Alignment? hizalama,
    Widget? mevcutSayfa,
    bool iosGeriKaydirma = true,
  }) : super(
         child: sayfa,
         childCurrent: mevcutSayfa,
         type: tip,
         curve: egri,
         duration: sure,
         reverseDuration: tersSure,
         alignment: hizalama,
         isIos: iosGeriKaydirma,
         opaque: false,
       );

  /// Ortak Eksen (Shared Axis Horizontal) geçişi — sekme ve detay ekranları için
  factory SayfaGecisi.ortakEksen({required Widget sayfa}) => SayfaGecisi<T>(
    sayfa: sayfa,
    tip: PageTransitionType.sharedAxisHorizontal,
    iosGeriKaydirma: false,
  );

  /// Ortak Eksen Ölçekli (Shared Axis Scale) geçişi — kart/modül açılışları için
  factory SayfaGecisi.olcekli({required Widget sayfa}) => SayfaGecisi<T>(
    sayfa: sayfa,
    tip: PageTransitionType.sharedAxisScale,
    iosGeriKaydirma: false,
  );

  /// Aşağıdan Yukarıya (Bottom to Top) geçişi — form, rapor ve sözleşme ekranları için
  factory SayfaGecisi.asagidanYukari({required Widget sayfa}) => SayfaGecisi<T>(
    sayfa: sayfa,
    tip: PageTransitionType.bottomToTop,
    iosGeriKaydirma: false,
  );

  /// Derinlikli Pop (Right to Left Pop) geçişi — mevcut sayfayı geriye iterek açar
  factory SayfaGecisi.derinlikliPop({
    required Widget sayfa,
    required Widget mevcutSayfa,
  }) => SayfaGecisi<T>(
    sayfa: sayfa,
    mevcutSayfa: mevcutSayfa,
    tip: PageTransitionType.rightToLeftPop,
    iosGeriKaydirma: false,
  );
}

/// Alt bar ve sekme geçişlerinde `IndexedStack` durumunu koruyarak,
/// yalnızca sekme değiştiğinde BİR KERE çalışan Shared-Axis (Fade + Yönlü Kayma + Ölçek)
/// sekme geçiş sarmalayıcısı.
class SekmeGecisAnimasyonu extends StatefulWidget {
  final int index;
  final List<Widget> children;
  final Duration duration;

  const SekmeGecisAnimasyonu({
    super.key,
    required this.index,
    required this.children,
    this.duration = const Duration(milliseconds: 260),
  });

  @override
  State<SekmeGecisAnimasyonu> createState() => _SekmeGecisAnimasyonuState();
}

class _SekmeGecisAnimasyonuState extends State<SekmeGecisAnimasyonu>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late Animation<double> _fadeAnim;
  late Animation<Offset> _slideAnim;
  late Animation<double> _scaleAnim;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: widget.duration, value: 1.0);
    _fadeAnim = const AlwaysStoppedAnimation<double>(1.0);
    _slideAnim = const AlwaysStoppedAnimation<Offset>(Offset.zero);
    _scaleAnim = const AlwaysStoppedAnimation<double>(1.0);
  }

  @override
  void didUpdateWidget(covariant SekmeGecisAnimasyonu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) {
      final bool sagaDogru = widget.index > oldWidget.index;
      final curved = CurvedAnimation(
        parent: _ctrl,
        curve: Curves.easeOutCubic,
      );
      _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(curved);
      _slideAnim = Tween<Offset>(
        begin: Offset(sagaDogru ? 0.045 : -0.045, 0.0),
        end: Offset.zero,
      ).animate(curved);
      _scaleAnim = Tween<double>(begin: 0.985, end: 1.0).animate(curved);
      _ctrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _fadeAnim,
      child: SlideTransition(
        position: _slideAnim,
        child: ScaleTransition(
          scale: _scaleAnim,
          child: IndexedStack(
            index: widget.index,
            children: widget.children,
          ),
        ),
      ),
    );
  }
}

// ============================================
// 2. DİALOG ANİMASYONU (Apple HIG Scale-up + Fade)
// ============================================

class AnimasyonluDialog {
  static Widget gecisYapici(
    BuildContext context,
    Animation<double> anim1,
    Animation<double> anim2,
    Widget child,
  ) {
    final curvedAnimation = CurvedAnimation(
      parent: anim1,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return ScaleTransition(
      scale: Tween<double>(begin: 0.94, end: 1.0).animate(curvedAnimation),
      child: FadeTransition(
        opacity: Tween<double>(
          begin: 0.0,
          end: 1.0,
        ).animate(curvedAnimation),
        child: child,
      ),
    );
  }

  /// Scale-up efektli dialog gösterir
  static Future<T?> goster<T>({
    required BuildContext context,
    required WidgetBuilder builder,
    bool barrierDismissible = true,
  }) {
    return showGeneralDialog<T>(
      context: context,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (ctx, anim1, anim2) => builder(ctx),
      transitionBuilder: gecisYapici,
    );
  }
}

// ============================================
// 3. BUTON BOUNCE EFEKTİ (Apple HIG + Haptic)
// ============================================

class AnimasyonluButon extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final double scaleFactor;
  final bool hapticAktif;

  const AnimasyonluButon({
    super.key,
    required this.child,
    this.onPressed,
    this.scaleFactor = 0.96,
    this.hapticAktif = true,
  });

  @override
  State<AnimasyonluButon> createState() => _AnimasyonluButonState();
}

class _AnimasyonluButonState extends State<AnimasyonluButon>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 100),
      reverseDuration: const Duration(milliseconds: 180),
    );
    _scaleAnimation = Tween<double>(
      begin: 1.0,
      end: widget.scaleFactor,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onTapDown(TapDownDetails details) {
    if (widget.onPressed != null) {
      _controller.forward();
      if (widget.hapticAktif) {
        HapticFeedback.lightImpact();
      }
    }
  }

  void _onTapUp(TapUpDetails details) {
    _controller.reverse().then((_) {
      widget.onPressed?.call();
    });
  }

  void _onTapCancel() {
    _controller.reverse();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _onTapDown,
      onTapUp: _onTapUp,
      onTapCancel: _onTapCancel,
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) {
          return Transform.scale(scale: _scaleAnimation.value, child: child);
        },
        child: widget.child,
      ),
    );
  }
}

// ============================================
// 4. SAYI SAYMA ANİMASYONU
// ============================================

class SayiSayici extends StatefulWidget {
  final double hedefDeger;
  final TextStyle? style;
  final Duration sure;
  final String onEk;
  final String sonEk;

  const SayiSayici({
    super.key,
    required this.hedefDeger,
    this.style,
    this.sure = const Duration(milliseconds: 1200),
    this.onEk = '',
    this.sonEk = '',
  });

  @override
  State<SayiSayici> createState() => _SayiSayiciState();
}

class _SayiSayiciState extends State<SayiSayici>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  double _oncekiDeger = 0;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.sure);
    _animation = Tween<double>(
      begin: 0,
      end: widget.hedefDeger,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _controller.forward();
  }

  @override
  void didUpdateWidget(SayiSayici oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hedefDeger != widget.hedefDeger) {
      _oncekiDeger = oldWidget.hedefDeger;
      _animation = Tween<double>(
        begin: _oncekiDeger,
        end: widget.hedefDeger,
      ).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
      );
      _controller
        ..reset()
        ..forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Text(
          '${widget.onEk}${Formatlayici.yap(_animation.value)}${widget.sonEk}',
          style: widget.style,
        );
      },
    );
  }
}

// ============================================
// 5. SHİMMER LOADING EFEKTİ
// ============================================

class ShimmerYukleniyor extends StatefulWidget {
  final int satirSayisi;
  final bool kartGorunumu;
  final bool shrinkWrap;
  final EdgeInsetsGeometry? padding;

  const ShimmerYukleniyor({
    super.key,
    this.satirSayisi = 5,
    this.kartGorunumu = false,
    this.shrinkWrap = false,
    this.padding,
  });

  @override
  State<ShimmerYukleniyor> createState() => _ShimmerYukleniyorState();
}

class _ShimmerYukleniyorState extends State<ShimmerYukleniyor>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final children = List.generate(
      widget.kartGorunumu ? 3 : widget.satirSayisi,
      (i) => Padding(
        padding: EdgeInsets.only(bottom: widget.kartGorunumu ? 16 : 12),
        child: widget.kartGorunumu
            ? _buildShimmerKart(isDark)
            : _buildShimmerSatir(isDark),
      ),
    );

    if (widget.shrinkWrap) {
      return Padding(
        padding: widget.padding ?? EdgeInsets.zero,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      );
    }

    return Padding(
      padding: widget.padding ?? const EdgeInsets.all(16),
      child: ListView(
        physics: const BouncingScrollPhysics(),
        children: children,
      ),
    );
  }

  Widget _buildShimmerKart(bool isDark) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Container(
          height: 100,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: LinearGradient(
              begin: Alignment(-1.0 + 2 * _controller.value, 0),
              end: Alignment(-0.5 + 2 * _controller.value, 0),
              colors:
                  isDark
                      ? [
                        const Color(0xFF1C1C1E),
                        const Color(0xFF2C2C2E),
                        const Color(0xFF1C1C1E),
                      ]
                      : [
                        Colors.grey[300]!,
                        Colors.grey[100]!,
                        Colors.grey[300]!,
                      ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildShimmerSatir(bool isDark) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return Row(
          children: [
            // Avatar placeholder
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment(-1.0 + 2 * _controller.value, 0),
                  end: Alignment(-0.5 + 2 * _controller.value, 0),
                  colors:
                      isDark
                          ? [
                            const Color(0xFF1C1C1E),
                            const Color(0xFF2C2C2E),
                            const Color(0xFF1C1C1E),
                          ]
                          : [
                            Colors.grey[300]!,
                            Colors.grey[100]!,
                            Colors.grey[300]!,
                          ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Text placeholder
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    height: 14,
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      gradient: LinearGradient(
                        begin: Alignment(-1.0 + 2 * _controller.value, 0),
                        end: Alignment(-0.5 + 2 * _controller.value, 0),
                        colors:
                            isDark
                                ? [
                                  const Color(0xFF1C1C1E),
                                  const Color(0xFF2C2C2E),
                                  const Color(0xFF1C1C1E),
                                ]
                                : [
                                  Colors.grey[300]!,
                                  Colors.grey[100]!,
                                  Colors.grey[300]!,
                                ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    height: 10,
                    width: 150,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(4),
                      gradient: LinearGradient(
                        begin: Alignment(-1.0 + 2 * _controller.value, 0),
                        end: Alignment(-0.5 + 2 * _controller.value, 0),
                        colors:
                            isDark
                                ? [
                                  const Color(0xFF1C1C1E),
                                  const Color(0xFF2C2C2E),
                                  const Color(0xFF1C1C1E),
                                ]
                                : [
                                  Colors.grey[300]!,
                                  Colors.grey[100]!,
                                  Colors.grey[300]!,
                                ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

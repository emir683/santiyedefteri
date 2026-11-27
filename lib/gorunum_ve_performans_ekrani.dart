import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'performance_provider.dart';
import 'tema_ayarlari.dart';
import 'widgets/floating_liquid_app_bar.dart';
import 'widgets/glass_surface.dart';

/// Tema paleti, Aydınlık/Karanlık/Sistem görünümü ve Performans Modunu
/// tek bir temiz, canlı önizlemeli ekranda toplayan ayar sayfası.
class GorunumVePerformansEkrani extends StatelessWidget {
  const GorunumVePerformansEkrani({super.key});

  @override
  Widget build(BuildContext context) {
    final themeProvider = Provider.of<ThemeProvider>(context);
    final perfProvider = Provider.of<PerformanceProvider>(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final palette = themeProvider.currentPalette;
    final primary = palette.primary;
    final contrast = palette.contrastIcon(isDark);
    final gradient = palette.gradient;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: const FloatingLiquidAppBar(
        title: 'Görünüm & Performans',
        showPrivacyButton: false,
      ),
      body: GlassPageSurface(
        preferSoftLightBackground: true,
        child: SafeArea(
          top: false,
          child: ListView(
            padding: EdgeInsets.fromLTRB(
              16,
              FloatingLiquidAppBar.topPadding(context, extra: 8),
              16,
              32,
            ),
            children: [
              // 1. CANLI ÖNİZLEME KARTI
              _buildCanliOnizleme(
                context: context,
                isDark: isDark,
                palette: palette,
                isPerf: perfProvider.isPerformanceMode,
                isSystem: themeProvider.isSystemMode,
              ),
              const SizedBox(height: 20),

              // 2. GÖRÜNÜM MODU (AYDINLIK / KARANLIK / SİSTEM)
              _buildBolumBasligi(
                isDark: isDark,
                ikon: Icons.contrast_rounded,
                baslik: 'Görünüm Modu',
                altBaslik: 'Aydınlık, karanlık veya cihaz sistem teması',
                contrast: contrast,
              ),
              const SizedBox(height: 10),
              GlassSectionCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(6),
                child: Row(
                  children: [
                    _buildModButonu(
                      isDark: isDark,
                      baslik: 'Aydınlık',
                      ikon: Icons.light_mode_rounded,
                      secili:
                          !themeProvider.isSystemMode &&
                          !themeProvider.isDarkMode,
                      primary: primary,
                      gradient: gradient,
                      onTap: () => themeProvider.toggleTheme(false),
                    ),
                    const SizedBox(width: 6),
                    _buildModButonu(
                      isDark: isDark,
                      baslik: 'Karanlık',
                      ikon: Icons.dark_mode_rounded,
                      secili:
                          !themeProvider.isSystemMode &&
                          themeProvider.isDarkMode,
                      primary: primary,
                      gradient: gradient,
                      onTap: () => themeProvider.toggleTheme(true),
                    ),
                    const SizedBox(width: 6),
                    _buildModButonu(
                      isDark: isDark,
                      baslik: 'Sistem',
                      ikon: Icons.phone_iphone_rounded,
                      secili: themeProvider.isSystemMode,
                      primary: primary,
                      gradient: gradient,
                      onTap: () => themeProvider.useSystemTheme(),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 22),

              // 3. RENK TEMASI / PALET SEÇİMİ
              _buildBolumBasligi(
                isDark: isDark,
                ikon: Icons.palette_rounded,
                baslik: 'Renk Teması',
                altBaslik: 'Uygulama ve ana ekran widget renk paletini seçin',
                contrast: contrast,
              ),
              const SizedBox(height: 10),
              GridView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.48,
                ),
                itemCount: AppThemePalette.all.length,
                itemBuilder: (_, i) {
                  final p = AppThemePalette.all[i];
                  final secili = p.id == palette.id;
                  return InkWell(
                    borderRadius: BorderRadius.circular(18),
                    onTap: () => themeProvider.setPalette(p),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors:
                              secili
                                  ? [
                                    p.primary.withValues(
                                      alpha: isDark ? 0.28 : 0.16,
                                    ),
                                    p.secondary.withValues(
                                      alpha: isDark ? 0.14 : 0.08,
                                    ),
                                  ]
                                  : AppTheme.cardGradient(isDark),
                        ),
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color:
                              secili ? p.primary : AppTheme.cardBorder(isDark),
                          width: secili ? 1.8 : 1,
                        ),
                        boxShadow:
                            secili
                                ? [
                                  BoxShadow(
                                    color: p.primary.withValues(alpha: 0.24),
                                    blurRadius: 12,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                                : null,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 32,
                                height: 32,
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: p.gradient,
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  p.icon,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                              const Spacer(),
                              if (secili)
                                Icon(
                                  Icons.check_circle_rounded,
                                  size: 20,
                                  color: p.contrastIcon(isDark),
                                )
                              else
                                Row(
                                  children: [
                                    _buildRenkNoktasi(p.primary),
                                    const SizedBox(width: 4),
                                    _buildRenkNoktasi(p.secondary),
                                  ],
                                ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                p.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF102A43),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                p.categorySubtitle,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      isDark ? Colors.white60 : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: 22),

              // 4. PERFORMANS MODU
              _buildBolumBasligi(
                isDark: isDark,
                ikon: Icons.bolt_rounded,
                baslik: 'Performans Modu',
                altBaslik: 'Düşük donanımlı cihazlarda akıcılık ve pil tasarrufu',
                contrast: contrast,
              ),
              const SizedBox(height: 10),
              GlassSectionCard(
                borderRadius: 20,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: primary.withValues(
                              alpha: isDark ? 0.22 : 0.14,
                            ),
                            borderRadius: BorderRadius.circular(13),
                          ),
                          child: Icon(
                            Icons.bolt_rounded,
                            color: contrast,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                perfProvider.isPerformanceMode
                                    ? 'Performans Modu Açık'
                                    : 'Standart (Liquid Glass)',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF102A43),
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                perfProvider.isPerformanceMode
                                    ? (perfProvider.isAutoDetected
                                        ? 'Otomatik aktif (${perfProvider.detectionReason})'
                                        : 'Cam bulanıklığı ve arka plan animasyonları kapalı')
                                    : 'Tüm cam efektleri ve animasyonlar aktif',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color:
                                      isDark ? Colors.white60 : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Switch.adaptive(
                          value: perfProvider.isPerformanceMode,
                          activeTrackColor: primary,
                          onChanged:
                              (val) => perfProvider.togglePerformanceMode(val),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Divider(
                      height: 1,
                      color:
                          isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.06),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _buildPerfOzellikRozeti(
                          isDark: isDark,
                          metin: 'Daha az GPU & RAM',
                          aktif: perfProvider.isPerformanceMode,
                          primary: primary,
                          contrast: contrast,
                        ),
                        _buildPerfOzellikRozeti(
                          isDark: isDark,
                          metin: 'Pil tasarrufu',
                          aktif: perfProvider.isPerformanceMode,
                          primary: primary,
                          contrast: contrast,
                        ),
                        _buildPerfOzellikRozeti(
                          isDark: isDark,
                          metin: 'Hızlı sayfa geçişi',
                          aktif: perfProvider.isPerformanceMode,
                          primary: primary,
                          contrast: contrast,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCanliOnizleme({
    required BuildContext context,
    required bool isDark,
    required AppThemePalette palette,
    required bool isPerf,
    required bool isSystem,
  }) {
    final modMetni =
        isSystem ? 'Sistem' : (isDark ? 'Karanlık' : 'Aydınlık');
    return GlassSectionCard(
      borderRadius: 22,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: palette.gradient),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'CANLI ÖNİZLEME',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                  ),
                ),
              ),
              const Spacer(),
              Text(
                '$modMetni • ${isPerf ? "Performans" : "Liquid Glass"}',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white60 : Colors.black54,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: palette.gradient,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(palette.icon, color: Colors.white, size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      palette.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF102A43),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      palette.description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBolumBasligi({
    required bool isDark,
    required IconData ikon,
    required String baslik,
    required String altBaslik,
    required Color contrast,
  }) {
    return Row(
      children: [
        Icon(ikon, size: 18, color: contrast),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                baslik,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF102A43),
                ),
              ),
              Text(
                altBaslik,
                style: TextStyle(
                  fontSize: 11.5,
                  color: isDark ? Colors.white54 : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModButonu({
    required bool isDark,
    required String baslik,
    required IconData ikon,
    required bool secili,
    required Color primary,
    required List<Color> gradient,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          decoration: BoxDecoration(
            gradient:
                secili
                    ? LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: gradient,
                    )
                    : null,
            borderRadius: BorderRadius.circular(14),
            boxShadow:
                secili
                    ? [
                      BoxShadow(
                        color: primary.withValues(alpha: 0.25),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                    : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                ikon,
                size: 18,
                color:
                    secili
                        ? Colors.white
                        : (isDark ? Colors.white60 : Colors.black54),
              ),
              const SizedBox(height: 4),
              Text(
                baslik,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: secili ? FontWeight.w800 : FontWeight.w600,
                  color:
                      secili
                          ? Colors.white
                          : (isDark ? Colors.white70 : Colors.black87),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRenkNoktasi(Color color) {
    return Container(
      width: 11,
      height: 11,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
    );
  }

  Widget _buildPerfOzellikRozeti({
    required bool isDark,
    required String metin,
    required bool aktif,
    required Color primary,
    required Color contrast,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color:
            aktif
                ? primary.withValues(alpha: isDark ? 0.20 : 0.12)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.06)
                    : Colors.black.withValues(alpha: 0.04)),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        metin,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color:
              aktif ? contrast : (isDark ? Colors.white54 : Colors.black54),
        ),
      ),
    );
  }
}

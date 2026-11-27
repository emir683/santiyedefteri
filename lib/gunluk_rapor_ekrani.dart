import 'dart:ui'; // Blur efekti için gerekli
import 'animasyon_yardimcisi.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import 'package:table_calendar/table_calendar.dart';
import 'widgets/interactive_tour/interactive_tour_model.dart';
import 'widgets/interactive_tour/interactive_tour_overlay.dart';
import 'user_model.dart';
import 'firestore_servisi.dart';
import 'data_models.dart';
import 'privacy_provider.dart';
import 'rol_provider.dart';
import 'santiye_ekrani.dart';
import 'isci_ekrani.dart';
import 'tur_servisi.dart';
import 'widgets/glass_confirm_dialog.dart';
import 'widgets/glass_surface.dart';
import 'widgets/floating_liquid_app_bar.dart';
import 'widgets/offline_sync_banner.dart';
import 'services/connectivity_sync_service.dart';
import 'puanlama_servisi.dart';
import 'tema_ayarlari.dart';
import 'format_yardimcisi.dart';

class GunlukRaporEkrani extends StatefulWidget {
  final String teamId;
  final bool baslatRehber;
  const GunlukRaporEkrani({
    super.key,
    required this.teamId,
    this.baslatRehber = false,
  });

  @override
  State<GunlukRaporEkrani> createState() => _GunlukRaporEkraniState();
}

class _GunlukRaporEkraniState extends State<GunlukRaporEkrani>
    with SingleTickerProviderStateMixin {
  Color get _themePrimary => AppTheme.primary(context);
  Color get _themeAccent => AppTheme.accent(context);
  Color get _themeContrastIcon => AppTheme.contrastIcon(context);

  DateTime _seciliGun = DateTime.now();
  DateTime _odaklanilanGun = DateTime.now();
  bool _calendarVisible = false;
  bool _listeGorunumu = false;

  // Rehber Tur Anahtarları
  final GlobalKey _dateBarKey = GlobalKey();
  final GlobalKey _demoSantiyeCardKey = GlobalKey();
  final GlobalKey _demoGiderKey = GlobalKey();

  // Uyumluluk için eski buton anahtarları
  final GlobalKey _santiyeEkleKey = GlobalKey();
  final GlobalKey _isciEkleKey = GlobalKey();
  final GlobalKey _santiyeKartiKey = GlobalKey();
  final GlobalKey _hizliYoklamaKey = GlobalKey();
  final GlobalKey _kaydetKapatKey = GlobalKey();

  // İnteraktif Tur & Örnek Demo Veri Durumu
  bool _isTourActive = false;
  late AnimationController _demoAnimController;
  late Animation<double> _demoFadeAnimation;
  late Animation<Offset> _demoSlideAnimation;

  @override
  void initState() {
    super.initState();
    _demoAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _demoFadeAnimation = CurvedAnimation(
      parent: _demoAnimController,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    _demoSlideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.15),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _demoAnimController,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      ),
    );

    if (widget.baslatRehber) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _turKontrol();
      });
    }
  }

  @override
  void dispose() {
    _demoAnimController.dispose();
    super.dispose();
  }

  Future<void> _turKontrol() async {
    final gosterildi = await TurServisi.raporTurGosterildiMi();
    if (!gosterildi && mounted) {
      await Future.delayed(const Duration(milliseconds: 550));
      if (mounted) _turBaslat();
    }
  }

  void _turBaslat({bool manual = false}) async {
    if (_isTourActive) return;
    setState(() {
      _isTourActive = true;
    });
    await _demoAnimController.forward();
  }

  Future<void> _turSonlandir() async {
    await _demoAnimController.reverse();
    if (mounted) {
      setState(() {
        _isTourActive = false;
      });
    }
    await TurServisi.raporTurGosterildiOlarakIsaretle();
    await TurServisi.adim3Isaretle();
  }

  List<TourStep> _buildTourSteps() {
    return [
      TourStep(
        id: 'gunluk_genel_tanitim',
        title: 'Günlük Puantaj ve Raporlama',
        description:
            'Şantiye sahalarınızın günlük yoklamalarını, usta ve işçilerin mesai durumlarını ve o gün yapılan harcamaları bu ekrandan yönetirsiniz.',
        icon: Icons.assignment_turned_in_rounded,
        targetKey: null,
      ),
      TourStep(
        id: 'tarih_secici',
        title: 'Tarih & Takvim Gezintisi',
        description:
            'Tarih alanına dokunarak takvimi açabilir, dilediğiniz güne gidip geçmiş veya gelecek günlerin puantajlarını inceleyebilirsiniz.',
        icon: Icons.calendar_month_rounded,
        targetKey: _dateBarKey,
        targetPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        targetBorderRadius: 22.0,
      ),
      TourStep(
        id: 'santiye_puantaj_karti',
        title: 'Şantiye Puantaj Kartı',
        description:
            'Şantiye kartına dokunarak o projenin günlük yoklama sayfasına ulaşırsınız. Orada işçilerinize tek tıkla Tam Gün, Yarım Gün veya Yok verebilirsiniz.',
        icon: Icons.apartment_rounded,
        targetKey: _demoSantiyeCardKey,
        targetPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
        targetBorderRadius: 24.0,
      ),
      TourStep(
        id: 'gunluk_harcamalar',
        title: 'Günlük Giderler & Açıklama',
        description:
            'Sahada yapılan benzin, yemek veya malzeme harcamalarını ve günün notlarını şantiye kartı üzerinde anlık görürsünüz.',
        icon: Icons.receipt_long_rounded,
        targetKey: _demoGiderKey,
        targetPadding: const EdgeInsets.all(6),
        targetBorderRadius: 16.0,
      ),
    ];
  }

  Widget _buildGunlukOzetBanner({
    required BuildContext context,
    required bool isDark,
    required int toplamSantiye,
    required int raporlananSantiye,
    required double oran,
    required int toplamCalisan,
    required double toplamMasraf,
  }) {
    final bool hepsiTamam =
        toplamSantiye > 0 && raporlananSantiye == toplamSantiye;
    final bool hicYok = raporlananSantiye == 0;

    return Container(
      margin: const EdgeInsets.fromLTRB(4, 2, 4, 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppTheme.cardGradient(isDark),
        ),
        border: Border.all(
          color:
              hepsiTamam
                  ? const Color(
                    0xFF10B981,
                  ).withValues(alpha: isDark ? 0.6 : 0.45)
                  : AppTheme.cardBorder(isDark),
          width: 1.3,
        ),
        boxShadow: [
          BoxShadow(
            color: (hepsiTamam
                    ? const Color(0xFF10B981)
                    : (hicYok ? Colors.black : AppTheme.primary(context, listen: false)))
                .withValues(alpha: isDark ? 0.20 : 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: (hepsiTamam
                          ? const Color(0xFF10B981)
                          : (hicYok
                              ? (isDark
                                  ? Colors.white24
                                  : const Color(0xFF94A3B8))
                              : AppTheme.primary(context, listen: false)))
                      .withValues(alpha: 0.20),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hepsiTamam
                      ? Icons.verified_rounded
                      : (hicYok
                          ? Icons.assignment_late_outlined
                          : Icons.pie_chart_rounded),
                  size: 18,
                  color:
                      hepsiTamam
                          ? const Color(0xFF10B981)
                          : (hicYok
                              ? (isDark
                                  ? Colors.white70
                                  : const Color(0xFF64748B))
                              : (isDark
                                  ? const Color(0xFF5EEAD4)
                                  : const Color(0xFF0F766E))),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      hepsiTamam
                          ? "Tüm Raporlar Girildi"
                          : (hicYok
                              ? "Henüz Rapor Girilmedi"
                              : "Günün Rapor Durumu"),
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      hepsiTamam
                          ? "Bugün için tüm şantiyelerin kayıtları eksiksiz"
                          : (hicYok
                              ? "Aşağıdaki listeden şantiye seçip raporlayın"
                              : "$toplamSantiye şantiyeden $raporlananSantiye tanesi tamamlandı"),
                      style: TextStyle(
                        fontSize: 11.5,
                        color:
                            isDark ? Colors.white60 : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4.5,
                ),
                decoration: BoxDecoration(
                  color: (hepsiTamam
                          ? const Color(0xFF10B981)
                          : (hicYok
                              ? (isDark
                                  ? Colors.white10
                                  : const Color(0xFFF1F5F9))
                              : AppTheme.primary(context, listen: false)))
                      .withValues(alpha: isDark ? 0.25 : 0.16),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: (hepsiTamam
                            ? const Color(0xFF10B981)
                            : (hicYok
                                ? (isDark
                                    ? Colors.white24
                                    : const Color(0xFFCBD5E1))
                                : AppTheme.primary(context, listen: false)))
                        .withValues(alpha: 0.5),
                    width: 1,
                  ),
                ),
                child: Text(
                  "$raporlananSantiye / $toplamSantiye",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color:
                        hepsiTamam
                            ? const Color(0xFF10B981)
                            : (hicYok
                                ? (isDark
                                    ? Colors.white70
                                    : const Color(0xFF64748B))
                                : (isDark
                                    ? const Color(0xFF5EEAD4)
                                    : const Color(0xFF0F766E))),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: oran,
              minHeight: 5,
              backgroundColor:
                  isDark
                      ? Colors.white.withValues(alpha: 0.08)
                      : const Color(0xFFE2E8F0),
              valueColor: AlwaysStoppedAnimation<Color>(
                hepsiTamam ? const Color(0xFF10B981) : AppTheme.primary(context, listen: false),
              ),
            ),
          ),
          if (raporlananSantiye > 0) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color:
                          isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.white.withValues(alpha: 0.8),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color:
                            isDark
                                ? Colors.white.withValues(alpha: 0.06)
                                : const Color(0xFFE2E8F0),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.group_rounded,
                          size: 15,
                          color: Color(0xFF3B82F6),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          "$toplamCalisan Çalışan",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color:
                                isDark
                                    ? Colors.white70
                                    : const Color(0xFF334155),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Consumer<PrivacyProvider>(
                  builder: (context, privacy, child) {
                    final String harcamaMetin =
                        privacy.isHidden
                            ? "**** TL"
                            : "${toplamMasraf.toStringAsFixed(2)} TL";
                    return Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color:
                              isDark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.white.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color:
                                isDark
                                    ? Colors.white.withValues(alpha: 0.06)
                                    : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.payments_rounded,
                              size: 15,
                              color: Color(0xFF10B981),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                harcamaMetin,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      isDark
                                          ? const Color(0xFF5EEAD4)
                                          : const Color(0xFF0F766E),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDemoDailyReportCard(bool isDark) {
    return AnimatedBuilder(
      animation: _demoAnimController,
      builder: (context, child) {
        if (_demoAnimController.value <= 0.001) return const SizedBox.shrink();
        return FadeTransition(
          opacity: _demoFadeAnimation,
          child: SlideTransition(
            position: _demoSlideAnimation,
            child: Container(
              key: _demoSantiyeCardKey,
              margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors:
                      isDark
                          ? [
                            const Color(0xFF10B981).withValues(alpha: 0.16),
                            const Color(0xFF0F172A).withValues(alpha: 0.88),
                          ]
                          : [const Color(0xFFF0FDF4), Colors.white],
                ),
                border: Border.all(
                  color:
                      isDark
                          ? const Color(0xFF10B981).withValues(alpha: 0.60)
                          : const Color(0xFF059669).withValues(alpha: 0.45),
                  width: 1.5,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(
                      0xFF10B981,
                    ).withValues(alpha: isDark ? 0.18 : 0.08),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF10B981), Color(0xFF0D9488)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(
                                  0xFF10B981,
                                ).withValues(alpha: 0.35),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.apartment_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                "Koru Konutları Projesi (Örnek)",
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16.5,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Container(
                                    width: 6.5,
                                    height: 6.5,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF10B981),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  Text(
                                    "Rapor Girildi",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color:
                                          isDark
                                              ? const Color(0xFF6EE7B7)
                                              : const Color(0xFF059669),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF10B981,
                            ).withValues(alpha: isDark ? 0.24 : 0.15),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: const Color(
                                0xFF10B981,
                              ).withValues(alpha: 0.6),
                              width: 1.2,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.check_circle_rounded,
                                size: 14,
                                color: Color(0xFF10B981),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "GİRİLDİ",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                  color:
                                      isDark
                                          ? const Color(0xFF6EE7B7)
                                          : const Color(0xFF047857),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      key: _demoGiderKey,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color:
                            isDark
                                ? Colors.black.withValues(alpha: 0.28)
                                : const Color(0xFFF1F5F9),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color:
                              isDark
                                  ? Colors.white.withValues(alpha: 0.06)
                                  : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.group_rounded,
                            size: 15,
                            color: Color(0xFF0D9488),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            "5 Çalışan",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color:
                                  isDark
                                      ? Colors.white
                                      : const Color(0xFF1E293B),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 1,
                            height: 14,
                            color: Colors.grey.withValues(alpha: 0.3),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.wallet_rounded,
                                  size: 15,
                                  color: Color(0xFF10B981),
                                ),
                                const SizedBox(width: 5),
                                Expanded(
                                  child: Text(
                                    "1.450,00 TL",
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          isDark
                                              ? const Color(0xFF5EEAD4)
                                              : const Color(0xFF0F766E),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color:
                                isDark
                                    ? const Color(0xFF5EEAD4)
                                    : const Color(0xFF0F766E),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color:
                            isDark
                                ? Colors.white.withValues(alpha: 0.04)
                                : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text("📝 ", style: TextStyle(fontSize: 11)),
                          Expanded(
                            child: Text(
                              "1. Kat döşeme betonu döküldü",
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontStyle: FontStyle.italic,
                                color:
                                    isDark
                                        ? Colors.white70
                                        : const Color(0xFF475569),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // --- HIZLI YOKLAMA POPUP (Aynı) ---
  Set<String> _isciEslesmeAnahtarlari(Isci isci) {
    final anahtarlar = <String>{'ad:${isci.ad.trim().toLowerCase()}'};
    final id = isci.id?.trim();
    if (id != null && id.isNotEmpty) {
      anahtarlar.add('id:$id');
    }
    return anahtarlar;
  }

  Set<String> _raporlardakiIsciAnahtarlari(
    Iterable<GunlukSantiyeRaporu> raporlar,
  ) {
    final anahtarlar = <String>{};
    for (final rapor in raporlar) {
      for (final calisma in rapor.calisanlar) {
        anahtarlar.addAll(_isciEslesmeAnahtarlari(calisma.isci));
      }
    }
    return anahtarlar;
  }

  List<Isci> _gunIcinSecilebilirIsciler({
    required List<Isci> tumIsciler,
    required List<GunlukSantiyeRaporu> seciliGunRaporlari,
    required String aktifSantiyeAdi,
    required GunlukSantiyeRaporu aktifRapor,
  }) {
    final digerRaporlar = seciliGunRaporlari.where(
      (rapor) => rapor.santiyeAdi != aktifSantiyeAdi,
    );
    final digerSantiyeAnahtarlari = _raporlardakiIsciAnahtarlari(digerRaporlar);
    final aktifRaporAnahtarlari = _raporlardakiIsciAnahtarlari([aktifRapor]);

    final sonuc =
        tumIsciler.where((isci) {
          final isciAnahtarlari = _isciEslesmeAnahtarlari(isci);
          if (isciAnahtarlari.any(aktifRaporAnahtarlari.contains)) {
            return true;
          }
          return !isciAnahtarlari.any(digerSantiyeAnahtarlari.contains);
        }).toList();

    sonuc.sort(
      (a, b) => a.ad.trim().toLowerCase().compareTo(b.ad.trim().toLowerCase()),
    );
    return sonuc;
  }

  void _hizliYoklamaBaslat(
    BuildContext context,
    GunlukSantiyeRaporu rapor,
    List<Isci> secilebilirIsciler,
    StateSetter setMainModalState,
    VoidCallback onDegisiklik,
  ) {
    List<Isci> yerelIsciler = List.from(secilebilirIsciler);
    Map<String, String> geciciDurumlar = {};

    double seciliMesaiCarpani = 1.5;
    for (var c in rapor.calisanlar) {
      if (c.durum.contains("Mesai") || c.durum.contains("mesai")) {
        seciliMesaiCarpani = parseDurumCarpani(c.durum);
        break;
      }
    }

    String formatCarpan(double carpan) {
      return carpan % 1 == 0 ? carpan.toInt().toString() : carpan.toString();
    }

    String mesaiMetni(double carpan) => "Mesai (${formatCarpan(carpan)}x)";

    for (var isci in yerelIsciler) {
      var mevcutKayit =
          rapor.calisanlar.where((c) => c.isci.ad == isci.ad).firstOrNull;
      geciciDurumlar[isci.id ?? isci.ad] =
          mevcutKayit != null ? mevcutKayit.durum : "Yok";
    }

    void topluSecim(List<Isci> liste, String durum, StateSetter setSheetState) {
      setSheetState(() {
        for (var i in liste) {
          geciciDurumlar[i.id ?? i.ad] = durum;
        }
      });
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder:
          (ctx) => StatefulBuilder(
            builder: (context, setSheetState) {
              final bool isDark = Theme.of(ctx).brightness == Brightness.dark;
              final cekirdekEkip =
                  yerelIsciler
                      .where((i) => i.isciTuru == "Çekirdek Ekip")
                      .toList();
              final misafirler =
                  yerelIsciler.where((i) => i.isciTuru == "Misafir").toList();

              void guncelleMesaiCarpani(double yeniCarpan) {
                setSheetState(() {
                  seciliMesaiCarpani = yeniCarpan;
                  geciciDurumlar.forEach((id, durum) {
                    if (durum.contains("Mesai")) {
                      geciciDurumlar[id] = mesaiMetni(yeniCarpan);
                    }
                  });
                });
              }

              void ozelCarpanSor() {
                final ctrl = TextEditingController(
                  text: formatCarpan(seciliMesaiCarpani),
                );
                showDialog(
                  context: context,
                  builder:
                      (dialogCtx) => AlertDialog(
                        backgroundColor:
                            isDark ? const Color(0xFF1E2633) : Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        title: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF8B5CF6,
                                ).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.more_time_rounded,
                                color: Color(0xFF8B5CF6),
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Text(
                              "Özel Mesai Çarpanı",
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        content: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              "Mesaiye kalan personeller için uygulanacak yevmiye katsayısını girin (örnek: 1.25, 1.5, 2, 2.5):",
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey,
                              ),
                            ),
                            const SizedBox(height: 14),
                            TextField(
                              controller: ctrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              inputFormatters: const [SayiFormatlayici()],
                              autofocus: true,
                              decoration: InputDecoration(
                                labelText: "Çarpan Değeri",
                                hintText: "1.5",
                                suffixText: "x",
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ],
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(dialogCtx),
                            child: const Text("İptal"),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF8B5CF6),
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () {
                              final val = double.tryParse(
                                ctrl.text.replaceAll(',', '.'),
                              );
                              if (val != null && val > 0 && val <= 10) {
                                guncelleMesaiCarpani(val);
                                Navigator.pop(dialogCtx);
                              }
                            },
                            child: const Text("Uygula"),
                          ),
                        ],
                      ),
                );
              }

              Widget buildIsciKart(Isci isci) {
                final String id = isci.id ?? isci.ad;
                final String durum = geciciDurumlar[id] ?? "Yok";
                final bool isMesai = durum.contains("Mesai");
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppTheme.cardGradient(isDark),
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppTheme.cardBorder(isDark),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              isci.ad,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isMesai)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF8B5CF6,
                                ).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                durum,
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF8B5CF6),
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _buildYoklamaOption(
                            "Yok",
                            durum == "Yok",
                            Colors.grey,
                            isDark,
                            () =>
                                setSheetState(() => geciciDurumlar[id] = "Yok"),
                          ),
                          const SizedBox(width: 6),
                          _buildYoklamaOption(
                            "Yarım",
                            durum == "Yarım Gün",
                            Colors.orange,
                            isDark,
                            () => setSheetState(
                              () => geciciDurumlar[id] = "Yarım Gün",
                            ),
                          ),
                          const SizedBox(width: 6),
                          _buildYoklamaOption(
                            "Tam",
                            durum == "Tam Gün",
                            Colors.green,
                            isDark,
                            () => setSheetState(
                              () => geciciDurumlar[id] = "Tam Gün",
                            ),
                          ),
                          const SizedBox(width: 6),
                          _buildYoklamaOption(
                            "Mesai",
                            isMesai,
                            const Color(0xFF8B5CF6),
                            isDark,
                            () => setSheetState(
                              () =>
                                  geciciDurumlar[id] = mesaiMetni(
                                    seciliMesaiCarpani,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }

              Widget buildGrupBaslik(String baslik, List<Isci> liste) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12.0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        baslik,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      Row(
                        children: [
                          InkWell(
                            onTap:
                                () => topluSecim(liste, "Yok", setSheetState),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                "Yok",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          InkWell(
                            onTap:
                                () => topluSecim(
                                  liste,
                                  "Yarım Gün",
                                  setSheetState,
                                ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.orange.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                "Yarım",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.orange,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          InkWell(
                            onTap:
                                () =>
                                    topluSecim(liste, "Tam Gün", setSheetState),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.green.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text(
                                "Tam",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.green,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 5),
                          InkWell(
                            onTap:
                                () => topluSecim(
                                  liste,
                                  mesaiMetni(seciliMesaiCarpani),
                                  setSheetState,
                                ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF8B5CF6,
                                ).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                "Mesai (${formatCarpan(seciliMesaiCarpani)}x)",
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF8B5CF6),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }

              return ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(24),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
                  child: Container(
                    height: MediaQuery.of(context).size.height * 0.85,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: isDark
                            ? [
                                const Color(0xFF0C0E14).withValues(alpha: 0.92),
                                const Color(0xFF040508).withValues(alpha: 0.96),
                              ]
                            : [
                                const Color(0xFFF8FAFC).withValues(alpha: 0.92),
                                const Color(0xFFE2E8F0).withValues(alpha: 0.96),
                              ],
                      ),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                      border: Border.all(
                        color: AppTheme.cardBorder(isDark),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(
                            alpha: isDark ? 0.65 : 0.15,
                          ),
                          blurRadius: 30,
                          offset: const Offset(0, -6),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                "Hızlı Yoklama",
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF0F172A),
                                ),
                              ),
                              IconButton(
                                icon: Icon(
                                  Icons.close_rounded,
                                  color:
                                      isDark
                                          ? Colors.white70
                                          : const Color(0xFF516772),
                                ),
                                onPressed: () => Navigator.pop(context),
                              ),
                            ],
                          ),
                        ),
                        // MESAI CARPANI AYARLAMA KARTI
                        Container(
                          margin: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color:
                                isDark
                                    ? const Color(
                                      0xFF1E1B2E,
                                    ).withValues(alpha: 0.70)
                                    : const Color(0xFFF5F3FF),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(
                                0xFF8B5CF6,
                              ).withValues(alpha: isDark ? 0.30 : 0.22),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.all(5),
                                        decoration: BoxDecoration(
                                          color: const Color(
                                            0xFF8B5CF6,
                                          ).withValues(alpha: 0.20),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.more_time_rounded,
                                          size: 16,
                                          color: Color(0xFF8B5CF6),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        "Mesai Çarpanı",
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              isDark
                                                  ? Colors.white
                                                  : const Color(0xFF1E1B2E),
                                        ),
                                      ),
                                    ],
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF8B5CF6),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      "${formatCarpan(seciliMesaiCarpani)}x",
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    ...[1.25, 1.5, 1.75, 2.0].map((carpan) {
                                      final bool secili =
                                          seciliMesaiCarpani == carpan;
                                      return Padding(
                                        padding: const EdgeInsets.only(
                                          right: 6,
                                        ),
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          onTap:
                                              () =>
                                                  guncelleMesaiCarpani(carpan),
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 11,
                                              vertical: 5,
                                            ),
                                            decoration: BoxDecoration(
                                              color:
                                                  secili
                                                      ? const Color(0xFF8B5CF6)
                                                      : (isDark
                                                          ? Colors.white
                                                              .withValues(
                                                                alpha: 0.05,
                                                              )
                                                          : Colors.white),
                                              borderRadius:
                                                  BorderRadius.circular(8),
                                              border: Border.all(
                                                color:
                                                    secili
                                                        ? const Color(
                                                          0xFF8B5CF6,
                                                        )
                                                        : (isDark
                                                            ? Colors.white
                                                                .withValues(
                                                                  alpha: 0.1,
                                                                )
                                                            : const Color(
                                                              0xFFDDD6FE,
                                                            )),
                                              ),
                                            ),
                                            child: Text(
                                              "${formatCarpan(carpan)}x",
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight:
                                                    secili
                                                        ? FontWeight.bold
                                                        : FontWeight.w600,
                                                color:
                                                    secili
                                                        ? Colors.white
                                                        : (isDark
                                                            ? Colors.white70
                                                            : const Color(
                                                              0xFF6D28D9,
                                                            )),
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                    InkWell(
                                      borderRadius: BorderRadius.circular(8),
                                      onTap: () => ozelCarpanSor(),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color:
                                              (![1.25, 1.5, 1.75, 2.0].contains(
                                                    seciliMesaiCarpani,
                                                  ))
                                                  ? const Color(0xFF8B5CF6)
                                                  : (isDark
                                                      ? Colors.white.withValues(
                                                        alpha: 0.05,
                                                      )
                                                      : Colors.white),
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          border: Border.all(
                                            color:
                                                (![
                                                      1.25,
                                                      1.5,
                                                      1.75,
                                                      2.0,
                                                    ].contains(
                                                      seciliMesaiCarpani,
                                                    ))
                                                    ? const Color(0xFF8B5CF6)
                                                    : (isDark
                                                        ? Colors.white
                                                            .withValues(
                                                              alpha: 0.1,
                                                            )
                                                        : const Color(
                                                          0xFFDDD6FE,
                                                        )),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.tune_rounded,
                                              size: 13,
                                              color:
                                                  (![
                                                        1.25,
                                                        1.5,
                                                        1.75,
                                                        2.0,
                                                      ].contains(
                                                        seciliMesaiCarpani,
                                                      ))
                                                      ? Colors.white
                                                      : (isDark
                                                          ? Colors.white70
                                                          : const Color(
                                                            0xFF6D28D9,
                                                          )),
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              (![1.25, 1.5, 1.75, 2.0].contains(
                                                    seciliMesaiCarpani,
                                                  ))
                                                  ? "${formatCarpan(seciliMesaiCarpani)}x"
                                                  : "Özel...",
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    (![
                                                          1.25,
                                                          1.5,
                                                          1.75,
                                                          2.0,
                                                        ].contains(
                                                          seciliMesaiCarpani,
                                                        ))
                                                        ? Colors.white
                                                        : (isDark
                                                            ? Colors.white70
                                                            : const Color(
                                                              0xFF6D28D9,
                                                            )),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Divider(
                          height: 1,
                          color:
                              isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : const Color(0xFFD9E6EC),
                        ),
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.all(16),
                            children: [
                              if (cekirdekEkip.isNotEmpty) ...[
                                buildGrupBaslik("Çekirdek Ekip", cekirdekEkip),
                                ...cekirdekEkip.map(buildIsciKart),
                              ] else if (misafirler.isEmpty) ...[
                                const Center(
                                  child: Padding(
                                    padding: EdgeInsets.all(20.0),
                                    child: Text("Kayıtlı işçi bulunamadı."),
                                  ),
                                ),
                              ],
                              if (misafirler.isNotEmpty) ...[
                                buildGrupBaslik("Misafirler", misafirler),
                                ...misafirler.map(buildIsciKart),
                              ],
                              const SizedBox(height: 20),
                              ElevatedButton.icon(
                                onPressed: () {
                                  TextEditingController adCtrl =
                                      TextEditingController();
                                  TextEditingController maasCtrl =
                                      TextEditingController();
                                  showDialog(
                                    context: context,
                                    builder:
                                        (dc) => AlertDialog(
                                          backgroundColor:
                                              isDark
                                                  ? const Color(0xFF0C0E14)
                                                  : Colors.white,
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(22),
                                            side: BorderSide(
                                              color: AppTheme.cardBorder(isDark),
                                            ),
                                          ),
                                          title: Text(
                                            "Misafir Ekle",
                                            style: TextStyle(
                                              fontWeight: FontWeight.w800,
                                              color:
                                                  isDark
                                                      ? Colors.white
                                                      : const Color(0xFF0F172A),
                                            ),
                                          ),
                                          content: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              TextField(
                                                controller: adCtrl,
                                                style: TextStyle(
                                                  color:
                                                      isDark
                                                          ? Colors.white
                                                          : Colors.black87,
                                                ),
                                                decoration: InputDecoration(
                                                  labelText: "Ad Soyad",
                                                  labelStyle: TextStyle(
                                                    color:
                                                        isDark
                                                            ? Colors.white60
                                                            : Colors.black54,
                                                  ),
                                                  enabledBorder:
                                                      UnderlineInputBorder(
                                                    borderSide: BorderSide(
                                                      color:
                                                          isDark
                                                              ? Colors.white24
                                                              : const Color(0xFFCBD5E1),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              TextField(
                                                controller: maasCtrl,
                                                keyboardType:
                                                    const TextInputType.numberWithOptions(
                                                      decimal: true,
                                                    ),
                                                inputFormatters: const [
                                                  SayiFormatlayici(),
                                                ],
                                                style: TextStyle(
                                                  color:
                                                      isDark
                                                          ? Colors.white
                                                          : Colors.black87,
                                                ),
                                                decoration: InputDecoration(
                                                  labelText:
                                                      "Günlük Yevmiye (TL)",
                                                  labelStyle: TextStyle(
                                                    color:
                                                        isDark
                                                            ? Colors.white60
                                                            : Colors.black54,
                                                  ),
                                                  enabledBorder:
                                                      UnderlineInputBorder(
                                                    borderSide: BorderSide(
                                                      color:
                                                          isDark
                                                              ? Colors.white24
                                                              : const Color(0xFFCBD5E1),
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed:
                                                  () => Navigator.pop(dc),
                                              child: Text(
                                                "İptal",
                                                style: TextStyle(
                                                  color:
                                                      isDark
                                                          ? Colors.white60
                                                          : Colors.black54,
                                                ),
                                              ),
                                            ),
                                            ElevatedButton(
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor: AppTheme.primary(context, listen: false),
                                                foregroundColor: Colors.white,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(12),
                                                ),
                                              ),
                                              onPressed: () async {
                                                if (adCtrl.text.isNotEmpty &&
                                                    maasCtrl.text.isNotEmpty) {
                                                  final isci = Isci(
                                                    ad: adCtrl.text.trim(),
                                                    gunlukMaas:
                                                        Formatlayici.parse(
                                                          maasCtrl.text,
                                                        ),
                                                    isciTuru: "Misafir",
                                                  );
                                                  final user =
                                                      Provider.of<UserModel?>(
                                                        context,
                                                        listen: false,
                                                      );
                                                  final servisi =
                                                      FirestoreServisi(
                                                        kullaniciId:
                                                            user?.uid ?? '',
                                                      );
                                                  await servisi.isciEkle(
                                                    widget.teamId,
                                                    isci,
                                                  );
                                                  setSheetState(() {
                                                    yerelIsciler.add(isci);
                                                    geciciDurumlar[isci.ad] =
                                                        "Tam Gün";
                                                  });
                                                  if (context.mounted) {
                                                    Navigator.pop(dc);
                                                  }
                                                }
                                              },
                                              child: const Text("Ekle"),
                                            ),
                                          ],
                                        ),
                                  );
                                },
                                icon: const Icon(Icons.person_add),
                                label: const Text("Misafir Ekle"),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.blueGrey,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SafeArea(
                          top: false,
                          minimum: const EdgeInsets.fromLTRB(24, 0, 24, 12),
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primary(context, listen: false),
                              foregroundColor: Colors.white,
                              minimumSize: const Size(double.infinity, 54),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            onPressed: () {
                              setMainModalState(() {
                                rapor.calisanlar.clear();
                                geciciDurumlar.forEach((id, seciliDurum) {
                                  if (seciliDurum != "Yok") {
                                    final isci = yerelIsciler.firstWhere(
                                      (i) => (i.id ?? i.ad) == id,
                                    );
                                    rapor.calisanlar.add(
                                      GunlukCalisma(
                                        isci: isci,
                                        durum: seciliDurum,
                                      ),
                                    );
                                  }
                                });
                              });
                              onDegisiklik();
                              Navigator.pop(context);
                            },
                            child: const Text(
                              "YOKLAMAYI ONAYLA",
                              style: TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
    );
  }

  Widget _buildYoklamaOption(
    String text,
    bool isSelected,
    Color color,
    bool isDark,
    VoidCallback onTap,
  ) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          padding: const EdgeInsets.symmetric(vertical: 11),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color:
                isSelected
                    ? color.withValues(alpha: isDark ? 0.92 : 0.16)
                    : (isDark
                        ? const Color(0xFF0F141B)
                        : Colors.white.withValues(alpha: 0.82)),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color:
                  isSelected
                      ? color.withValues(alpha: 0.90)
                      : (isDark
                          ? Colors.white.withValues(alpha: 0.08)
                          : const Color(0xFFD7E4EA)),
              width: 1,
            ),
            boxShadow:
                isSelected
                    ? [
                      BoxShadow(
                        color: color.withValues(alpha: isDark ? 0.18 : 0.14),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ]
                    : [],
          ),
          child: Text(
            text,
            style: TextStyle(
              color:
                  isSelected
                      ? (isDark ? Colors.white : color)
                      : (isDark ? Colors.white70 : const Color(0xFF516772)),
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }

  // --- RAPOR DÜZENLEME EKRANI ---
  Widget _buildKaydedilmemisDialog(BuildContext context) {
    final dialogDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        padding: const EdgeInsets.all(22),
        decoration: BoxDecoration(
          color: dialogDark ? const Color(0xFF161A20) : const Color(0xFFF7FBFD),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color:
                dialogDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFFD8EAF0),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: dialogDark ? 0.30 : 0.08),
              blurRadius: 22,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.orange,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    "Kaydedilmemi\u015f De\u011fi\u015fiklikler",
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color:
                          dialogDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              "Verileri kaydetmeden \u00e7\u0131kmak istiyor musunuz?",
              style: TextStyle(
                height: 1.45,
                color: dialogDark ? Colors.white70 : const Color(0xFF516772),
              ),
            ),
            const SizedBox(height: 20),
            LayoutBuilder(
              builder: (context, constraints) {
                final darEkran = constraints.maxWidth < 380;

                Widget iptalButon() => OutlinedButton(
                  onPressed: () => Navigator.pop(context, 'iptal'),
                  child: const Text(
                    "Vazge\u00e7",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );

                Widget kapatButon() => ElevatedButton(
                  onPressed: () => Navigator.pop(context, 'kapat'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text(
                    "Kaydetme",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );

                Widget kaydetButon() => ElevatedButton(
                  onPressed: () => Navigator.pop(context, 'kaydet'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text(
                    "Kaydet",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                );

                if (darEkran) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      iptalButon(),
                      const SizedBox(height: 8),
                      kapatButon(),
                      const SizedBox(height: 8),
                      kaydetButon(),
                    ],
                  );
                }

                return Row(
                  children: [
                    Expanded(child: iptalButon()),
                    const SizedBox(width: 10),
                    Expanded(child: kapatButon()),
                    const SizedBox(width: 10),
                    Expanded(child: kaydetButon()),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  void _puantajRehberiniGoster(BuildContext context, bool isDark) {
    showDialog(
      context: context,
      builder: (dialogCtx) {
        int aktifAdim = 0;
        final adimlar = [
          {
            'baslik': '1. Şantiye & Tarih Bilgisi',
            'aciklama':
                'Ekranın en üstünde üzerinde çalıştığınız şantiye ve seçili gün gösterilir. Sağdaki rozet raporun yeni mi yoksa daha önceden kayıtlı mı olduğunu belirtir.',
            'ikon': Icons.apartment_rounded,
            'renk': AppTheme.primary(context, listen: false),
          },
          {
            'baslik': '2. Personel Yoklaması & Puantaj',
            'aciklama':
                'Çalışan personelleri tek tek yoklayabilirsiniz. Tam gün, yarım gün, mesai saati ve izin durumlarını kart üzerindeki butonlardan kolayca belirleyin.',
            'ikon': Icons.group_rounded,
            'renk': const Color(0xFF3B82F6),
          },
          {
            'baslik': '3. Dünü Kopyala & Hızlı Yoklama',
            'aciklama':
                '"Dünü Kopyala" ile bir önceki günün tüm çalışan kadrosunu tek tıkla bugüne aktarabilirsiniz. "Hızlı Yoklama" ise tüm personelleri tek seferde "Geldi" durumuna getirir.',
            'ikon': Icons.copy_all_rounded,
            'renk': const Color(0xFF8B5CF6),
          },
          {
            'baslik': '4. Günlük Masraflar & Giderler',
            'aciklama':
                'Yemek, yakıt, malzeme ve saha harcamalarını tutarlarıyla birlikte ekleyin. Masrafların fiş ve fatura fotoğraflarını yükleyerek kayıt altına alın.',
            'ikon': Icons.payments_rounded,
            'renk': const Color(0xFFF59E0B),
          },
          {
            'baslik': '5. Ödeyen Kişi Seçimi',
            'aciklama':
                'Her masraf için harcamayı şirket kasasının mı yoksa hangi personelin cebinden ödediğini seçin. Çalışan seçildiğinde gider otomatik olarak işçinin alacağına yansıtılır.',
            'ikon': Icons.credit_card_rounded,
            'renk': const Color(0xFF06B6D4),
          },
          {
            'baslik': '6. Kaydet & Güncelle',
            'aciklama':
                'Tüm verileri doldurduktan sonra en alttaki büyük butona dokunarak raporu kaydedin. Rapor hem yerel cihazınıza hem de bulut veritabanına anında senkronize olur.',
            'ikon': Icons.check_circle_rounded,
            'renk': const Color(0xFF10B981),
          },
        ];

        return StatefulBuilder(
          builder: (context, setDialogState) {
            final adim = adimlar[aktifAdim];
            final Color adimRenk = adim['renk'] as Color;
            final IconData adimIkon = adim['ikon'] as IconData;

            return Dialog(
              backgroundColor: Colors.transparent,
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 24,
              ),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 420),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      (isDark ? const Color(0xFF1E2633) : Colors.white)
                          .withValues(alpha: isDark ? 0.98 : 0.96),
                      (isDark
                              ? const Color(0xFF0C1017)
                              : const Color(0xFFF1F5F9))
                          .withValues(alpha: isDark ? 0.99 : 0.98),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(26),
                  border: Border.all(
                    color: adimRenk.withValues(alpha: isDark ? 0.45 : 0.35),
                    width: 1.5,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(
                        alpha: isDark ? 0.40 : 0.12,
                      ),
                      blurRadius: 24,
                      offset: const Offset(0, 8),
                    ),
                    BoxShadow(
                      color: adimRenk.withValues(alpha: isDark ? 0.14 : 0.10),
                      blurRadius: 28,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(22.0),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Üst Bar: Başlık ve Kapat Butonu
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: adimRenk.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: adimRenk.withValues(alpha: 0.4),
                              ),
                            ),
                            child: Text(
                              "Adım ${aktifAdim + 1} / ${adimlar.length}",
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: adimRenk,
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => Navigator.of(dialogCtx).pop(),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      // Büyük Animasyonlu İkon Rozeti
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: adimRenk.withValues(alpha: 0.15),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: adimRenk.withValues(alpha: 0.5),
                            width: 2,
                          ),
                        ),
                        child: Icon(adimIkon, size: 42, color: adimRenk),
                      ),
                      const SizedBox(height: 18),
                      // Adım Başlığı
                      Text(
                        adim['baslik'] as String,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          letterSpacing: -0.3,
                        ),
                      ),
                      const SizedBox(height: 10),
                      // Adım Açıklaması
                      Text(
                        adim['aciklama'] as String,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          height: 1.45,
                          color:
                              isDark ? Colors.white70 : const Color(0xFF475569),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 22),
                      // Nokta Göstergeleri
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(adimlar.length, (idx) {
                          final secili = idx == aktifAdim;
                          return GestureDetector(
                            onTap: () => setDialogState(() => aktifAdim = idx),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              margin: const EdgeInsets.symmetric(horizontal: 3),
                              width: secili ? 22 : 7,
                              height: 7,
                              decoration: BoxDecoration(
                                color:
                                    secili
                                        ? adimRenk
                                        : (isDark
                                            ? Colors.white24
                                            : Colors.black12),
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          );
                        }),
                      ),
                      const SizedBox(height: 22),
                      // Butonlar: Geri & İleri/Tamamla
                      Row(
                        children: [
                          if (aktifAdim > 0)
                            Expanded(
                              flex: 1,
                              child: OutlinedButton(
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                  side: BorderSide(
                                    color:
                                        isDark
                                            ? Colors.white24
                                            : const Color(0xFFCBD5E1),
                                  ),
                                ),
                                onPressed: () {
                                  setDialogState(() {
                                    aktifAdim--;
                                  });
                                },
                                child: const Text(
                                  "Geri",
                                  style: TextStyle(fontWeight: FontWeight.w700),
                                ),
                              ),
                            ),
                          if (aktifAdim > 0) const SizedBox(width: 10),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: adimRenk,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                              onPressed: () {
                                if (aktifAdim < adimlar.length - 1) {
                                  setDialogState(() {
                                    aktifAdim++;
                                  });
                                } else {
                                  Navigator.of(dialogCtx).pop();
                                }
                              },
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    aktifAdim < adimlar.length - 1
                                        ? "İleri"
                                        : "Anladım, Başla",
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14.5,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Icon(
                                    aktifAdim < adimlar.length - 1
                                        ? Icons.arrow_forward_rounded
                                        : Icons.check_rounded,
                                    size: 18,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _raporSilOnayVeUygula(
    BuildContext dialogContext,
    FirestoreServisi servisi,
    GunlukSantiyeRaporu rapor, {
    VoidCallback? onSilindi,
  }) async {
    final rol = Provider.of<RolProvider>(context, listen: false);
    if (!rol.isGunlukRaporYazabilir) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Bu ekipte "İşçi" yetkisine sahipsiniz. Günlük rapor silme yetkiniz bulunmamaktadır.',
          ),
          backgroundColor: Color(0xFFD97706),
        ),
      );
      return;
    }

    final tarihMetni = DateFormat('d MMMM yyyy, EEEE', 'tr_TR').format(rapor.tarih);

    final onay = await GlassConfirmDialog.sor(
      context: dialogContext,
      baslik: 'Günlük Raporu Sil',
      aciklama:
          '${rapor.santiyeAdi} şantiyesinin $tarihMetni tarihli günlük raporunu silmek istediğinize emin misiniz?\n\nBu güne ait puantaj ve masraf kayıtları kalıcı olarak silinecektir.',
      ikon: Icons.delete_outline_rounded,
      onayMetni: 'Raporu Sil',
      iptalMetni: 'Vazgeç',
      tehlikeliMi: true,
    );

    if (onay != true) return;

    final messenger = ScaffoldMessenger.maybeOf(context);
    try {
      await servisi.raporSil(widget.teamId, rapor);
      onSilindi?.call();
      if (mounted && messenger != null && messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(
                  Icons.delete_sweep_rounded,
                  color: Colors.white,
                  size: 19,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${rapor.santiyeAdi} günlük raporu silindi.',
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.red.shade600,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted && messenger != null && messenger.mounted) {
        messenger.showSnackBar(
          SnackBar(
            content: Text('Rapor silinirken hata oluştu: $e'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  void _raporDuzenle(
    BuildContext context,
    FirestoreServisi servisi,
    String santiyeAdi,
    GunlukSantiyeRaporu? mevcutRapor,
    List<Isci> tumIsciler,
    List<GunlukSantiyeRaporu> seciliGunRaporlari,
    List<GunlukSantiyeRaporu> tumRaporlar,
  ) {
    final rol = Provider.of<RolProvider>(context, listen: false);
    if (!rol.isGunlukRaporYazabilir) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text(
            'Bu ekipte "İşçi" yetkisine sahipsiniz. Günlük rapor kaydını yalnızca ekip yöneticileri girebilir.',
          ),
          backgroundColor: Color(0xFFD97706),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final rapor =
        mevcutRapor ??
        GunlukSantiyeRaporu(santiyeAdi: santiyeAdi, tarih: _seciliGun);
    final digerSantiyeAnahtarlari = _raporlardakiIsciAnahtarlari(
      seciliGunRaporlari.where((kayit) => kayit.santiyeAdi != santiyeAdi),
    );
    final kullanilabilirIsciler = _gunIcinSecilebilirIsciler(
      tumIsciler: tumIsciler,
      seciliGunRaporlari: seciliGunRaporlari,
      aktifSantiyeAdi: santiyeAdi,
      aktifRapor: rapor,
    );

    final benzinCtrl = TextEditingController(
      text: Formatlayici.inputMetni(rapor.benzinGideri),
    );
    final yemekCtrl = TextEditingController(
      text: Formatlayici.inputMetni(rapor.yemekGideri),
    );
    final ekMasrafCtrl = TextEditingController(
      text: Formatlayici.inputMetni(rapor.ekMasraflar),
    );
    final aciklamaCtrl = TextEditingController(text: rapor.aciklama);
    String? benzinHarcayanId = rapor.benzinGideriIsciId;
    String? benzinHarcayanAd = rapor.benzinGideriIsciAdi;
    String? yemekHarcayanId = rapor.yemekGideriIsciId;
    String? yemekHarcayanAd = rapor.yemekGideriIsciAdi;
    String? ekMasrafHarcayanId = rapor.ekMasraflarIsciId;
    String? ekMasrafHarcayanAd = rapor.ekMasraflarIsciAdi;

    final bool dahaOnceGirildi = mevcutRapor != null;
    bool degisiklikVar = false;
    bool kaydetmeDevamEdiyor = false;

    void dunuKopyala(BuildContext modalCtx, StateSetter setModalState) {
      final oncekiRaporlar =
          tumRaporlar
              .where(
                (r) =>
                    r.santiyeAdi == santiyeAdi && r.tarih.isBefore(_seciliGun),
              )
              .toList();
      if (oncekiRaporlar.isEmpty) {
        showDialog(
          context: modalCtx,
          builder:
              (c) => AlertDialog(
                title: const Text('Bilgi'),
                content: const Text('Kopyalanacak geçmiş kayıt bulunamadı.'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Tamam'),
                  ),
                ],
              ),
        );
        return;
      }
      oncekiRaporlar.sort((a, b) => b.tarih.compareTo(a.tarih));
      final sonRapor = oncekiRaporlar.first;

      bool kopyalandi = false;
      for (var calisan in sonRapor.calisanlar) {
        if (!rapor.calisanlar.any(
          (c) =>
              (c.isci.id != null &&
                  c.isci.id!.isNotEmpty &&
                  c.isci.id == calisan.isci.id) ||
              c.isci.ad == calisan.isci.ad,
        )) {
          rapor.calisanlar.add(
            GunlukCalisma(isci: calisan.isci, durum: calisan.durum),
          );
          kopyalandi = true;
        }
      }

      if (kopyalandi) {
        degisiklikVar = true;
        setModalState(() {});
        showDialog(
          context: modalCtx,
          builder:
              (c) => AlertDialog(
                title: const Text('Başarılı'),
                content: const Text('Dünkü kayıtlar başarıyla kopyalandı!'),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Tamam'),
                  ),
                ],
              ),
        );
      } else {
        showDialog(
          context: modalCtx,
          builder:
              (c) => AlertDialog(
                title: const Text('Bilgi'),
                content: const Text(
                  'Dünkü tüm işçiler zaten bu raporda mevcut.',
                ),
                actions: [
                  TextButton(
                    onPressed: () => Navigator.pop(c),
                    child: const Text('Tamam'),
                  ),
                ],
              ),
        );
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent, // 1. ARKA PLAN ŞEFFAF
      builder:
          (ctx) => StatefulBuilder(
            builder: (ctx, setModalState) {
              final bool isDark = Theme.of(ctx).brightness == Brightness.dark;

              Future<void> verileriKaydet() async {
                if (kaydetmeDevamEdiyor) return;
                setModalState(() => kaydetmeDevamEdiyor = true);
                bool modalKapandi = false;
                final bool isOfflineBaslangic =
                    ConnectivitySyncService.instance.isOffline;
                final ScaffoldMessengerState? messenger =
                    mounted ? ScaffoldMessenger.maybeOf(context) : null;
                rapor.benzinGideri = Formatlayici.parse(benzinCtrl.text);
                rapor.yemekGideri = Formatlayici.parse(yemekCtrl.text);
                rapor.ekMasraflar = Formatlayici.parse(ekMasrafCtrl.text);
                rapor.benzinGideriIsciId =
                    rapor.benzinGideri > 0 ? benzinHarcayanId : null;
                rapor.benzinGideriIsciAdi =
                    rapor.benzinGideri > 0 ? benzinHarcayanAd : null;
                rapor.yemekGideriIsciId =
                    rapor.yemekGideri > 0 ? yemekHarcayanId : null;
                rapor.yemekGideriIsciAdi =
                    rapor.yemekGideri > 0 ? yemekHarcayanAd : null;
                rapor.ekMasraflarIsciId =
                    rapor.ekMasraflar > 0 ? ekMasrafHarcayanId : null;
                rapor.ekMasraflarIsciAdi =
                    rapor.ekMasraflar > 0 ? ekMasrafHarcayanAd : null;
                rapor.aciklama = aciklamaCtrl.text.trim();
                rapor.calisanlar.removeWhere((calisma) {
                  final anahtarlar = _isciEslesmeAnahtarlari(calisma.isci);
                  return anahtarlar.any(digerSantiyeAnahtarlari.contains);
                });
                try {
                  await servisi.raporKaydet(widget.teamId, rapor);

                  if (widget.baslatRehber && mounted) {
                    await TurServisi.adim3Isaretle();
                    if (!ctx.mounted) return;
                    await showDialog(
                      context: ctx,
                      barrierDismissible: false,
                      builder:
                          (dialogContext) => AlertDialog(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                            title: const Column(
                              children: [
                                Icon(
                                  Icons.celebration,
                                  color: Colors.amber,
                                  size: 60,
                                ),
                                SizedBox(height: 16),
                                Text(
                                  "Tebrikler!",
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                            content: const Text(
                              "İlk günlük raporunuzu başarıyla girdiniz.\nArtık uygulamayı kullanmaya hazırsınız!",
                              textAlign: TextAlign.center,
                              style: TextStyle(fontSize: 16),
                            ),
                            actionsAlignment: MainAxisAlignment.center,
                            actions: [
                              ElevatedButton(
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.green,
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 32,
                                    vertical: 14,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                onPressed: () {
                                  Navigator.of(dialogContext).pop();
                                  modalKapandi = true;
                                  if (ctx.mounted) {
                                    Navigator.of(ctx).pop();
                                  }
                                },
                                child: const Text(
                                  "Uygulamayı Kullanmaya Hazırsınız",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                    );
                  } else if (ctx.mounted) {
                    final isOffline =
                        ConnectivitySyncService.instance.isOffline ||
                        isOfflineBaslangic;
                    modalKapandi = true;
                    Navigator.of(ctx).pop();
                    if (mounted && messenger != null && messenger.mounted) {
                      messenger.showSnackBar(
                        SnackBar(
                          content: Row(
                            children: [
                              Icon(
                                isOffline
                                    ? Icons.cloud_off_rounded
                                    : Icons.check_circle_rounded,
                                color: Colors.white,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  isOffline
                                      ? "Rapor telefonunuza kaydedildi. İnternet olduğunda otomatik eşitlenecektir."
                                      : "Rapor başarıyla kaydedildi.",
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            ],
                          ),
                          backgroundColor:
                              isOffline
                                  ? const Color(0xFFD97706)
                                  : const Color(0xFF16A34A),
                          duration: const Duration(seconds: 4),
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      );
                    }
                    if (mounted) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted) {
                          PuanlamaServisi.islemSonrasiKontrolEtVeGoster(
                            context,
                          );
                        }
                      });
                    }
                  }
                } finally {
                  if (!modalKapandi && ctx.mounted) {
                    setModalState(() => kaydetmeDevamEdiyor = false);
                  }
                }
              }

              Future<bool> onWillPop() async {
                if (kaydetmeDevamEdiyor) return false;
                if (!degisiklikVar) return true;
                final sonuc = await showDialog<String>(
                  context: ctx,
                  builder: (c) => _buildKaydedilmemisDialog(c),
                );
                if (sonuc == 'kaydet') {
                  await verileriKaydet();
                  return false;
                } else if (sonuc == 'kapat') {
                  return true;
                }
                return false;
              }

              Future<void> kapatmayiDene() async {
                if (await onWillPop() && ctx.mounted) {
                  Navigator.of(ctx).pop();
                }
              }

              return PopScope(
                canPop: !degisiklikVar,
                onPopInvokedWithResult: (didPop, result) async {
                  if (didPop) return;
                  await kapatmayiDene();
                },

                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: const [0.0, 0.18, 0.52, 1.0],
                      colors:
                          isDark
                              ? const [
                                Color(0xFF020304),
                                Color(0xFF06080B),
                                Color(0xFF0A1115),
                                Color(0xFF07090C),
                              ]
                              : const [
                                Color(0xFFF8FCFE),
                                Color(0xFFF2F8FC),
                                Color(0xFFEAF2F8),
                                Color(0xFFE4EDF5),
                              ],
                    ),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(24),
                    ),
                    border: Border(
                      top: BorderSide(
                        color:
                            isDark
                                ? Colors.white.withValues(alpha: 0.14)
                                : const Color(
                                  0xFFBFD0D6,
                                ).withValues(alpha: 0.85),
                        width: 1.2,
                      ),
                    ),
                  ),
                  padding: EdgeInsets.only(
                    bottom: MediaQuery.of(ctx).viewInsets.bottom,
                  ),
                  child: DraggableScrollableSheet(
                    initialChildSize: 1.0,
                    maxChildSize: 1.0,
                    minChildSize: 1.0,
                    expand: true,
                    builder:
                        (_, scrollController) => Column(
                          children: [
                            // Tutamaç
                            Center(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: kapatmayiDene,
                                onVerticalDragEnd: (details) async {
                                  if ((details.primaryVelocity ?? 0) > 0) {
                                    await kapatmayiDene();
                                  }
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 10,
                                    horizontal: 24,
                                  ),
                                  child: Container(
                                    width: 40,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: Colors.grey.withValues(
                                        alpha: 0.35,
                                      ),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                            Expanded(
                              child: ListView(
                                controller: scrollController,
                                padding: const EdgeInsets.all(24),
                                children: [
                                  // Şantiye Başlık Kartı (Sade & Minimal Cam Tasarım) 🏢
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: AppTheme.cardGradient(isDark),
                                      ),
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: AppTheme.cardBorder(isDark),
                                        width: 1.2,
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: Colors.black.withValues(
                                            alpha: isDark ? 0.25 : 0.05,
                                          ),
                                          blurRadius: 14,
                                          offset: const Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                    child: Row(
                                      children: [
                                        // Sol: Kapat Tuşu
                                        Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            borderRadius:
                                                BorderRadius.circular(10),
                                            onTap: kapatmayiDene,
                                            child: Container(
                                              padding: const EdgeInsets.all(6),
                                              decoration: BoxDecoration(
                                                color: (isDark
                                                        ? Colors.white
                                                        : Colors.black)
                                                    .withValues(alpha: 0.07),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: (isDark
                                                          ? Colors.white
                                                          : Colors.black)
                                                      .withValues(alpha: 0.12),
                                                ),
                                              ),
                                              child: const Icon(
                                                Icons.close_rounded,
                                                size: 16,
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),

                                        // Orta: Şantiye Adı ve Tarih (Minimal ve kompakt)
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.center,
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Text(
                                                santiyeAdi,
                                                textAlign: TextAlign.center,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 15.5,
                                                  fontWeight: FontWeight.w800,
                                                  letterSpacing: -0.3,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Row(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                                  Icon(
                                                    Icons.calendar_today_rounded,
                                                    size: 11,
                                                    color: AppTheme.contrastIcon(
                                                      context,
                                                      isDark: isDark,
                                                    ),
                                                  ),
                                                  const SizedBox(width: 4),
                                                  Flexible(
                                                    child: Text(
                                                      DateFormat(
                                                        'd MMM EEEE',
                                                        'tr_TR',
                                                      ).format(_seciliGun),
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        fontSize: 11.5,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color:
                                                            isDark
                                                                ? Colors.white70
                                                                : const Color(
                                                                  0xFF334155,
                                                                ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),

                                        // Sağ: Rapor Durum Rozeti & Yardım İkonu
                                        Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 7,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: (dahaOnceGirildi
                                                        ? AppTheme.primary(context, listen: false)
                                                        : const Color(0xFF3B82F6))
                                                    .withValues(
                                                      alpha: isDark ? 0.22 : 0.14,
                                                    ),
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: (dahaOnceGirildi
                                                          ? AppTheme.primary(context, listen: false)
                                                          : const Color(0xFF3B82F6))
                                                      .withValues(alpha: 0.4),
                                                ),
                                              ),
                                              child: Text(
                                                dahaOnceGirildi ? "Kayıtlı" : "Yeni",
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.w800,
                                                  color:
                                                      dahaOnceGirildi
                                                          ? AppTheme.primary(context, listen: false)
                                                          : const Color(0xFF3B82F6),
                                                ),
                                              ),
                                            ),
                                            if (dahaOnceGirildi) ...[
                                              const SizedBox(width: 6),
                                              Material(
                                                color: Colors.transparent,
                                                child: InkWell(
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                  onTap:
                                                      kaydetmeDevamEdiyor
                                                          ? null
                                                          : () =>
                                                              _raporSilOnayVeUygula(
                                                                ctx,
                                                                servisi,
                                                                mevcutRapor,
                                                                onSilindi: () {
                                                                  if (ctx
                                                                      .mounted) {
                                                                    Navigator.of(
                                                                      ctx,
                                                                    ).pop();
                                                                  }
                                                                },
                                                              ),
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.all(6),
                                                    decoration: BoxDecoration(
                                                      color: Colors.red
                                                          .withValues(
                                                            alpha:
                                                                isDark
                                                                    ? 0.20
                                                                    : 0.12,
                                                          ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            10,
                                                          ),
                                                      border: Border.all(
                                                        color: Colors.red
                                                            .withValues(
                                                              alpha: 0.45,
                                                            ),
                                                      ),
                                                    ),
                                                    child: Icon(
                                                      Icons
                                                          .delete_outline_rounded,
                                                      size: 16,
                                                      color:
                                                          Colors.red.shade400,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                            const SizedBox(width: 6),
                                            Material(
                                              color: Colors.transparent,
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                onTap:
                                                    () => _puantajRehberiniGoster(
                                                      ctx,
                                                      isDark,
                                                    ),
                                                child: Container(
                                                  padding:
                                                      const EdgeInsets.all(6),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFF14B8A6,
                                                    ).withValues(
                                                      alpha: isDark ? 0.20 : 0.14,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(10),
                                                    border: Border.all(
                                                      color: const Color(
                                                        0xFF14B8A6,
                                                      ).withValues(alpha: 0.45),
                                                    ),
                                                  ),
                                                  child: const Icon(
                                                    Icons.help_outline_rounded,
                                                    size: 15,
                                                    color: Color(0xFF14B8A6),
                                                  ),
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 22),

                                  // Çalışan Personeller Başlığı (Ortalanmış) 👥
                                  Center(
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Container(
                                          width: 26,
                                          height: 1.5,
                                          decoration: BoxDecoration(
                                            color: const Color(
                                              0xFF14B8A6,
                                            ).withValues(alpha: 0.45),
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        const Icon(
                                          Icons.group_rounded,
                                          size: 18,
                                          color: Color(0xFF14B8A6),
                                        ),
                                        const SizedBox(width: 8),
                                        const Text(
                                          "Çalışan Personeller",
                                          style: TextStyle(
                                            fontSize: 16.5,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: 0.3,
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Container(
                                          width: 26,
                                          height: 1.5,
                                          decoration: BoxDecoration(
                                            color: const Color(
                                              0xFF14B8A6,
                                            ).withValues(alpha: 0.45),
                                            borderRadius: BorderRadius.circular(
                                              2,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),

                                  // Dünü Kopyala ve Hızlı Yoklama Butonları (Yan Yana)
                                  Row(
                                    children: [
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          icon: const Icon(
                                            Icons.copy_rounded,
                                            size: 15,
                                          ),
                                          label: const Text(
                                            "Dünü Kopyala",
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                isDark
                                                    ? const Color(0xFF1E293B)
                                                    : const Color(0xFFF1F5F9),
                                            foregroundColor:
                                                isDark
                                                    ? Colors.white
                                                    : const Color(0xFF1E293B),
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 11,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                              side: BorderSide(
                                                color:
                                                    isDark
                                                        ? Colors.white12
                                                        : const Color(
                                                          0xFFCBD5E1,
                                                        ),
                                                width: 1,
                                              ),
                                            ),
                                            elevation: 0,
                                          ),
                                          onPressed:
                                              () => dunuKopyala(
                                                ctx,
                                                setModalState,
                                              ),
                                        ),
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: ElevatedButton.icon(
                                          key: _hizliYoklamaKey,
                                          icon: const Icon(
                                            Icons.playlist_add_check_rounded,
                                            size: 19,
                                          ),
                                          label: const Text(
                                            "Hızlı Yoklama",
                                            style: TextStyle(
                                              fontSize: 12.5,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: const Color(
                                              0xFFEF7C00,
                                            ),
                                            foregroundColor: Colors.white,
                                            padding: const EdgeInsets.symmetric(
                                              vertical: 11,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(14),
                                            ),
                                            elevation: 2,
                                          ),
                                          onPressed:
                                              () => _hizliYoklamaBaslat(
                                                context,
                                                rapor,
                                                kullanilabilirIsciler,
                                                setModalState,
                                                () => degisiklikVar = true,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 16),

                                  // Çalışan Listesi (Ana Ekran Kutucuk Tasarımı)
                                  if (rapor.calisanlar.isEmpty)
                                    Container(
                                      padding: const EdgeInsets.all(20),
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: AppTheme.cardGradient(isDark),
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        border: Border.all(
                                          color: AppTheme.cardBorder(isDark),
                                        ),
                                      ),
                                      child: const Center(
                                        child: Text(
                                          "Henüz çalışan eklenmedi.",
                                          style: TextStyle(
                                            color: Colors.grey,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    )
                                  else
                                    ...rapor.calisanlar.map(
                                      (c) => Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 8,
                                        ),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors: AppTheme.cardGradient(isDark),
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            16,
                                          ),
                                          border: Border.all(
                                            color: AppTheme.cardBorder(isDark),
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black.withValues(
                                                alpha: isDark ? 0.16 : 0.04,
                                              ),
                                              blurRadius: 8,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: Row(
                                          children: [
                                            CircleAvatar(
                                              radius: 17,
                                              backgroundColor: const Color(
                                                0xFF14B8A6,
                                              ).withValues(alpha: 0.18),
                                              child: Text(
                                                c.isci.ad.isEmpty
                                                    ? "?"
                                                    : c.isci.ad[0]
                                                        .toUpperCase(),
                                                style: const TextStyle(
                                                  color: Color(0xFF14B8A6),
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 13,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    c.isci.ad,
                                                    style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      fontSize: 14.5,
                                                      color:
                                                          isDark
                                                              ? Colors.white
                                                              : const Color(
                                                                0xFF0F172A,
                                                              ),
                                                    ),
                                                  ),
                                                  const SizedBox(height: 3),
                                                  InkWell(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          6,
                                                        ),
                                                    onTap: () {
                                                      setModalState(() {
                                                        degisiklikVar = true;
                                                        final idx = rapor
                                                            .calisanlar
                                                            .indexOf(c);
                                                        if (idx != -1) {
                                                          String yeniDurum;
                                                          if (c.durum.contains(
                                                            'Tam',
                                                          )) {
                                                            yeniDurum =
                                                                'Mesai (1.5x)';
                                                          } else if (c.durum
                                                              .contains(
                                                                'Mesai',
                                                              )) {
                                                            yeniDurum =
                                                                'Yarım Gün';
                                                          } else {
                                                            yeniDurum =
                                                                'Tam Gün';
                                                          }
                                                          rapor.calisanlar[idx] =
                                                              GunlukCalisma(
                                                                isci: c.isci,
                                                                durum:
                                                                    yeniDurum,
                                                              );
                                                        }
                                                      });
                                                    },
                                                    child: Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 7,
                                                            vertical: 2,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color: (c.durum
                                                                    .contains(
                                                                      'Mesai',
                                                                    )
                                                                ? const Color(
                                                                  0xFF8B5CF6,
                                                                )
                                                                : (c.durum
                                                                        .contains(
                                                                          'Tam',
                                                                        )
                                                                    ? const Color(
                                                                      0xFF10B981,
                                                                    )
                                                                    : const Color(
                                                                      0xFFF59E0B,
                                                                    )))
                                                            .withValues(
                                                              alpha: 0.18,
                                                            ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              6,
                                                            ),
                                                      ),
                                                      child: Text(
                                                        c.durum,
                                                        style: TextStyle(
                                                          fontSize: 10.5,
                                                          color:
                                                              c.durum.contains(
                                                                    'Mesai',
                                                                  )
                                                                  ? const Color(
                                                                    0xFF8B5CF6,
                                                                  )
                                                                  : (c.durum.contains(
                                                                        'Tam',
                                                                      )
                                                                      ? const Color(
                                                                        0xFF10B981,
                                                                      )
                                                                      : const Color(
                                                                        0xFFF59E0B,
                                                                      )),
                                                          fontWeight:
                                                              FontWeight.w700,
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.delete_outline_rounded,
                                                color: Colors.redAccent,
                                                size: 20,
                                              ),
                                              padding: EdgeInsets.zero,
                                              constraints:
                                                  const BoxConstraints(),
                                              onPressed:
                                                  () => setModalState(() {
                                                    rapor.calisanlar.remove(c);
                                                    degisiklikVar = true;
                                                  }),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),

                                  // ==========================================
                                  // GÜNLÜK MASRAFLAR (YENİLENMİŞ TASARIM) 💰
                                  // ==========================================
                                  Builder(
                                    builder: (context) {
                                      final double toplamYemek =
                                          Formatlayici.parse(yemekCtrl.text);
                                      final double toplamBenzin =
                                          Formatlayici.parse(benzinCtrl.text);
                                      final double toplamEk =
                                          Formatlayici.parse(ekMasrafCtrl.text);
                                      final double toplamMasraf =
                                          toplamYemek + toplamBenzin + toplamEk;
                                      final santiyedekiIsciler =
                                          rapor.calisanlar
                                              .map((c) => c.isci)
                                              .toList();

                                      return Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          const SizedBox(height: 24),
                                          // Toplam Masraf Başlık & Canlı Özet Kartı (Ana Ekran Cam Kutu Tasarımı)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 14,
                                              vertical: 12,
                                            ),
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                colors: AppTheme.cardGradient(isDark),
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                              border: Border.all(
                                                color:
                                                    toplamMasraf > 0
                                                        ? const Color(
                                                          0xFF14B8A6,
                                                        ).withValues(alpha: 0.5)
                                                        : AppTheme.cardBorder(isDark),
                                                width: 1,
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(
                                                        alpha:
                                                            isDark
                                                                ? 0.16
                                                                : 0.04,
                                                      ),
                                                  blurRadius: 10,
                                                  offset: const Offset(0, 3),
                                                ),
                                              ],
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.all(
                                                    8,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFF14B8A6,
                                                    ).withValues(alpha: 0.15),
                                                    shape: BoxShape.circle,
                                                  ),
                                                  child: const Icon(
                                                    Icons.payments_rounded,
                                                    size: 18,
                                                    color: Color(0xFF14B8A6),
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                // Başlık (Tek satır, sade)
                                                const Expanded(
                                                  child: Text(
                                                    "Günlük Masraflar",
                                                    style: TextStyle(
                                                      fontSize: 15.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                    ),
                                                  ),
                                                ),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 5,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color: const Color(
                                                      0xFF14B8A6,
                                                    ).withValues(
                                                      alpha:
                                                          isDark ? 0.22 : 0.12,
                                                    ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                  ),
                                                  child: Text(
                                                    "${toplamMasraf.toStringAsFixed(2)} TL",
                                                    style: TextStyle(
                                                      fontSize: 13.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      color:
                                                          isDark
                                                              ? const Color(
                                                                0xFF5EEAD4,
                                                              )
                                                              : const Color(
                                                                0xFF0F766E,
                                                              ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),

                                          const SizedBox(height: 14),

                                          // 1. YEMEK GİDERİ (BAŞTA) 🍲
                                          _buildGiderKarti(
                                            context: context,
                                            baslik: "Yemek Gideri",
                                            altBaslik:
                                                "Öğle yemeği, kumanya, su vb.",
                                            icon: Icons.restaurant_rounded,
                                            temaRengi: const Color(0xFFF59E0B),
                                            controller: yemekCtrl,
                                            seciliIsciAdi: yemekHarcayanAd,
                                            seciliIsciId: yemekHarcayanId,
                                            santiyedekiIsciler:
                                                santiyedekiIsciler,
                                            tumIsciler: tumIsciler,
                                            onIsciSecildi: (isci) {
                                              setModalState(() {
                                                yemekHarcayanId = isci?.id;
                                                yemekHarcayanAd = isci?.ad;
                                                degisiklikVar = true;
                                              });
                                            },
                                            onChanged:
                                                () => setModalState(
                                                  () => degisiklikVar = true,
                                                ),
                                            isDark: isDark,
                                          ),

                                          // 2. BENZİN GİDERİ ⛽
                                          _buildGiderKarti(
                                            context: context,
                                            baslik: "Benzin / Yakıt Gideri",
                                            altBaslik:
                                                "Akaryakıt, mazot, jeneratör yakıtı",
                                            icon:
                                                Icons.local_gas_station_rounded,
                                            temaRengi: const Color(0xFF0284C7),
                                            controller: benzinCtrl,
                                            seciliIsciAdi: benzinHarcayanAd,
                                            seciliIsciId: benzinHarcayanId,
                                            santiyedekiIsciler:
                                                santiyedekiIsciler,
                                            tumIsciler: tumIsciler,
                                            onIsciSecildi: (isci) {
                                              setModalState(() {
                                                benzinHarcayanId = isci?.id;
                                                benzinHarcayanAd = isci?.ad;
                                                degisiklikVar = true;
                                              });
                                            },
                                            onChanged:
                                                () => setModalState(
                                                  () => degisiklikVar = true,
                                                ),
                                            isDark: isDark,
                                          ),

                                          // 3. EK MASRAFLAR 🛒
                                          _buildGiderKarti(
                                            context: context,
                                            baslik: "Ek Masraflar",
                                            altBaslik:
                                                "Hırdavat, sarf malzeme, nakliye",
                                            icon:
                                                Icons.add_shopping_cart_rounded,
                                            temaRengi: const Color(0xFF8B5CF6),
                                            controller: ekMasrafCtrl,
                                            seciliIsciAdi: ekMasrafHarcayanAd,
                                            seciliIsciId: ekMasrafHarcayanId,
                                            santiyedekiIsciler:
                                                santiyedekiIsciler,
                                            tumIsciler: tumIsciler,
                                            onIsciSecildi: (isci) {
                                              setModalState(() {
                                                ekMasrafHarcayanId = isci?.id;
                                                ekMasrafHarcayanAd = isci?.ad;
                                                degisiklikVar = true;
                                              });
                                            },
                                            onChanged:
                                                () => setModalState(
                                                  () => degisiklikVar = true,
                                                ),
                                            isDark: isDark,
                                          ),

                                          const SizedBox(height: 16),
                                          // AÇIKLAMA / NOT ALANI 📝
                                          const Text(
                                            "Açıklama / Saha Notu",
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          const SizedBox(height: 8),
                                          Container(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topLeft,
                                                end: Alignment.bottomRight,
                                                colors: AppTheme.cardGradient(isDark),
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(18),
                                              border: Border.all(
                                                color: AppTheme.cardBorder(isDark),
                                              ),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: Colors.black
                                                      .withValues(
                                                        alpha:
                                                            isDark
                                                                ? 0.16
                                                                : 0.04,
                                                      ),
                                                  blurRadius: 10,
                                                  offset: const Offset(0, 3),
                                                ),
                                              ],
                                            ),
                                            child: TextField(
                                              controller: aciklamaCtrl,
                                              maxLines: 3,
                                              style: TextStyle(
                                                fontSize: 14,
                                                color:
                                                    isDark
                                                        ? Colors.white
                                                        : const Color(
                                                          0xFF0F172A,
                                                        ),
                                              ),
                                              decoration: InputDecoration(
                                                hintText:
                                                    "Bugün yapılan işler, beton dökümü, teslimat notları...",
                                                hintStyle: TextStyle(
                                                  fontSize: 13,
                                                  color:
                                                      isDark
                                                          ? Colors.white38
                                                          : const Color(
                                                            0xFF94A3B8,
                                                          ),
                                                ),
                                                prefixIcon: Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                        bottom: 34,
                                                      ),
                                                  child: Icon(
                                                    Icons.edit_note_rounded,
                                                    color:
                                                        isDark
                                                            ? Colors.white60
                                                            : const Color(
                                                              0xFF64748B,
                                                            ),
                                                    size: 24,
                                                  ),
                                                ),
                                                border: InputBorder.none,
                                                contentPadding:
                                                    const EdgeInsets.fromLTRB(
                                                      4,
                                                      14,
                                                      14,
                                                      14,
                                                    ),
                                              ),
                                              onChanged:
                                                  (val) => setModalState(
                                                    () => degisiklikVar = true,
                                                  ),
                                            ),
                                          ),
                                        ],
                                      );
                                    },
                                  ),

                                  const SizedBox(height: 32),
                                  SafeArea(
                                    top: false,
                                    minimum: const EdgeInsets.only(bottom: 12),
                                    child: Container(
                                      width: double.infinity,
                                      height: 54,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors:
                                              dahaOnceGirildi
                                                  ? const [
                                                    Color(0xFF0D9488),
                                                    Color(0xFF0F766E),
                                                  ]
                                                  : const [
                                                    Color(0xFF16A34A),
                                                    Color(0xFF15803D),
                                                  ],
                                        ),
                                        borderRadius: BorderRadius.circular(16),
                                        boxShadow: [
                                          BoxShadow(
                                            color: (dahaOnceGirildi
                                                    ? AppTheme.secondary(context, listen: false)
                                                    : const Color(0xFF16A34A))
                                                .withValues(alpha: 0.35),
                                            blurRadius: 12,
                                            offset: const Offset(0, 4),
                                          ),
                                        ],
                                      ),
                                      child: ElevatedButton(
                                        key: _kaydetKapatKey,
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor: Colors.transparent,
                                          shadowColor: Colors.transparent,
                                          foregroundColor: Colors.white,
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                          ),
                                        ),
                                        onPressed:
                                            kaydetmeDevamEdiyor
                                                ? null
                                                : verileriKaydet,
                                        child:
                                            kaydetmeDevamEdiyor
                                                ? const SizedBox(
                                                  height: 22,
                                                  width: 22,
                                                  child: CircularProgressIndicator(
                                                    strokeWidth: 2.4,
                                                    valueColor:
                                                        AlwaysStoppedAnimation<
                                                          Color
                                                        >(Colors.white),
                                                  ),
                                                )
                                                : Row(
                                                  mainAxisAlignment:
                                                      MainAxisAlignment.center,
                                                  children: [
                                                    Icon(
                                                      dahaOnceGirildi
                                                          ? Icons.sync_rounded
                                                          : Icons
                                                              .check_circle_rounded,
                                                      size: 20,
                                                    ),
                                                    const SizedBox(width: 8),
                                                    Text(
                                                      dahaOnceGirildi
                                                          ? "KAYDET VE GÜNCELLE"
                                                          : "KAYDET VE KAPAT",
                                                      style: const TextStyle(
                                                        fontSize: 15.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        letterSpacing: 0.8,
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
                          ],
                        ),
                  ),
                ),
              );
            },
          ),
    );
  }

  Future<Isci?> _harcamaIscisiSec(
    BuildContext context,
    List<Isci> tumIsciler,
    String? seciliIsciAdi, {
    List<Isci>? santiyedekiIsciler,
  }) async {
    return showModalBottomSheet<Isci?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        final isDark = Theme.of(sheetContext).brightness == Brightness.dark;
        String aramaMetni = '';

        return StatefulBuilder(
          builder: (dialogCtx, setSheetState) {
            final filtrelenmisTum =
                tumIsciler.where((isci) {
                  if (aramaMetni.isEmpty) return true;
                  return isci.ad.toLowerCase().contains(
                    aramaMetni.toLowerCase(),
                  );
                }).toList();

            final santiyedeOlanlar =
                (santiyedekiIsciler ?? []).where((isci) {
                  if (aramaMetni.isEmpty) return true;
                  return isci.ad.toLowerCase().contains(
                    aramaMetni.toLowerCase(),
                  );
                }).toList();

            final digerIsciler =
                filtrelenmisTum.where((isci) {
                  return !santiyedeOlanlar.any(
                    (s) => (s.id != null && s.id == isci.id) || s.ad == isci.ad,
                  );
                }).toList();

            return SafeArea(
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(sheetContext).size.height * 0.78,
                ),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(24),
                  ),
                  border: Border.all(
                    color:
                        isDark
                            ? Colors.white.withValues(alpha: 0.12)
                            : const Color(0xFFE2E8F0),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 44,
                      height: 4.5,
                      decoration: BoxDecoration(
                        color: Colors.grey.withValues(alpha: 0.35),
                        borderRadius: BorderRadius.circular(999),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFF14B8A6,
                              ).withValues(alpha: 0.15),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.credit_card_rounded,
                              size: 18,
                              color: Color(0xFF14B8A6),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  "Ödeyen Kişiyi Seç",
                                  style: TextStyle(
                                    fontSize: 16.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                Text(
                                  "Masrafı hangi personel ödedi?",
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    color:
                                        isDark
                                            ? Colors.white60
                                            : const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: TextField(
                        onChanged:
                            (val) =>
                                setSheetState(() => aramaMetni = val.trim()),
                        style: TextStyle(
                          fontSize: 14,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                        decoration: InputDecoration(
                          hintText: "Personel adı ile ara...",
                          hintStyle: TextStyle(
                            fontSize: 13.5,
                            color: isDark ? Colors.white38 : Colors.black38,
                          ),
                          prefixIcon: const Icon(
                            Icons.search_rounded,
                            size: 20,
                          ),
                          suffixIcon:
                              aramaMetni.isNotEmpty
                                  ? IconButton(
                                    icon: const Icon(
                                      Icons.clear_rounded,
                                      size: 18,
                                    ),
                                    onPressed:
                                        () => setSheetState(
                                          () => aramaMetni = '',
                                        ),
                                  )
                                  : null,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          filled: true,
                          fillColor:
                              isDark
                                  ? Colors.black.withValues(alpha: 0.25)
                                  : const Color(0xFFF1F5F9),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide.none,
                          ),
                        ),
                      ),
                    ),
                    if (seciliIsciAdi != null && seciliIsciAdi.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.pop(sheetContext, null),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(
                                alpha: isDark ? 0.2 : 0.1,
                              ),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: Colors.red.withValues(alpha: 0.3),
                                width: 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.clear_rounded,
                                  size: 16,
                                  color: Colors.redAccent,
                                ),
                                const SizedBox(width: 8),
                                const Expanded(
                                  child: Text(
                                    "Seçili Ödeyeni Kaldır",
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.redAccent,
                                    ),
                                  ),
                                ),
                                Text(
                                  "($seciliIsciAdi)",
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.redAccent,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 6,
                        ),
                        children: [
                          if (santiyedeOlanlar.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 4,
                                bottom: 6,
                                top: 4,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    width: 6,
                                    height: 6,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFF10B981),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  const Text(
                                    "Bugün Şantiyede Olanlar",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: Color(0xFF10B981),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            ...santiyedeOlanlar.map(
                              (isci) => _buildIsciSecimTile(
                                isci: isci,
                                secili: seciliIsciAdi == isci.ad,
                                santiyede: true,
                                isDark: isDark,
                                onTap: () => Navigator.pop(sheetContext, isci),
                              ),
                            ),
                            const SizedBox(height: 12),
                          ],
                          if (digerIsciler.isNotEmpty) ...[
                            Padding(
                              padding: const EdgeInsets.only(
                                left: 4,
                                bottom: 6,
                                top: 4,
                              ),
                              child: Text(
                                santiyedeOlanlar.isNotEmpty
                                    ? "Diğer Ekip Personeli"
                                    : "Tüm Personeller",
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      isDark
                                          ? Colors.white60
                                          : const Color(0xFF64748B),
                                ),
                              ),
                            ),
                            ...digerIsciler.map(
                              (isci) => _buildIsciSecimTile(
                                isci: isci,
                                secili: seciliIsciAdi == isci.ad,
                                santiyede: false,
                                isDark: isDark,
                                onTap: () => Navigator.pop(sheetContext, isci),
                              ),
                            ),
                          ],
                          if (santiyedeOlanlar.isEmpty && digerIsciler.isEmpty)
                            Padding(
                              padding: const EdgeInsets.all(24),
                              child: Center(
                                child: Text(
                                  aramaMetni.isNotEmpty
                                      ? "Aradığınız kriterde personel bulunamadı."
                                      : "Kayıtlı personel bulunmuyor.",
                                  style: TextStyle(
                                    fontSize: 13,
                                    color:
                                        isDark
                                            ? Colors.white54
                                            : Colors.black45,
                                  ),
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
          },
        );
      },
    );
  }

  Widget _buildIsciSecimTile({
    required Isci isci,
    required bool secili,
    required bool santiyede,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      decoration: BoxDecoration(
        color:
            secili
                ? const Color(
                  0xFF14B8A6,
                ).withValues(alpha: isDark ? 0.22 : 0.12)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : const Color(0xFFF8FAFC)),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color:
              secili
                  ? AppTheme.primary(context, listen: false)
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : const Color(0xFFE2E8F0)),
          width: secili ? 1.4 : 1.0,
        ),
      ),
      child: ListTile(
        dense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
        onTap: onTap,
        leading: CircleAvatar(
          radius: 17,
          backgroundColor: (santiyede
                  ? const Color(0xFF10B981)
                  : const Color(0xFF3B82F6))
              .withValues(alpha: 0.18),
          child: Text(
            isci.ad.isEmpty ? "?" : isci.ad[0].toUpperCase(),
            style: TextStyle(
              color:
                  santiyede ? const Color(0xFF10B981) : const Color(0xFF3B82F6),
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                isci.ad,
                style: TextStyle(
                  fontWeight: secili ? FontWeight.w800 : FontWeight.w600,
                  fontSize: 14.5,
                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                ),
              ),
            ),
            if (santiyede) ...[
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 1.5,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Text(
                  "Şantiyede",
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF10B981),
                  ),
                ),
              ),
            ],
          ],
        ),
        trailing:
            secili
                ? const Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF14B8A6),
                  size: 20,
                )
                : null,
      ),
    );
  }

  Widget _buildGiderKarti({
    required BuildContext context,
    required String baslik,
    String? altBaslik,
    required IconData icon,
    required Color temaRengi,
    required TextEditingController controller,
    required String? seciliIsciAdi,
    required String? seciliIsciId,
    required List<Isci> santiyedekiIsciler,
    required List<Isci> tumIsciler,
    required ValueChanged<Isci?> onIsciSecildi,
    required VoidCallback onChanged,
    required bool isDark,
  }) {
    final double miktar = Formatlayici.parse(controller.text);
    final bool girildi = miktar > 0;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppTheme.cardGradient(isDark),
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color:
              girildi
                  ? temaRengi.withValues(alpha: isDark ? 0.65 : 0.50)
                  : AppTheme.cardBorder(isDark),
          width: girildi ? 1.4 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: (girildi ? temaRengi : Colors.black).withValues(
              alpha: isDark ? 0.18 : 0.05,
            ),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. EN ÜSTTE TEK ŞERİT BAŞLIK (AÇIKLAMA YOK, TEK SATIR) 🏷️
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: temaRengi.withValues(alpha: isDark ? 0.22 : 0.14),
              border: Border(
                bottom: BorderSide(
                  color: temaRengi.withValues(alpha: isDark ? 0.35 : 0.25),
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: temaRengi,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    baslik.toUpperCase(),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.6,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (girildi)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: temaRengi.withValues(alpha: 0.20),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      "${miktar.toStringAsFixed(0)} TL",
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: temaRengi,
                      ),
                    ),
                  ),
              ],
            ),
          ),

          // 2. KARTIN GÖVDESİ
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // İKON VE YANINDA GİDER GİRDİSİ (INPUT)
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: temaRengi.withValues(
                          alpha: isDark ? 0.22 : 0.14,
                        ),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Icon(icon, color: temaRengi, size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: controller,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: const [SayiFormatlayici()],
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                          color:
                              isDark ? Colors.white : const Color(0xFF0F172A),
                        ),
                        decoration: InputDecoration(
                          hintText: "0.00",
                          hintStyle: TextStyle(
                            color: isDark ? Colors.white30 : Colors.black26,
                            fontWeight: FontWeight.w500,
                            fontSize: 16,
                          ),
                          suffixText: " TL",
                          suffixStyle: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: temaRengi,
                          ),
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          filled: true,
                          fillColor:
                              isDark
                                  ? Colors.black.withValues(alpha: 0.30)
                                  : const Color(0xFFF8FAFC),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color:
                                  isDark
                                      ? Colors.white12
                                      : const Color(0xFFE2E8F0),
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color:
                                  isDark
                                      ? Colors.white12
                                      : const Color(0xFFE2E8F0),
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(14),
                            borderSide: BorderSide(
                              color: temaRengi,
                              width: 1.8,
                            ),
                          ),
                        ),
                        onChanged: (val) => onChanged(),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                Row(
                  children: [
                    ...[100, 250, 500, 1000].map((m) {
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            final mevcut = Formatlayici.parse(controller.text);
                            controller.text = Formatlayici.inputMetni(
                              mevcut + m,
                            );
                            onChanged();
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3.5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  isDark
                                      ? Colors.white.withValues(alpha: 0.05)
                                      : const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color:
                                    isDark
                                        ? Colors.white10
                                        : const Color(0xFFE2E8F0),
                                width: 0.8,
                              ),
                            ),
                            child: Text(
                              "+$m",
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color:
                                    isDark
                                        ? Colors.white70
                                        : const Color(0xFF475569),
                              ),
                            ),
                          ),
                        ),
                      );
                    }),
                    if (girildi)
                      InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () {
                          controller.clear();
                          onChanged();
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: const Text(
                            "Sıfırla",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: Colors.redAccent,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 12),
                Container(
                  height: 1,
                  color:
                      isDark
                          ? Colors.white.withValues(alpha: 0.06)
                          : const Color(0xFFF1F5F9),
                ),
                const SizedBox(height: 10),

                Row(
                  children: [
                    Icon(
                      Icons.credit_card_rounded,
                      size: 15,
                      color:
                          seciliIsciAdi != null
                              ? temaRengi
                              : (isDark
                                  ? Colors.white54
                                  : const Color(0xFF64748B)),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      "Ödeyen Kişi:",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color:
                            seciliIsciAdi != null
                                ? (isDark
                                    ? Colors.white
                                    : const Color(0xFF1E293B))
                                : (isDark
                                    ? Colors.white60
                                    : const Color(0xFF64748B)),
                      ),
                    ),
                    const Spacer(),
                    if (seciliIsciAdi != null && seciliIsciAdi.isNotEmpty)
                      InkWell(
                        borderRadius: BorderRadius.circular(20),
                        onTap: () => onIsciSecildi(null),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2.5,
                          ),
                          decoration: BoxDecoration(
                            color: temaRengi.withValues(
                              alpha: isDark ? 0.22 : 0.14,
                            ),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: temaRengi.withValues(alpha: 0.4),
                              width: 1,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                seciliIsciAdi,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.close_rounded,
                                size: 14,
                                color: Colors.grey,
                              ),
                            ],
                          ),
                        ),
                      )
                    else
                      InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () async {
                          final isci = await _harcamaIscisiSec(
                            context,
                            tumIsciler,
                            seciliIsciAdi,
                            santiyedekiIsciler: santiyedekiIsciler,
                          );
                          onIsciSecildi(isci);
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color:
                                isDark
                                    ? Colors.white.withValues(alpha: 0.06)
                                    : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.person_add_alt_1_rounded,
                                size: 13,
                                color:
                                    isDark
                                        ? Colors.white70
                                        : const Color(0xFF475569),
                              ),
                              const SizedBox(width: 4),
                              Text(
                                "Ödeyen Seç",
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      isDark
                                          ? Colors.white70
                                          : const Color(0xFF475569),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),

                if (santiyedekiIsciler.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ...santiyedekiIsciler.map((isci) {
                          final bool secilimi = seciliIsciAdi == isci.ad;
                          return Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(20),
                              onTap: () {
                                if (secilimi) {
                                  onIsciSecildi(null);
                                } else {
                                  onIsciSecildi(isci);
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      secilimi
                                          ? temaRengi.withValues(
                                            alpha: isDark ? 0.30 : 0.20,
                                          )
                                          : (isDark
                                              ? Colors.white.withValues(
                                                alpha: 0.05,
                                              )
                                              : const Color(0xFFF1F5F9)),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color:
                                        secilimi
                                            ? temaRengi
                                            : (isDark
                                                ? Colors.white12
                                                : const Color(0xFFE2E8F0)),
                                    width: secilimi ? 1.4 : 1.0,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    CircleAvatar(
                                      radius: 8.5,
                                      backgroundColor:
                                          secilimi
                                              ? temaRengi
                                              : (isDark
                                                  ? Colors.white24
                                                  : Colors.black26),
                                      child: Text(
                                        isci.ad.isNotEmpty
                                            ? isci.ad[0].toUpperCase()
                                            : "?",
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.bold,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 5),
                                    Text(
                                      isci.ad,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight:
                                            secilimi
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                        color:
                                            secilimi
                                                ? (isDark
                                                    ? Colors.white
                                                    : const Color(0xFF0F172A))
                                                : (isDark
                                                    ? Colors.white70
                                                    : const Color(0xFF475569)),
                                      ),
                                    ),
                                    if (secilimi) ...[
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.check_rounded,
                                        size: 13,
                                        color: temaRengi,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          );
                        }),
                        InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: () async {
                            final isci = await _harcamaIscisiSec(
                              context,
                              tumIsciler,
                              seciliIsciAdi,
                              santiyedekiIsciler: santiyedekiIsciler,
                            );
                            onIsciSecildi(isci);
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  isDark
                                      ? Colors.white.withValues(alpha: 0.04)
                                      : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(
                                color:
                                    isDark
                                        ? Colors.white12
                                        : const Color(0xFFCBD5E1),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.search_rounded,
                                  size: 13,
                                  color:
                                      isDark
                                          ? Colors.white60
                                          : const Color(0xFF64748B),
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  "+ Diğer...",
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color:
                                        isDark
                                            ? Colors.white60
                                            : const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ==========================================
  // 3. ODAKLANAN INPUT WIDGET'I (YENİ) 👁️✨
  // ==========================================
  Widget _buildFocusInput({
    required BuildContext context,
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required bool isDark,
    required VoidCallback onChanged,
    bool isMultiLine = false,
    List<Isci>? tumIsciler,
    String? seciliIsciAdi,
    ValueChanged<Isci?>? onIsciSecildi,
  }) {
    return Consumer<PrivacyProvider>(
      builder: (context, privacy, child) {
        final String displayValue =
            controller.text.isEmpty
                ? ""
                : (privacy.isHidden && !isMultiLine ? "****" : controller.text);

        return InkWell(
          onTap: () {
            String? dialogSeciliIsciAdi = seciliIsciAdi;
            // Tıklayınca Odak Modunu Aç (Dialog)
            showGeneralDialog(
              context: context,
              barrierDismissible: true,
              barrierLabel: "Kapat",
              barrierColor: Colors.black.withValues(
                alpha: 0.8,
              ), // Arka planı karart
              transitionDuration: const Duration(milliseconds: 200),
              pageBuilder: (ctx, anim1, anim2) {
                return Scaffold(
                  // Klavye yönetimi için Scaffold şart
                  backgroundColor: Colors.transparent,
                  body: StatefulBuilder(
                    builder:
                        (dialogContext, setDialogState) => Stack(
                          children: [
                            // Bulanıklık Efekti
                            BackdropFilter(
                              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
                              child: Container(color: Colors.transparent),
                            ),
                            // İçerik
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24.0),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      label,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    TextField(
                                      controller: controller,
                                      autofocus: true, // Otomatik klavye aç
                                      keyboardType:
                                          isMultiLine
                                              ? TextInputType.multiline
                                              : const TextInputType.numberWithOptions(
                                                decimal: true,
                                              ),
                                      inputFormatters:
                                          isMultiLine
                                              ? null
                                              : const [SayiFormatlayici()],
                                      maxLines: isMultiLine ? 3 : 1,
                                      style: const TextStyle(
                                        color: Colors.black,
                                        fontSize: 22,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      textAlign: TextAlign.center,
                                      decoration: InputDecoration(
                                        filled: true,
                                        fillColor: Colors.white,
                                        prefixIcon: Icon(
                                          icon,
                                          color: Colors.black87,
                                        ),
                                        suffixText: isMultiLine ? null : "TL",
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            20,
                                          ),
                                          borderSide: BorderSide.none,
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              vertical: 20,
                                              horizontal: 20,
                                            ),
                                      ),
                                      onChanged: (val) {
                                        onChanged(); // Değişiklik var işaretle
                                      },
                                    ),
                                    if (!isMultiLine && tumIsciler != null) ...[
                                      const SizedBox(height: 16),
                                      OutlinedButton.icon(
                                        onPressed: () async {
                                          final secilenIsci =
                                              await _harcamaIscisiSec(
                                                dialogContext,
                                                tumIsciler,
                                                dialogSeciliIsciAdi,
                                              );
                                          setDialogState(() {
                                            dialogSeciliIsciAdi =
                                                secilenIsci?.ad;
                                          });
                                          onIsciSecildi?.call(secilenIsci);
                                        },
                                        style: OutlinedButton.styleFrom(
                                          foregroundColor: const Color(
                                            0xFF22C55E,
                                          ),
                                          side: BorderSide(
                                            color: Colors.white.withValues(
                                              alpha: 0.32,
                                            ),
                                          ),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 18,
                                            vertical: 12,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              999,
                                            ),
                                          ),
                                        ),
                                        icon: const Icon(Icons.badge_outlined),
                                        label: Text(
                                          dialogSeciliIsciAdi == null ||
                                                  dialogSeciliIsciAdi!.isEmpty
                                              ? "\u0130\u015f\u00e7i Se\u00e7"
                                              : dialogSeciliIsciAdi!,
                                        ),
                                      ),
                                      if (dialogSeciliIsciAdi != null &&
                                          dialogSeciliIsciAdi!.isNotEmpty) ...[
                                        const SizedBox(height: 10),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 10,
                                          ),
                                          decoration: BoxDecoration(
                                            color: const Color(
                                              0xFF22C55E,
                                            ).withValues(alpha: 0.14),
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                            border: Border.all(
                                              color: const Color(
                                                0xFF22C55E,
                                              ).withValues(alpha: 0.34),
                                            ),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              const Icon(
                                                Icons.credit_card_rounded,
                                                size: 18,
                                                color: Color(0xFF22C55E),
                                              ),
                                              const SizedBox(width: 8),
                                              Flexible(
                                                child: Text(
                                                  "Kart\u0131 kullanan: $dialogSeciliIsciAdi",
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ],
                                    const SizedBox(height: 20),
                                    ElevatedButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: Colors.green,
                                        foregroundColor: Colors.white,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 40,
                                          vertical: 16,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            30,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        "TAMAM",
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    TextButton(
                                      onPressed: () => Navigator.pop(ctx),
                                      child: const Text(
                                        "Kapat",
                                        style: TextStyle(color: Colors.white70),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                  ),
                );
              },
            ).then((_) {
              // Dialog kapanınca ana ekranı güncelle (değer değişmiş olabilir)
              onChanged();
            });
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[900] : Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isDark ? Colors.grey[800]! : Colors.grey[300]!,
              ),
            ),
            child: Row(
              children: [
                Icon(icon, color: isDark ? Colors.white70 : Colors.black54),
                const SizedBox(width: 16),
                Expanded(
                  // Yazıyı sarmaladık, böylece taşma yapamaz
                  child: Text(
                    displayValue.isEmpty
                        ? "Girilmedi"
                        : "$displayValue${isMultiLine ? '' : ' TL'}",
                    textAlign: TextAlign.right, // Sağa yasla
                    maxLines: 1, // Tek satır olsun
                    overflow: TextOverflow.ellipsis, // Sığmazsa "..." koy
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color:
                          displayValue.isEmpty
                              ? Colors.grey
                              : (isDark ? Colors.white : Colors.black),
                      fontSize: 16,
                    ),
                  ),
                ),
                // -------------------------------
              ],
            ),
          ),
        );
      },
    );
  }

  // ==========================================
  // YENİ KULLANICI ONBOARDING WIDGET'I
  // ==========================================
  Widget _buildOnboardingWidget({
    required BuildContext context,
    required bool isDark,
    required bool santiyelerBos,
    required bool iscilerBos,
  }) {
    final accent = AppTheme.contrastIcon(context, isDark: isDark);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: GlassSectionCard(
          borderRadius: 28,
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              GlassIconBadge(
                icon: Icons.fact_check_outlined,
                color: accent,
                size: 82,
                iconSize: 34,
              ),
              const SizedBox(height: 18),
              Text(
                "Başlamak için hazır mısınız?",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                "Günlük rapor oluşturabilmek için önce şantiye ve işçi eklemeniz gerekiyor.",
                style: TextStyle(fontSize: 14, color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // Şantiye Ekle Butonu
              if (santiyelerBos)
                Container(
                  key: _santiyeEkleKey,
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.construction, size: 20),
                    label: const Text("Şantiye Ekle"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        SayfaGecisi(
                          sayfa: SantiyeEkrani(teamId: widget.teamId),
                        ),
                      ).then((_) {
                        if (mounted) setState(() {});
                      });
                    },
                  ),
                ),

              // İşçi Ekle Butonu
              if (!santiyelerBos && iscilerBos)
                Container(
                  key: _isciEkleKey,
                  width: double.infinity,
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ElevatedButton.icon(
                    icon: const Icon(Icons.person_add_alt_1_rounded, size: 20),
                    label: const Text("İşçi Ekle"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    onPressed: () {
                      Navigator.push(
                        context,
                        SayfaGecisi(sayfa: IsciEkrani(teamId: widget.teamId)),
                      ).then((_) {
                        if (mounted) setState(() {});
                      });
                    },
                  ),
                ),

              // Durum bilgileri
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    santiyelerBos ? Icons.close : Icons.check_circle,
                    size: 16,
                    color: santiyelerBos ? Colors.red : Colors.green,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    santiyelerBos ? "Şantiye yok" : "Şantiye ✓",
                    style: TextStyle(
                      color: santiyelerBos ? Colors.red : Colors.green,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 20),
                  Icon(
                    iscilerBos ? Icons.close : Icons.check_circle,
                    size: 16,
                    color: iscilerBos ? Colors.red : Colors.green,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    iscilerBos ? "İşçi yok" : "İşçi ✓",
                    style: TextStyle(
                      color: iscilerBos ? Colors.red : Colors.green,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHazirlikChip({required String label, required bool aktif}) {
    final renk = aktif ? AppTheme.primary(context, listen: false) : const Color(0xFFEF4444);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: renk.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: renk.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            aktif ? Icons.check_circle_rounded : Icons.close_rounded,
            size: 15,
            color: renk,
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: TextStyle(
              color: renk,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGorunumSecici(bool isDark, int toplamRaporSayisi) {
    final primary = _themePrimary;
    final contrast = _themeContrastIcon;
    final gradient = AppTheme.gradient(context);

    Widget buildTab({
      required String baslik,
      required IconData ikon,
      required bool secili,
      required VoidCallback onTap,
      String? rozet,
    }) {
      return Expanded(
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 10),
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
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  ikon,
                  size: 16,
                  color:
                      secili
                          ? Colors.white
                          : (isDark ? Colors.white60 : Colors.black54),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    baslik,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: secili ? FontWeight.w800 : FontWeight.w600,
                      color:
                          secili
                              ? Colors.white
                              : (isDark ? Colors.white70 : Colors.black87),
                    ),
                  ),
                ),
                if (rozet != null) ...[
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color:
                          secili
                              ? Colors.white.withValues(alpha: 0.24)
                              : primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      rozet,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: secili ? Colors.white : contrast,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      child: GlassSectionCard(
        padding: const EdgeInsets.all(4),
        borderRadius: 18,
        child: Row(
          children: [
            buildTab(
              baslik: 'Günlük',
              ikon: Icons.calendar_today_rounded,
              secili: !_listeGorunumu,
              onTap: () {
                if (_listeGorunumu) {
                  setState(() => _listeGorunumu = false);
                }
              },
            ),
            const SizedBox(width: 4),
            buildTab(
              baslik: 'Tüm Raporlar',
              ikon: Icons.view_agenda_rounded,
              secili: _listeGorunumu,
              rozet: '$toplamRaporSayisi',
              onTap: () {
                if (!_listeGorunumu) {
                  setState(() {
                    _listeGorunumu = true;
                    _calendarVisible = false;
                  });
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTumRaporlarListesi({
    required BuildContext context,
    required bool isDark,
    required FirestoreServisi servisi,
    required List<GunlukSantiyeRaporu> tumRaporlar,
    required List<Isci> tumIsciler,
  }) {
    final primary = _themePrimary;
    final contrast = _themeContrastIcon;
    final silmeYetkisi =
        Provider.of<RolProvider>(context, listen: false).isGunlukRaporYazabilir;

    if (tumRaporlar.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: GlassSectionCard(
            borderRadius: 22,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.assignment_outlined,
                  size: 44,
                  color: contrast.withValues(alpha: 0.7),
                ),
                const SizedBox(height: 12),
                Text(
                  'Henüz girilmiş günlük rapor yok',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF102A43),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Günlük sekmesinden bir şantiye seçip ilk raporunuzu girdiğinizde burada ay ve günlere göre sıralı şekilde listelenir.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // En yeniden en eskiye sırala
    final sirali = List<GunlukSantiyeRaporu>.from(tumRaporlar)
      ..sort((a, b) => b.tarih.compareTo(a.tarih));

    // Aylık rapor sayılarını hesapla
    final Map<String, int> aylikSayac = {};
    for (final r in sirali) {
      final ayKey = '${r.tarih.year}-${r.tarih.month}';
      aylikSayac[ayKey] = (aylikSayac[ayKey] ?? 0) + 1;
    }

    // Düz öğe listesi oluştur: Ay Çizgisi -> Gün Çizgisi -> Rapor Kartı
    final List<Widget> ogeler = [];
    String? sonAyKey;
    String? sonGunKey;
    final bugun = DateTime.now();
    final dun = bugun.subtract(const Duration(days: 1));

    for (final rapor in sirali) {
      final ayKey = '${rapor.tarih.year}-${rapor.tarih.month}';
      final gunKey =
          '${rapor.tarih.year}-${rapor.tarih.month}-${rapor.tarih.day}';

      // AY AYIRICI ÇİZGİSİ
      if (ayKey != sonAyKey) {
        sonAyKey = ayKey;
        sonGunKey = null;
        final ayMetni =
            DateFormat('MMMM yyyy', 'tr_TR').format(rapor.tarih).toUpperCase();
        final ayAdet = aylikSayac[ayKey] ?? 0;

        ogeler.add(
          Padding(
            padding: EdgeInsets.only(
              top: ogeler.isEmpty ? 4 : 18,
              bottom: 8,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 1.5,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          primary.withValues(alpha: 0.0),
                          primary.withValues(alpha: isDark ? 0.55 : 0.45),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: primary.withValues(alpha: 0.42),
                      width: 1.1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.calendar_month_rounded,
                        size: 13.5,
                        color: contrast,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        ayMetni,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                          color: contrast,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1.5,
                        ),
                        decoration: BoxDecoration(
                          color:
                              isDark
                                  ? Colors.black.withValues(alpha: 0.28)
                                  : Colors.white.withValues(alpha: 0.8),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$ayAdet Rapor',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    height: 1.5,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          primary.withValues(alpha: isDark ? 0.55 : 0.45),
                          primary.withValues(alpha: 0.0),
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

      // GÜN AYIRICI ÇİZGİSİ
      if (gunKey != sonGunKey) {
        sonGunKey = gunKey;
        final gunMetni = DateFormat('d MMMM EEEE', 'tr_TR').format(rapor.tarih);
        final String? ozelEtiket =
            isSameDay(rapor.tarih, bugun)
                ? 'Bugün'
                : (isSameDay(rapor.tarih, dun) ? 'Dün' : null);

        ogeler.add(
          Padding(
            padding: const EdgeInsets.only(top: 8, bottom: 6),
            child: Row(
              children: [
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: primary,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 7),
                Text(
                  gunMetni,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white70 : const Color(0xFF334155),
                  ),
                ),
                if (ozelEtiket != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1.5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      ozelEtiket,
                      style: TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color:
                            isDark
                                ? const Color(0xFF6EE7B7)
                                : const Color(0xFF047857),
                      ),
                    ),
                  ),
                ],
                const SizedBox(width: 10),
                Expanded(
                  child: Divider(
                    height: 1,
                    thickness: 1,
                    color:
                        isDark
                            ? Colors.white.withValues(alpha: 0.10)
                            : Colors.black.withValues(alpha: 0.08),
                  ),
                ),
              ],
            ),
          ),
        );
      }

      // RAPOR KARTI
      final toplamGider =
          rapor.benzinGideri + rapor.yemekGideri + rapor.ekMasraflar;
      final calisanSayisi = rapor.calisanlar.length;
      final gunRaporlari =
          sirali.where((r) => isSameDay(r.tarih, rapor.tarih)).toList();

      ogeler.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GlassSectionCard(
            borderRadius: 18,
            padding: EdgeInsets.zero,
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                borderRadius: BorderRadius.circular(18),
                onTap: () {
                  setState(() {
                    _seciliGun = rapor.tarih;
                    _odaklanilanGun = rapor.tarih;
                  });
                  _raporDuzenle(
                    context,
                    servisi,
                    rapor.santiyeAdi,
                    rapor,
                    tumIsciler,
                    gunRaporlari,
                    tumRaporlar,
                  );
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: primary.withValues(
                            alpha: isDark ? 0.20 : 0.12,
                          ),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.apartment_rounded,
                          size: 20,
                          color: contrast,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              rapor.santiyeAdi,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                                color:
                                    isDark
                                        ? Colors.white
                                        : const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Consumer<PrivacyProvider>(
                              builder: (_, privacy, __) {
                                final gizli = privacy.isHidden;
                                final giderStr =
                                    gizli
                                        ? '•••• TL'
                                        : Formatlayici.yap(toplamGider);
                                return Wrap(
                                  spacing: 10,
                                  runSpacing: 4,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.groups_rounded,
                                          size: 13.5,
                                          color:
                                              isDark
                                                  ? Colors.white60
                                                  : Colors.black54,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          '$calisanSayisi Kişi',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color:
                                                isDark
                                                    ? Colors.white70
                                                    : Colors.black87,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (toplamGider > 0)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Icon(
                                            Icons.payments_outlined,
                                            size: 13.5,
                                            color:
                                                isDark
                                                    ? const Color(0xFF6EE7B7)
                                                    : const Color(0xFF059669),
                                          ),
                                          const SizedBox(width: 4),
                                          Text(
                                            giderStr,
                                            style: TextStyle(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w800,
                                              color:
                                                  isDark
                                                      ? const Color(0xFF6EE7B7)
                                                      : const Color(0xFF059669),
                                            ),
                                          ),
                                        ],
                                      ),
                                  ],
                                );
                              },
                            ),
                            if (rapor.aciklama.trim().isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                rapor.aciklama.trim(),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color:
                                      isDark ? Colors.white54 : Colors.black54,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (silmeYetkisi) ...[
                        const SizedBox(width: 6),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap:
                                () => _raporSilOnayVeUygula(
                                  context,
                                  servisi,
                                  rapor,
                                ),
                            child: Container(
                              padding: const EdgeInsets.all(7),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(
                                  alpha: isDark ? 0.18 : 0.10,
                                ),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.red.withValues(alpha: 0.35),
                                ),
                              ),
                              child: Icon(
                                Icons.delete_outline_rounded,
                                size: 16,
                                color: Colors.red.shade400,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      children: ogeler,
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<UserModel?>(context, listen: false);
    final servisi = FirestoreServisi(kullaniciId: user?.uid ?? '');
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final genisBaslangic = DateTime(2024, 1, 1);
    final genisBitis = DateTime(DateTime.now().year + 1, 12, 31);

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor: Colors.transparent,
      appBar: FloatingLiquidAppBar(
        title: 'Günlük Rapor',
        showPrivacyButton: false,
        showTourButton: true,
        onTourPressed: () => _turBaslat(manual: true),
      ),
      body: Stack(
        children: [
          GlassPageSurface(
            preferSoftLightBackground: true,
            child: StreamBuilder<List<GunlukSantiyeRaporu>>(
              stream: servisi.getRaporlarStream(
                widget.teamId,
                genisBaslangic,
                genisBitis,
              ),
              builder: (context, snapshotRaporlar) {
                if (!snapshotRaporlar.hasData) {
                  return const ShimmerYukleniyor(kartGorunumu: true);
                }
                final tumRaporlar = snapshotRaporlar.data!;
                List<GunlukSantiyeRaporu> gununEtkinlikleri(DateTime gun) {
                  return tumRaporlar
                      .where((rapor) => isSameDay(rapor.tarih, gun))
                      .toList();
                }

                final seciliGunRaporlari =
                    tumRaporlar
                        .where((r) => isSameDay(r.tarih, _seciliGun))
                        .toList();

                return SafeArea(
                  top: false,
                  child: Column(
                    children: [
                      SizedBox(
                        height: FloatingLiquidAppBar.topPadding(
                          context,
                          extra: 4,
                        ),
                      ),
                      const OfflineSyncBanner(),
                      _buildGorunumSecici(isDark, tumRaporlar.length),
                      if (!_listeGorunumu)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
                        child: KeyedSubtree(
                          key: _dateBarKey,
                          child: GlassSectionCard(
                            padding: EdgeInsets.zero,
                            borderRadius: 22,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 6,
                              ),
                              child: Row(
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.chevron_left_rounded,
                                      size: 24,
                                    ),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 40,
                                      minHeight: 40,
                                    ),
                                    tooltip: 'Önceki Gün',
                                    onPressed: () {
                                      setState(() {
                                        _seciliGun = _seciliGun.subtract(
                                          const Duration(days: 1),
                                        );
                                        _odaklanilanGun = _seciliGun;
                                      });
                                    },
                                  ),
                                  Expanded(
                                    child: InkWell(
                                      borderRadius: BorderRadius.circular(16),
                                      onTap:
                                          () => setState(
                                            () =>
                                                _calendarVisible =
                                                    !_calendarVisible,
                                          ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
                                          horizontal: 4,
                                        ),
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Flexible(
                                                  child: Text(
                                                    DateFormat(
                                                      'd MMMM EEEE',
                                                      'tr_TR',
                                                    ).format(_seciliGun),
                                                    textAlign: TextAlign.center,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontSize: 15.5,
                                                    ),
                                                  ),
                                                ),
                                                if (isSameDay(
                                                  _seciliGun,
                                                  DateTime.now(),
                                                )) ...[
                                                  const SizedBox(width: 6),
                                                  Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 7,
                                                          vertical: 2,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: const Color(
                                                        0xFF10B981,
                                                      ).withValues(
                                                        alpha:
                                                            isDark
                                                                ? 0.25
                                                                : 0.15,
                                                      ),
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            8,
                                                          ),
                                                      border: Border.all(
                                                        color: const Color(
                                                          0xFF10B981,
                                                        ).withValues(
                                                          alpha: 0.45,
                                                        ),
                                                        width: 1,
                                                      ),
                                                    ),
                                                    child: Text(
                                                      "Bugün",
                                                      style: TextStyle(
                                                        fontSize: 10.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        color:
                                                            isDark
                                                                ? const Color(
                                                                  0xFF6EE7B7,
                                                                )
                                                                : const Color(
                                                                  0xFF059669,
                                                                ),
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ],
                                            ),
                                            const SizedBox(height: 3),
                                            Row(
                                              mainAxisAlignment:
                                                  MainAxisAlignment.center,
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                Icon(
                                                  _calendarVisible
                                                      ? Icons.expand_less
                                                      : Icons.expand_more,
                                                  size: 16,
                                                  color:
                                                      isDark
                                                          ? Colors.white60
                                                          : const Color(
                                                            0xFF64748B,
                                                          ),
                                                ),
                                                const SizedBox(width: 4),
                                                Text(
                                                  _calendarVisible
                                                      ? "Takvimi Kapat"
                                                      : "Takvimi Göster",
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w600,
                                                    color:
                                                        isDark
                                                            ? Colors.white60
                                                            : const Color(
                                                              0xFF64748B,
                                                            ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  if (!isSameDay(_seciliGun, DateTime.now()))
                                    IconButton(
                                      icon: const Icon(
                                        Icons.today_rounded,
                                        size: 20,
                                      ),
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(
                                        minWidth: 36,
                                        minHeight: 36,
                                      ),
                                      tooltip: 'Bugüne Git',
                                      color:
                                          isDark
                                              ? const Color(0xFF5EEAD4)
                                              : const Color(0xFF0F766E),
                                      onPressed: () {
                                        setState(() {
                                          _seciliGun = DateTime.now();
                                          _odaklanilanGun = DateTime.now();
                                        });
                                      },
                                    ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 24,
                                    ),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 40,
                                      minHeight: 40,
                                    ),
                                    tooltip: 'Sonraki Gün',
                                    onPressed: () {
                                      setState(() {
                                        _seciliGun = _seciliGun.add(
                                          const Duration(days: 1),
                                        );
                                        _odaklanilanGun = _seciliGun;
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      if (!_listeGorunumu && _calendarVisible)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                          child: GlassSectionCard(
                            borderRadius: 20,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            child: TableCalendar(
                              locale: 'tr_TR',
                              startingDayOfWeek: StartingDayOfWeek.monday,
                              firstDay: genisBaslangic,
                              lastDay: genisBitis,
                              focusedDay: _odaklanilanGun,
                              currentDay: _seciliGun,
                              rowHeight: 38,
                              daysOfWeekHeight: 22,
                              eventLoader: gununEtkinlikleri,
                              calendarStyle: CalendarStyle(
                                isTodayHighlighted: true,
                                cellMargin: const EdgeInsets.all(2.5),
                                cellPadding: EdgeInsets.zero,
                                defaultTextStyle: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF0F172A),
                                ),
                                weekendTextStyle: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: _themeContrastIcon,
                                ),
                                outsideTextStyle: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w400,
                                  color:
                                      isDark ? Colors.white24 : Colors.black26,
                                ),
                                selectedTextStyle: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                                todayTextStyle: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w800,
                                  color: _themeContrastIcon,
                                ),
                                defaultDecoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                weekendDecoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                outsideDecoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                todayDecoration: BoxDecoration(
                                  color: const Color(
                                    0xFF14B8A6,
                                  ).withValues(alpha: isDark ? 0.22 : 0.14),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: const Color(
                                      0xFF14B8A6,
                                    ).withValues(alpha: isDark ? 0.6 : 0.45),
                                    width: 1.2,
                                  ),
                                ),
                                selectedDecoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Color(0xFF14B8A6),
                                      Color(0xFF0D9488),
                                    ],
                                  ),
                                  borderRadius: BorderRadius.circular(10),
                                  boxShadow: [
                                    BoxShadow(
                                      color: const Color(
                                        0xFF0D9488,
                                      ).withValues(alpha: 0.35),
                                      blurRadius: 6,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                markerDecoration: const BoxDecoration(
                                  color: Color(0xFF14B8A6),
                                  shape: BoxShape.circle,
                                ),
                                markerSize: 4.5,
                                markerMargin: const EdgeInsets.symmetric(
                                  horizontal: 1,
                                ),
                                markersMaxCount: 3,
                              ),
                              headerStyle: HeaderStyle(
                                formatButtonVisible: false,
                                titleCentered: true,
                                titleTextFormatter:
                                    (date, locale) =>
                                        DateFormat('MMMM', locale).format(date),
                                headerPadding: const EdgeInsets.symmetric(
                                  vertical: 4,
                                ),
                                titleTextStyle: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF0F172A),
                                ),
                                leftChevronPadding: const EdgeInsets.all(4),
                                rightChevronPadding: const EdgeInsets.all(4),
                                leftChevronIcon: Icon(
                                  Icons.chevron_left_rounded,
                                  size: 20,
                                  color:
                                      isDark
                                          ? Colors.white70
                                          : const Color(0xFF516772),
                                ),
                                rightChevronIcon: Icon(
                                  Icons.chevron_right_rounded,
                                  size: 20,
                                  color:
                                      isDark
                                          ? Colors.white70
                                          : const Color(0xFF516772),
                                ),
                              ),
                              daysOfWeekStyle: DaysOfWeekStyle(
                                weekdayStyle: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      isDark
                                          ? Colors.white60
                                          : const Color(0xFF64748B),
                                ),
                                weekendStyle: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _themeContrastIcon,
                                ),
                              ),
                              onDaySelected:
                                  (s, f) => setState(() {
                                    _seciliGun = s;
                                    _odaklanilanGun = f;
                                  }),
                            ),
                          ),
                        ),
                      if (!_listeGorunumu) ...[
                        const SizedBox(height: 10),
                        _buildDemoDailyReportCard(isDark),
                      ],
                      Expanded(
                        child: StreamBuilder<List<Santiye>>(
                          stream: servisi.getSantiyelerStream(widget.teamId),
                          builder: (context, snapshotSantiyeler) {
                            if (!snapshotSantiyeler.hasData) {
                              return const ShimmerYukleniyor(satirSayisi: 4);
                            }
                            final santiyeler = snapshotSantiyeler.data!;
                            return StreamBuilder<List<Isci>>(
                              stream: servisi.getIscilerStream(widget.teamId),
                              builder: (context, snapshotIsciler) {
                                if (!snapshotIsciler.hasData ||
                                    snapshotIsciler.connectionState ==
                                        ConnectionState.waiting) {
                                  return const ShimmerYukleniyor(
                                    satirSayisi: 4,
                                  );
                                }
                                final tumIsciler = snapshotIsciler.data ?? [];

                                if (_listeGorunumu) {
                                  return _buildTumRaporlarListesi(
                                    context: context,
                                    isDark: isDark,
                                    servisi: servisi,
                                    tumRaporlar: tumRaporlar,
                                    tumIsciler: tumIsciler,
                                  );
                                }

                                // Yeni kullanıcı için onboarding kontrolü
                                if (!_isTourActive &&
                                    (santiyeler.isEmpty ||
                                        tumIsciler.isEmpty)) {
                                  return _buildOnboardingWidget(
                                    context: context,
                                    isDark: isDark,
                                    santiyelerBos: santiyeler.isEmpty,
                                    iscilerBos: tumIsciler.isEmpty,
                                  );
                                }

                                final int toplamSantiye = santiyeler.length;
                                final int raporlananSantiye =
                                    santiyeler
                                        .where(
                                          (s) => seciliGunRaporlari.any(
                                            (r) => r.santiyeAdi == s.ad,
                                          ),
                                        )
                                        .length;
                                final double oran =
                                    toplamSantiye > 0
                                        ? (raporlananSantiye / toplamSantiye)
                                        : 0.0;
                                final int toplamCalisan = seciliGunRaporlari
                                    .fold(
                                      0,
                                      (sum, r) => sum + r.calisanlar.length,
                                    );
                                final double toplamMasraf = seciliGunRaporlari
                                    .fold(
                                      0.0,
                                      (sum, r) =>
                                          sum +
                                          r.benzinGideri +
                                          r.yemekGideri +
                                          r.ekMasraflar,
                                    );

                                return ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(
                                    12,
                                    4,
                                    12,
                                    24,
                                  ),
                                  itemCount: santiyeler.length + 1,
                                  itemBuilder: (context, index) {
                                    if (index == 0) {
                                      return _buildGunlukOzetBanner(
                                        context: context,
                                        isDark: isDark,
                                        toplamSantiye: toplamSantiye,
                                        raporlananSantiye: raporlananSantiye,
                                        oran: oran,
                                        toplamCalisan: toplamCalisan,
                                        toplamMasraf: toplamMasraf,
                                      );
                                    }

                                    final santiyeIndex = index - 1;
                                    final santiyeAdi =
                                        santiyeler[santiyeIndex].ad;
                                    final mevcutRapor =
                                        seciliGunRaporlari
                                            .where(
                                              (r) => r.santiyeAdi == santiyeAdi,
                                            )
                                            .firstOrNull;
                                    final bool dolu = mevcutRapor != null;

                                    if (dolu) {
                                      return Container(
                                        key:
                                            santiyeIndex == 0
                                                ? _santiyeKartiKey
                                                : null,
                                        margin: const EdgeInsets.symmetric(
                                          vertical: 6,
                                          horizontal: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            22,
                                          ),
                                          gradient: LinearGradient(
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                            colors:
                                                isDark
                                                    ? [
                                                      const Color(
                                                        0xFF10B981,
                                                      ).withValues(alpha: 0.16),
                                                      const Color(
                                                        0xFF0F172A,
                                                      ).withValues(alpha: 0.88),
                                                    ]
                                                    : [
                                                      const Color(0xFFF0FDF4),
                                                      Colors.white,
                                                    ],
                                          ),
                                          border: Border.all(
                                            color:
                                                isDark
                                                    ? const Color(
                                                      0xFF10B981,
                                                    ).withValues(alpha: 0.60)
                                                    : const Color(
                                                      0xFF059669,
                                                    ).withValues(alpha: 0.45),
                                            width: 1.5,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: const Color(
                                                0xFF10B981,
                                              ).withValues(
                                                alpha: isDark ? 0.18 : 0.08,
                                              ),
                                              blurRadius: 14,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: Material(
                                          color: Colors.transparent,
                                          child: InkWell(
                                            borderRadius: BorderRadius.circular(
                                              22,
                                            ),
                                            onTap:
                                                () => _raporDuzenle(
                                                  context,
                                                  servisi,
                                                  santiyeAdi,
                                                  mevcutRapor,
                                                  tumIsciler,
                                                  seciliGunRaporlari,
                                                  tumRaporlar,
                                                ),
                                            child: Padding(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 16,
                                                    vertical: 14,
                                                  ),
                                              child: Column(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.start,
                                                children: [
                                                  Row(
                                                    children: [
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.all(
                                                              9,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          gradient:
                                                              const LinearGradient(
                                                                begin:
                                                                    Alignment
                                                                        .topLeft,
                                                                end:
                                                                    Alignment
                                                                        .bottomRight,
                                                                colors: [
                                                                  Color(
                                                                    0xFF10B981,
                                                                  ),
                                                                  Color(
                                                                    0xFF0D9488,
                                                                  ),
                                                                ],
                                                              ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                14,
                                                              ),
                                                          boxShadow: [
                                                            BoxShadow(
                                                              color:
                                                                  const Color(
                                                                    0xFF10B981,
                                                                  ).withValues(
                                                                    alpha: 0.35,
                                                                  ),
                                                              blurRadius: 6,
                                                              offset:
                                                                  const Offset(
                                                                    0,
                                                                    2,
                                                                  ),
                                                            ),
                                                          ],
                                                        ),
                                                        child: const Icon(
                                                          Icons
                                                              .apartment_rounded,
                                                          color: Colors.white,
                                                          size: 20,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 12),
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Text(
                                                              santiyeAdi,
                                                              style: const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w800,
                                                                fontSize: 16.5,
                                                                letterSpacing:
                                                                    -0.2,
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              height: 2,
                                                            ),
                                                            Row(
                                                              children: [
                                                                Container(
                                                                  width: 6.5,
                                                                  height: 6.5,
                                                                  decoration: const BoxDecoration(
                                                                    color: Color(
                                                                      0xFF10B981,
                                                                    ),
                                                                    shape:
                                                                        BoxShape
                                                                            .circle,
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                  width: 5,
                                                                ),
                                                                Text(
                                                                  "Rapor Girildi",
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        12,
                                                                    fontWeight:
                                                                        FontWeight
                                                                            .w600,
                                                                    color:
                                                                        isDark
                                                                            ? const Color(
                                                                              0xFF6EE7B7,
                                                                            )
                                                                            : const Color(
                                                                              0xFF059669,
                                                                            ),
                                                                  ),
                                                                ),
                                                              ],
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 10,
                                                              vertical: 5,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color: const Color(
                                                            0xFF10B981,
                                                          ).withValues(
                                                            alpha:
                                                                isDark
                                                                    ? 0.24
                                                                    : 0.15,
                                                          ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                20,
                                                              ),
                                                          border: Border.all(
                                                            color: const Color(
                                                              0xFF10B981,
                                                            ).withValues(
                                                              alpha: 0.6,
                                                            ),
                                                            width: 1.2,
                                                          ),
                                                        ),
                                                        child: Row(
                                                          mainAxisSize:
                                                              MainAxisSize.min,
                                                          children: [
                                                            const Icon(
                                                              Icons
                                                                  .check_circle_rounded,
                                                              size: 14,
                                                              color: Color(
                                                                0xFF10B981,
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              width: 4,
                                                            ),
                                                            Text(
                                                              "GİRİLDİ",
                                                              style: TextStyle(
                                                                fontSize: 11,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w900,
                                                                letterSpacing:
                                                                    0.5,
                                                                color:
                                                                    isDark
                                                                        ? const Color(
                                                                          0xFF6EE7B7,
                                                                        )
                                                                        : const Color(
                                                                          0xFF047857,
                                                                        ),
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                      ),
                                                      if (Provider.of<
                                                        RolProvider
                                                      >(
                                                        context,
                                                        listen: false,
                                                      ).isGunlukRaporYazabilir) ...[
                                                        const SizedBox(
                                                          width: 6,
                                                        ),
                                                        Material(
                                                          color:
                                                              Colors
                                                                  .transparent,
                                                          child: InkWell(
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  10,
                                                                ),
                                                            onTap:
                                                                () =>
                                                                    _raporSilOnayVeUygula(
                                                                      context,
                                                                      servisi,
                                                                      mevcutRapor,
                                                                    ),
                                                            child: Container(
                                                              padding:
                                                                  const EdgeInsets.all(
                                                                    6,
                                                                  ),
                                                              decoration: BoxDecoration(
                                                                color: Colors
                                                                    .red
                                                                    .withValues(
                                                                      alpha:
                                                                          isDark
                                                                              ? 0.20
                                                                              : 0.10,
                                                                    ),
                                                                borderRadius:
                                                                    BorderRadius.circular(
                                                                      10,
                                                                    ),
                                                                border: Border.all(
                                                                  color: Colors
                                                                      .red
                                                                      .withValues(
                                                                        alpha:
                                                                            0.38,
                                                                      ),
                                                                ),
                                                              ),
                                                              child: Icon(
                                                                Icons
                                                                    .delete_outline_rounded,
                                                                size: 16,
                                                                color:
                                                                    Colors
                                                                        .red
                                                                        .shade400,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      ],
                                                    ],
                                                  ),
                                                  const SizedBox(height: 12),
                                                  Consumer<PrivacyProvider>(
                                                    builder: (
                                                      context,
                                                      privacy,
                                                      child,
                                                    ) {
                                                      final toplam =
                                                          mevcutRapor
                                                              .benzinGideri +
                                                          mevcutRapor
                                                              .yemekGideri +
                                                          mevcutRapor
                                                              .ekMasraflar;
                                                      final tutarMetni =
                                                          privacy.isHidden
                                                              ? "**** TL"
                                                              : "${toplam.toStringAsFixed(2)} TL";

                                                      return Container(
                                                        padding:
                                                            const EdgeInsets.symmetric(
                                                              horizontal: 12,
                                                              vertical: 8,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          color:
                                                              isDark
                                                                  ? Colors.black
                                                                      .withValues(
                                                                        alpha:
                                                                            0.28,
                                                                      )
                                                                  : const Color(
                                                                    0xFFF1F5F9,
                                                                  ),
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                12,
                                                              ),
                                                          border: Border.all(
                                                            color:
                                                                isDark
                                                                    ? Colors
                                                                        .white
                                                                        .withValues(
                                                                          alpha:
                                                                              0.06,
                                                                        )
                                                                    : const Color(
                                                                      0xFFE2E8F0,
                                                                    ),
                                                          ),
                                                        ),
                                                        child: Row(
                                                          children: [
                                                            const Icon(
                                                              Icons
                                                                  .group_rounded,
                                                              size: 15,
                                                              color: Color(
                                                                0xFF0D9488,
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              width: 5,
                                                            ),
                                                            Text(
                                                              "${mevcutRapor.calisanlar.length} Çalışan",
                                                              style: TextStyle(
                                                                fontSize: 12,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                color:
                                                                    isDark
                                                                        ? Colors
                                                                            .white
                                                                        : const Color(
                                                                          0xFF1E293B,
                                                                        ),
                                                              ),
                                                            ),
                                                            const SizedBox(
                                                              width: 12,
                                                            ),
                                                            Container(
                                                              width: 1,
                                                              height: 14,
                                                              color: Colors.grey
                                                                  .withValues(
                                                                    alpha: 0.3,
                                                                  ),
                                                            ),
                                                            const SizedBox(
                                                              width: 12,
                                                            ),
                                                            Expanded(
                                                              child: Row(
                                                                children: [
                                                                  const Icon(
                                                                    Icons
                                                                        .wallet_rounded,
                                                                    size: 15,
                                                                    color: Color(
                                                                      0xFF10B981,
                                                                    ),
                                                                  ),
                                                                  const SizedBox(
                                                                    width: 5,
                                                                  ),
                                                                  Expanded(
                                                                    child: Text(
                                                                      tutarMetni,
                                                                      overflow:
                                                                          TextOverflow
                                                                              .ellipsis,
                                                                      style: TextStyle(
                                                                        fontSize:
                                                                            12,
                                                                        fontWeight:
                                                                            FontWeight.w700,
                                                                        color:
                                                                            isDark
                                                                                ? const Color(
                                                                                  0xFF5EEAD4,
                                                                                )
                                                                                : const Color(
                                                                                  0xFF0F766E,
                                                                                ),
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                            Icon(
                                                              Icons
                                                                  .chevron_right_rounded,
                                                              size: 18,
                                                              color:
                                                                  isDark
                                                                      ? const Color(
                                                                        0xFF5EEAD4,
                                                                      )
                                                                      : const Color(
                                                                        0xFF0F766E,
                                                                      ),
                                                            ),
                                                          ],
                                                        ),
                                                      );
                                                    },
                                                  ),
                                                  if (mevcutRapor.aciklama
                                                      .trim()
                                                      .isNotEmpty) ...[
                                                    const SizedBox(height: 8),
                                                    Container(
                                                      padding:
                                                          const EdgeInsets.symmetric(
                                                            horizontal: 10,
                                                            vertical: 6,
                                                          ),
                                                      decoration: BoxDecoration(
                                                        color:
                                                            isDark
                                                                ? Colors.white
                                                                    .withValues(
                                                                      alpha:
                                                                          0.04,
                                                                    )
                                                                : const Color(
                                                                  0xFFF8FAFC,
                                                                ),
                                                        borderRadius:
                                                            BorderRadius.circular(
                                                              8,
                                                            ),
                                                      ),
                                                      child: Row(
                                                        crossAxisAlignment:
                                                            CrossAxisAlignment
                                                                .start,
                                                        children: [
                                                          const Text(
                                                            "📝 ",
                                                            style: TextStyle(
                                                              fontSize: 11,
                                                            ),
                                                          ),
                                                          Expanded(
                                                            child: Text(
                                                              mevcutRapor
                                                                  .aciklama
                                                                  .trim(),
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: TextStyle(
                                                                fontSize: 11.5,
                                                                fontStyle:
                                                                    FontStyle
                                                                        .italic,
                                                                color:
                                                                    isDark
                                                                        ? Colors
                                                                            .white70
                                                                        : const Color(
                                                                          0xFF475569,
                                                                        ),
                                                              ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ],
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      );
                                    }

                                    // Rapor girilmemiş (bekliyor) şantiye kartı
                                    return Container(
                                      key:
                                          santiyeIndex == 0
                                              ? _santiyeKartiKey
                                              : null,
                                      margin: const EdgeInsets.symmetric(
                                        vertical: 6,
                                        horizontal: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(22),
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: AppTheme.cardGradient(isDark),
                                        ),
                                        border: Border.all(
                                          color: AppTheme.cardBorder(isDark),
                                          width: 1.0,
                                        ),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(
                                              alpha: isDark ? 0.12 : 0.03,
                                            ),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                      child: Material(
                                        color: Colors.transparent,
                                        child: InkWell(
                                          borderRadius: BorderRadius.circular(
                                            22,
                                          ),
                                          onTap:
                                              () => _raporDuzenle(
                                                context,
                                                servisi,
                                                santiyeAdi,
                                                mevcutRapor,
                                                tumIsciler,
                                                seciliGunRaporlari,
                                                tumRaporlar,
                                              ),
                                          child: Padding(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 14,
                                            ),
                                            child: Row(
                                              children: [
                                                Container(
                                                  padding: const EdgeInsets.all(
                                                    9,
                                                  ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        isDark
                                                            ? Colors.white
                                                                .withValues(
                                                                  alpha: 0.06,
                                                                )
                                                            : const Color(
                                                              0xFFF1F5F9,
                                                            ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                  ),
                                                  child: Icon(
                                                    Icons.apartment_outlined,
                                                    color:
                                                        isDark
                                                            ? Colors.white38
                                                            : const Color(
                                                              0xFF94A3B8,
                                                            ),
                                                    size: 20,
                                                  ),
                                                ),
                                                const SizedBox(width: 12),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment:
                                                        CrossAxisAlignment
                                                            .start,
                                                    children: [
                                                      Text(
                                                        santiyeAdi,
                                                        style: TextStyle(
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          fontSize: 16,
                                                          color:
                                                              isDark
                                                                  ? Colors
                                                                      .white70
                                                                  : const Color(
                                                                    0xFF334155,
                                                                  ),
                                                        ),
                                                      ),
                                                      const SizedBox(height: 2),
                                                      Row(
                                                        children: [
                                                          Container(
                                                            width: 6,
                                                            height: 6,
                                                            decoration: BoxDecoration(
                                                              color:
                                                                  isDark
                                                                      ? Colors
                                                                          .white24
                                                                      : const Color(
                                                                        0xFFCBD5E1,
                                                                      ),
                                                              shape:
                                                                  BoxShape
                                                                      .circle,
                                                            ),
                                                          ),
                                                          const SizedBox(
                                                            width: 5,
                                                          ),
                                                          Text(
                                                            "Henüz rapor girilmedi",
                                                            style: TextStyle(
                                                              fontSize: 11.5,
                                                              color:
                                                                  isDark
                                                                      ? Colors
                                                                          .white38
                                                                      : const Color(
                                                                        0xFF94A3B8,
                                                                      ),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 5,
                                                      ),
                                                  decoration: BoxDecoration(
                                                    color:
                                                        isDark
                                                            ? Colors.white
                                                                .withValues(
                                                                  alpha: 0.06,
                                                                )
                                                            : const Color(
                                                              0xFFF8FAFC,
                                                            ),
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          14,
                                                        ),
                                                    border: Border.all(
                                                      color:
                                                          isDark
                                                              ? Colors.white
                                                                  .withValues(
                                                                    alpha: 0.15,
                                                                  )
                                                              : const Color(
                                                                0xFFCBD5E1,
                                                              ),
                                                      width: 1,
                                                    ),
                                                  ),
                                                  child: Row(
                                                    mainAxisSize:
                                                        MainAxisSize.min,
                                                    children: [
                                                      Icon(
                                                        Icons.add_rounded,
                                                        size: 14,
                                                        color:
                                                            isDark
                                                                ? Colors.white70
                                                                : const Color(
                                                                  0xFF475569,
                                                                ),
                                                      ),
                                                      const SizedBox(width: 3),
                                                      Text(
                                                        "Rapor Gir",
                                                        style: TextStyle(
                                                          fontSize: 11.5,
                                                          fontWeight:
                                                              FontWeight.w600,
                                                          color:
                                                              isDark
                                                                  ? Colors
                                                                      .white70
                                                                  : const Color(
                                                                    0xFF475569,
                                                                  ),
                                                        ),
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                );
                              },
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (_isTourActive)
            InteractiveTourOverlay(
              steps: _buildTourSteps(),
              onFinish: _turSonlandir,
              onSkip: _turSonlandir,
            ),
        ],
      ),
    );
  }
}

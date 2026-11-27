import 'package:flutter/material.dart';
import 'animasyon_yardimcisi.dart';
import 'package:provider/provider.dart';
import 'user_model.dart';
import 'firestore_servisi.dart';
import 'data_models.dart';
import 'isci_detay_ekrani.dart';
import 'rol_provider.dart';
import 'dart:ui';
import 'widgets/interactive_tour/interactive_tour_model.dart';
import 'widgets/interactive_tour/interactive_tour_overlay.dart';
import 'tur_servisi.dart';
import 'widgets/glass_surface.dart';
import 'widgets/floating_liquid_app_bar.dart';
import 'widgets/glass_empty_state.dart';
import 'puanlama_servisi.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import 'tema_ayarlari.dart';
import 'format_yardimcisi.dart';
import 'models/kullanici_saha_profili.dart';
import 'santiye_ve_isci_merkezi_ekrani.dart';
import 'widgets/qr_islemleri_widgets.dart';

const double _shellDockBodyPadding = 132;
const double _shellDockFabPadding = 96;

class IsciEkrani extends StatefulWidget {
  final String teamId;
  final bool otomatikTurAktif;
  final double ustEkBosluk;
  const IsciEkrani({
    super.key,
    required this.teamId,
    this.otomatikTurAktif = true,
    this.ustEkBosluk = 0.0,
  });

  @override
  State<IsciEkrani> createState() => _IsciEkraniState();
}

class _IsciEkraniState extends State<IsciEkrani>
    with SingleTickerProviderStateMixin {
  Color get _themePrimary => AppTheme.primary(context);
  Color get _themeAccent => AppTheme.accent(context);
  Color get _themeContrastIcon => AppTheme.contrastIcon(context);

  final TextEditingController _adController = TextEditingController();
  final TextEditingController _maasController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  late AnimationController _demoAnimController;
  late Animation<double> _demoFadeAnimation;
  late Animation<Offset> _demoSlideAnimation;
  bool _turAktif = false;

  final GlobalKey _fabKey = GlobalKey();
  final GlobalKey _searchKey = GlobalKey();
  final GlobalKey _demoCardBadgeKey = GlobalKey();
  final GlobalKey _demoCardMoreKey = GlobalKey();

  static final List<Isci> _demoIsciler = [
    Isci(
      id: 'demo_1',
      ad: 'Ahmet Yılmaz',
      gunlukMaas: 2400,
      isciTuru: 'Çekirdek Ekip',
    ),
    Isci(
      id: 'demo_2',
      ad: 'Mehmet Demir',
      gunlukMaas: 1950,
      isciTuru: 'Misafir',
    ),
  ];

  static const String _turkceAlfabe = 'abcçdefgğhıijklmnoöprsştuüvyz';
  static final Map<String, int> _turkceHarfSirasi = {
    for (int i = 0; i < _turkceAlfabe.length; i++) _turkceAlfabe[i]: i,
  };

  String _turkceKucukHarf(String metin) {
    return metin.replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase();
  }

  int _turkceMetinKarsilastir(String a, String b) {
    final aa = _turkceKucukHarf(a).trim();
    final bb = _turkceKucukHarf(b).trim();
    final minUzunluk = aa.length < bb.length ? aa.length : bb.length;

    for (int i = 0; i < minUzunluk; i++) {
      final ca = aa[i];
      final cb = bb[i];
      if (ca == cb) continue;

      final sa = _turkceHarfSirasi[ca];
      final sb = _turkceHarfSirasi[cb];

      if (sa != null && sb != null) {
        return sa.compareTo(sb);
      }
      if (sa != null) return -1;
      if (sb != null) return 1;
      return ca.codeUnitAt(0).compareTo(cb.codeUnitAt(0));
    }

    return aa.length.compareTo(bb.length);
  }

  @override
  void initState() {
    super.initState();
    _demoAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 550),
    );

    _demoFadeAnimation = CurvedAnimation(
      parent: _demoAnimController,
      curve: Curves.easeOutCubic,
    );

    _demoSlideAnimation = Tween<Offset>(
      begin: const Offset(0, 0.12),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _demoAnimController, curve: Curves.easeOutBack),
    );

    if (widget.otomatikTurAktif) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _turKontrol();
      });
    }
  }

  @override
  void dispose() {
    _demoAnimController.dispose();
    _adController.dispose();
    _maasController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _turKontrol() async {
    final gosterildi = await TurServisi.isciTurGosterildiMi();
    if (!gosterildi && mounted) {
      await Future.delayed(const Duration(milliseconds: 600));
      if (mounted) _turBaslat();
    }
  }

  Future<void> _turBaslat({bool zorla = false}) async {
    if (_turAktif && !zorla) return;

    setState(() {
      _turAktif = true;
    });

    // Örnek işçi kartları yumuşakça içeri akar
    await _demoAnimController.forward();
  }

  Future<void> _turBitir() async {
    // Tur tamamlandığında veya atlandığında örnek işçiler pürüzsüzce kaybolur
    await _demoAnimController.reverse();
    if (mounted) {
      setState(() {
        _turAktif = false;
      });
    }
    await TurServisi.isciTurGosterildiOlarakIsaretle();
  }

  List<TourStep> _buildTourSteps() {
    return [
      const TourStep(
        id: 'isci_giris',
        title: 'İşçi Yönetim Merkezi',
        description:
            'Şantiyelerinizde çalışan tüm usta, kalfa ve taşeron personellerinizi buradan listeleyebilir, arayabilir ve yönetebilirsiniz.',
        icon: Icons.groups_rounded,
      ),
      TourStep(
        id: 'isci_rozet',
        targetKey: _demoCardBadgeKey,
        title: 'İşçi Kimliği & Rozeti',
        description:
            'Ad ve soyadın ilk harfleriyle oluşturulan özel cam rozet sayesinde işçilerinizi anında tanırsınız. Karta dokunarak geçmiş puantajlarına ve hakedişlerine ulaşabilirsiniz.',
        icon: Icons.badge_outlined,
        targetBorderRadius: 16,
      ),
      TourStep(
        id: 'isci_menu',
        targetKey: _demoCardMoreKey,
        title: '3 Nokta İşlem Menüsü',
        description:
            'Üç noktaya dokunarak işçinin günlük yevmiyesini güncelleyebilir, şantiye ekibinden silebilir veya mobil hesabına bağlayabilirsiniz.',
        icon: Icons.more_vert_rounded,
        targetBorderRadius: 14,
      ),
      TourStep(
        id: 'isci_arama',
        targetKey: _searchKey,
        title: 'Akıllı Arama Çubuğu',
        description:
            'Yüzlerce çalışanınız olsa dahi, arama kutusuna isim yazarak dilediğiniz işçiyi saniyeler içinde anında filtreleyin.',
        icon: Icons.search_rounded,
        targetBorderRadius: 14,
      ),
      TourStep(
        id: 'isci_ekle',
        targetKey: _fabKey,
        title: 'Yeni İşçi Tanımlama',
        description:
            'Ekibinize yeni bir usta veya işçi katıldığında bu butona dokunarak adını, günlük ücretini ve ekip türünü girip hemen ekleyebilirsiniz.',
        icon: Icons.person_add_rounded,
        targetBorderRadius: 18,
      ),
    ];
  }

  // İşçi Ekleme veya Düzenleme Diyaloğu
  Future<void> _isciEkleVeyaDuzenleDialog(
    FirestoreServisi servisi, {
    Isci? mevcutIsci,
  }) async {
    if (mevcutIsci != null) {
      _adController.text = mevcutIsci.ad;
      _maasController.text = Formatlayici.inputMetni(mevcutIsci.gunlukMaas);
    } else {
      _adController.clear();
      _maasController.clear();
    }

    String seciliTur = mevcutIsci?.isciTuru ?? "Çekirdek Ekip";
    int eklemeModu = 0; // 0: Normal İşçi, 1: Uygulamada Kayıtlı İşçi
    int kayitliYontem = 0; // 0: Kullanıcı Adı, 1: QR Okut, 2: Bağlantı Paylaş
    final aramaCtrl = TextEditingController();
    List<Map<String, dynamic>> aramaSonuclari = [];
    bool araniyor = false;
    bool kaydediliyor = false;
    String? hataMesaji;
    Map<String, dynamic>? seciliKayitliKullanici;

    showModalBottomSheet(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final modalPrimary = AppTheme.primary(ctx, listen: false);
        final textPrimary = isDark ? Colors.white : const Color(0xFF102A43);
        final textSecondary = isDark ? Colors.white70 : const Color(0xFF64748B);
        final inputFill = isDark
            ? Colors.white.withValues(alpha: 0.06)
            : Colors.black.withValues(alpha: 0.04);

        return StatefulBuilder(
          builder: (modalCtx, setStateDialog) {
            Future<void> kullaniciAraTetikle(String sorgu) async {
              final temiz = sorgu.trim();
              if (temiz.length < 2) {
                setStateDialog(() {
                  aramaSonuclari = [];
                  araniyor = false;
                  hataMesaji = null;
                });
                return;
              }
              setStateDialog(() {
                araniyor = true;
                hataMesaji = null;
              });
              try {
                final sonuclar = await servisi.kullaniciAra(temiz);
                if (modalCtx.mounted) {
                  setStateDialog(() {
                    aramaSonuclari = sonuclar;
                    araniyor = false;
                  });
                }
              } catch (e) {
                if (modalCtx.mounted) {
                  setStateDialog(() {
                    araniyor = false;
                    hataMesaji = 'Arama yapılamadı: $e';
                  });
                }
              }
            }

            Future<void> qrIleKayitliIsciTara() async {
              final raw = await QrTarayiciEkrani.tara(
                modalCtx,
                baslik: 'İşçi Profil QR Okut',
                altAciklama: 'Eklemek istediğiniz işçinin Profil QR kodunu okutun',
                yonergeler: const [
                  'İşçi kendi telefonunda Profil > Profil QR Kodum bölümünü açar.',
                  'QR kodu okuttuğunuzda kişinin hesabı otomatik seçilir.',
                  'Günlük yevmiyesini girip tek dokunuşla kaydedebilirsiniz.',
                ],
              );
              if (raw == null || !modalCtx.mounted) return;
              final sonuc = QrBaglantiYardimcisi.cozumle(raw);
              if (sonuc.tur != QrIcerikTuru.profil) {
                setStateDialog(() {
                  hataMesaji = 'Geçerli bir kullanıcı profil QR kodu okutulmadı.';
                });
                return;
              }
              setStateDialog(() {
                araniyor = true;
                hataMesaji = null;
              });
              final bulunan = await servisi.kayitliKullaniciGetir(
                uid: sonuc.uid,
                username: sonuc.username,
              );
              if (!modalCtx.mounted) return;
              if (bulunan == null) {
                setStateDialog(() {
                  araniyor = false;
                  hataMesaji = 'Bu QR koda ait kayıtlı kullanıcı bulunamadı.';
                });
                return;
              }
              setStateDialog(() {
                araniyor = false;
                seciliKayitliKullanici = bulunan;
                _adController.text = (bulunan['adSoyad'] ?? '').toString();
                kayitliYontem = 1;
                hataMesaji = null;
              });
            }

            Future<void> baglantiIleIsciDavetEt({bool qrGoster = false}) async {
              final ekipBilgi = await servisi.ekipBilgisiGetir(widget.teamId);
              if (!modalCtx.mounted) return;
              final ekipAdi = (ekipBilgi?['ad'] ?? 'Şantiye Ekibi').toString();
              final link = QrBaglantiYardimcisi.ekipDavetLinkiUret(
                ekipId: widget.teamId,
                ekipAdi: ekipAdi,
                isciDaveti: true,
              );
              final mesaj =
                  '🏗️ Şantiye Puantaj Defteri – İşçi Daveti\n\n“$ekipAdi” ekibine işçi olarak katılmak ve yevmiyelerinizi canlı takip etmek için bağlantıya dokunun:\n$link';
              if (qrGoster) {
                await QrKodGosterModal.goster(
                  context: modalCtx,
                  baslik: 'İşçi Davet QR Kodu',
                  altBaslik: '“$ekipAdi” ekibine işçi davet edin',
                  qrVerisi: link,
                  paylasimMetni: mesaj,
                  ikon: Icons.person_add_alt_1_rounded,
                  yonergeler: const [
                    'İşçi bu QR kodu okutarak veya bağlantıya dokunarak ekibe katılır.',
                    'Katıldıktan sonra İşçiler ekranından hesabını doğrudan eşleştirebilirsiniz.',
                    'İsterseniz işçinin Profil QR kodunu okutarak anında da ekleyebilirsiniz.',
                  ],
                );
              } else {
                await Share.share(mesaj, subject: '“$ekipAdi” İşçi Daveti');
              }
            }

            return AnimatedPadding(
              duration: const Duration(milliseconds: 160),
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(modalCtx).bottom,
              ),
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 24, 12, 12),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                      child: Container(
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors:
                                isDark
                                    ? [
                                      const Color(0xFF131922).withValues(alpha: 0.93),
                                      const Color(0xFF0A0E15).withValues(alpha: 0.96),
                                    ]
                                    : [
                                      Colors.white.withValues(alpha: 0.93),
                                      const Color(0xFFF0F6F9).withValues(alpha: 0.96),
                                    ],
                          ),
                          borderRadius: BorderRadius.circular(28),
                          border: Border.all(
                            color:
                                isDark
                                    ? Colors.white.withValues(alpha: 0.16)
                                    : Colors.white.withValues(alpha: 0.90),
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.18),
                              blurRadius: 28,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Center(
                          child: Container(
                            width: 42,
                            height: 4,
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white24 : Colors.black26,
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                mevcutIsci != null
                                    ? 'İşçiyi Düzenle'
                                    : 'Yeni İşçi Ekle',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: textPrimary,
                                  fontSize: 19,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(ctx),
                              icon: Icon(Icons.close_rounded, color: textSecondary),
                            ),
                          ],
                        ),

                        // YENİ İŞÇİ MOD SEÇİCİ (NORMAL vs UYGULAMADA KAYITLI)
                        if (mevcutIsci == null) ...[
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.all(4),
                            decoration: BoxDecoration(
                              color: inputFill,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: AppTheme.cardBorder(isDark)),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(11),
                                    onTap: () => setStateDialog(() {
                                      eklemeModu = 0;
                                      hataMesaji = null;
                                    }),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 180),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: eklemeModu == 0
                                            ? modalPrimary
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.person_add_rounded,
                                            size: 16,
                                            color: eklemeModu == 0
                                                ? Colors.white
                                                : textSecondary,
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              'Normal İşçi',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: eklemeModu == 0
                                                    ? Colors.white
                                                    : textSecondary,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(11),
                                    onTap: () => setStateDialog(() {
                                      eklemeModu = 1;
                                      hataMesaji = null;
                                    }),
                                    child: AnimatedContainer(
                                      duration: const Duration(milliseconds: 180),
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                        horizontal: 8,
                                      ),
                                      decoration: BoxDecoration(
                                        color: eklemeModu == 1
                                            ? modalPrimary
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(11),
                                      ),
                                      child: Row(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.verified_user_rounded,
                                            size: 16,
                                            color: eklemeModu == 1
                                                ? Colors.white
                                                : textSecondary,
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              'Kayıtlı İşçi',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12.5,
                                                fontWeight: FontWeight.w700,
                                                color: eklemeModu == 1
                                                    ? Colors.white
                                                    : textSecondary,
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
                        ],
                        const SizedBox(height: 14),

                        // KAYITLI İŞÇİ EKLEME BÖLÜMÜ
                        if (mevcutIsci == null && eklemeModu == 1) ...[
                          // 3 YÖNTEM SEÇİCİ: KULLANICI ADI / QR OKUT / BAĞLANTI PAYLAŞ
                          Row(
                            children: [
                              Expanded(
                                child: _kayitliYontemButon(
                                  isDark: isDark,
                                  secili: kayitliYontem == 0,
                                  ikon: Icons.alternate_email_rounded,
                                  etiket: 'Kullanıcı Adı',
                                  onTap: () => setStateDialog(() {
                                    kayitliYontem = 0;
                                    hataMesaji = null;
                                  }),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: _kayitliYontemButon(
                                  isDark: isDark,
                                  secili: kayitliYontem == 1,
                                  ikon: Icons.qr_code_scanner_rounded,
                                  etiket: 'QR Okut',
                                  onTap: () {
                                    setStateDialog(() {
                                      kayitliYontem = 1;
                                      hataMesaji = null;
                                    });
                                    qrIleKayitliIsciTara();
                                  },
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: _kayitliYontemButon(
                                  isDark: isDark,
                                  secili: kayitliYontem == 2,
                                  ikon: Icons.link_rounded,
                                  etiket: 'Bağlantı',
                                  onTap: () => setStateDialog(() {
                                    kayitliYontem = 2;
                                    hataMesaji = null;
                                  }),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // YÖNERGE KUTUSU
                          Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: modalPrimary.withValues(alpha: isDark ? 0.12 : 0.08),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: modalPrimary.withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(Icons.info_outline_rounded, size: 16, color: modalPrimary),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    kayitliYontem == 0
                                        ? 'İşçinin uygulamadaki @kullanıcı adını yazıp seçin. Puantajları kendi hesabıyla otomatik eşleşir.'
                                        : kayitliYontem == 1
                                            ? 'İşçi Profil > Profil QR Kodum ekranını açar; siz QR Okut ile taradığınızda hesabı doğrudan seçilir.'
                                            : 'Davet bağlantısını veya QR kodunu paylaşın; işçi bağlantıya dokunup ekibe kolayca dahil olsun.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      height: 1.35,
                                      color: textSecondary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          if (kayitliYontem == 0) ...[
                            TextField(
                              controller: aramaCtrl,
                              onChanged: kullaniciAraTetikle,
                              style: TextStyle(color: textPrimary),
                              decoration: InputDecoration(
                                hintText: 'Kullanıcı adı ara (örn: ahmet_usta)',
                                hintStyle: TextStyle(color: textSecondary),
                                prefixIcon: Icon(Icons.search_rounded, color: textSecondary),
                                suffixIcon: araniyor
                                    ? const Padding(
                                        padding: EdgeInsets.all(12),
                                        child: SizedBox(
                                          width: 16,
                                          height: 16,
                                          child: CircularProgressIndicator(strokeWidth: 2),
                                        ),
                                      )
                                    : null,
                                filled: true,
                                fillColor: inputFill,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                            if (aramaSonuclari.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              ConstrainedBox(
                                constraints: const BoxConstraints(maxHeight: 160),
                                child: ListView.separated(
                                  shrinkWrap: true,
                                  itemCount: aramaSonuclari.length,
                                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                                  itemBuilder: (_, idx) {
                                    final u = aramaSonuclari[idx];
                                    final secildi = seciliKayitliKullanici?['uid'] == u['uid'];
                                    final ad = (u['adSoyad'] ?? '').toString();
                                    final uname = (u['username'] ?? '').toString();
                                    return InkWell(
                                      borderRadius: BorderRadius.circular(12),
                                      onTap: () {
                                        setStateDialog(() {
                                          seciliKayitliKullanici = u;
                                          _adController.text = ad;
                                          aramaSonuclari = [];
                                          hataMesaji = null;
                                        });
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 9,
                                        ),
                                        decoration: BoxDecoration(
                                          color: secildi
                                              ? modalPrimary.withValues(alpha: 0.16)
                                              : inputFill,
                                          borderRadius: BorderRadius.circular(12),
                                          border: Border.all(
                                            color: secildi
                                                ? modalPrimary
                                                : AppTheme.cardBorder(isDark),
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            CircleAvatar(
                                              radius: 16,
                                              backgroundColor: modalPrimary,
                                              child: Text(
                                                ad.isNotEmpty ? ad[0].toUpperCase() : '?',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 10),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    ad,
                                                    maxLines: 1,
                                                    overflow: TextOverflow.ellipsis,
                                                    style: TextStyle(
                                                      color: textPrimary,
                                                      fontWeight: FontWeight.w700,
                                                      fontSize: 13.5,
                                                    ),
                                                  ),
                                                  if (uname.isNotEmpty)
                                                    Text(
                                                      '@$uname',
                                                      maxLines: 1,
                                                      overflow: TextOverflow.ellipsis,
                                                      style: TextStyle(
                                                        color: modalPrimary,
                                                        fontSize: 12,
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                            Icon(
                                              Icons.add_circle_outline_rounded,
                                              color: modalPrimary,
                                              size: 20,
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ] else if (kayitliYontem == 1) ...[
                            OutlinedButton.icon(
                              onPressed: qrIleKayitliIsciTara,
                              icon: Icon(Icons.qr_code_scanner_rounded, color: modalPrimary),
                              label: Text(
                                seciliKayitliKullanici == null
                                    ? 'Kamerayı Aç ve İşçi QR Okut'
                                    : 'Başka Bir QR Okut',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 13),
                                side: BorderSide(color: modalPrimary.withValues(alpha: 0.5)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                          ] else if (kayitliYontem == 2) ...[
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => baglantiIleIsciDavetEt(qrGoster: true),
                                    icon: Icon(Icons.qr_code_2_rounded, size: 18, color: modalPrimary),
                                    label: const Text(
                                      'Davet QR Göster',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                      side: BorderSide(color: modalPrimary.withValues(alpha: 0.45)),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () => baglantiIleIsciDavetEt(qrGoster: false),
                                    icon: const Icon(Icons.share_rounded, size: 18),
                                    label: const Text(
                                      'Bağlantı Paylaş',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: modalPrimary,
                                      foregroundColor: Colors.white,
                                      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],

                          // SEÇİLİ KAYITLI KULLANICI KARTI
                          if (seciliKayitliKullanici != null) ...[
                            const SizedBox(height: 12),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: modalPrimary.withValues(alpha: isDark ? 0.16 : 0.10),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: modalPrimary.withValues(alpha: 0.45),
                                ),
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 18,
                                    backgroundColor: modalPrimary,
                                    child: const Icon(
                                      Icons.verified_user_rounded,
                                      color: Colors.white,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          (seciliKayitliKullanici!['adSoyad'] ?? '').toString(),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color: textPrimary,
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                          ),
                                        ),
                                        if ((seciliKayitliKullanici!['username'] ?? '')
                                            .toString()
                                            .isNotEmpty)
                                          Text(
                                            '@${seciliKayitliKullanici!['username']}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: modalPrimary,
                                              fontSize: 12,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () => setStateDialog(() {
                                      seciliKayitliKullanici = null;
                                      _adController.clear();
                                    }),
                                    icon: Icon(Icons.close_rounded, size: 18, color: textSecondary),
                                  ),
                                ],
                              ),
                            ),
                          ],
                          const SizedBox(height: 14),
                        ],

                        // TÜR SEÇİMİ VE FORM (Normal İşçi, Düzenleme veya Seçili Kayıtlı İşçi)
                        if (mevcutIsci != null ||
                            eklemeModu == 0 ||
                            seciliKayitliKullanici != null) ...[
                          Row(
                            children: [
                              Expanded(
                                child: ChoiceChip(
                                  label: const SizedBox(
                                    width: double.infinity,
                                    child: Text(
                                      "Çekirdek Ekip",
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  selected: seciliTur == "Çekirdek Ekip",
                                  onSelected: (val) {
                                    if (val) {
                                      setStateDialog(() => seciliTur = "Çekirdek Ekip");
                                    }
                                  },
                                  selectedColor: modalPrimary.withValues(alpha: 0.28),
                                  labelStyle: TextStyle(
                                    color: seciliTur == "Çekirdek Ekip"
                                        ? (isDark ? Colors.white : modalPrimary)
                                        : textSecondary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  backgroundColor: inputFill,
                                  side: BorderSide.none,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: ChoiceChip(
                                  label: const SizedBox(
                                    width: double.infinity,
                                    child: Text(
                                      "Misafir",
                                      textAlign: TextAlign.center,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  selected: seciliTur == "Misafir",
                                  onSelected: (val) {
                                    if (val) {
                                      setStateDialog(() => seciliTur = "Misafir");
                                    }
                                  },
                                  selectedColor: modalPrimary.withValues(alpha: 0.28),
                                  labelStyle: TextStyle(
                                    color: seciliTur == "Misafir"
                                        ? (isDark ? Colors.white : modalPrimary)
                                        : textSecondary,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  backgroundColor: inputFill,
                                  side: BorderSide.none,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 14),

                          // AD SOYAD INPUT
                          TextField(
                            controller: _adController,
                            style: TextStyle(color: textPrimary),
                            decoration: InputDecoration(
                              hintText: "Ad Soyad",
                              hintStyle: TextStyle(color: textSecondary),
                              prefixIcon: Icon(Icons.person, color: textSecondary),
                              filled: true,
                              fillColor: inputFill,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),

                          // MAAŞ INPUT
                          TextField(
                            controller: _maasController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            inputFormatters: const [SayiFormatlayici()],
                            style: TextStyle(color: textPrimary),
                            decoration: InputDecoration(
                              hintText: "Günlük Maaş (TL)",
                              hintStyle: TextStyle(color: textSecondary),
                              prefixIcon: Icon(
                                Icons.currency_lira_rounded,
                                color: textSecondary,
                              ),
                              filled: true,
                              fillColor: inputFill,
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                                borderSide: BorderSide.none,
                              ),
                            ),
                          ),
                        ],

                        if (hataMesaji != null && hataMesaji!.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Text(
                            hataMesaji!,
                            style: const TextStyle(
                              color: Colors.redAccent,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],

                        const SizedBox(height: 18),

                        // BUTONLAR
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(ctx),
                                style: OutlinedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(vertical: 13),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text("İptal"),
                              ),
                            ),
                            if (mevcutIsci != null ||
                                eklemeModu == 0 ||
                                seciliKayitliKullanici != null) ...[
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton(
                                  onPressed: kaydediliyor
                                      ? null
                                      : () async {
                                          if (_adController.text.trim().isEmpty ||
                                              _maasController.text.trim().isEmpty) {
                                            setStateDialog(() {
                                              hataMesaji =
                                                  'Lütfen ad soyad ve günlük maaş bilgisini girin.';
                                            });
                                            return;
                                          }
                                          setStateDialog(() {
                                            kaydediliyor = true;
                                            hataMesaji = null;
                                          });
                                          try {
                                            final maas = Formatlayici.parse(
                                              _maasController.text,
                                            );
                                            if (mevcutIsci != null) {
                                              final isci = Isci(
                                                id: mevcutIsci.id,
                                                ad: _adController.text.trim(),
                                                gunlukMaas: maas,
                                                isciTuru: seciliTur,
                                                linkedUserId: mevcutIsci.linkedUserId,
                                              );
                                              await servisi.isciGuncelle(
                                                widget.teamId,
                                                isci,
                                              );
                                            } else if (eklemeModu == 1 &&
                                                seciliKayitliKullanici != null) {
                                              await servisi
                                                  .kayitliKullaniciyiIsciOlarakEkle(
                                                ekipId: widget.teamId,
                                                targetUid:
                                                    seciliKayitliKullanici!['uid']
                                                        .toString(),
                                                adSoyad: _adController.text.trim(),
                                                gunlukMaas: maas,
                                                isciTuru: seciliTur,
                                              );
                                            } else {
                                              final isci = Isci(
                                                ad: _adController.text.trim(),
                                                gunlukMaas: maas,
                                                isciTuru: seciliTur,
                                              );
                                              await servisi.isciEkle(
                                                widget.teamId,
                                                isci,
                                              );
                                            }
                                            if (modalCtx.mounted) {
                                              Navigator.of(modalCtx).pop();
                                            }
                                            if (mounted) {
                                              WidgetsBinding.instance
                                                  .addPostFrameCallback((_) {
                                                if (mounted) {
                                                  PuanlamaServisi
                                                      .islemSonrasiKontrolEtVeGoster(
                                                    context,
                                                  );
                                                }
                                              });
                                            }
                                          } catch (e) {
                                            if (modalCtx.mounted) {
                                              setStateDialog(() {
                                                kaydediliyor = false;
                                                hataMesaji = e
                                                    .toString()
                                                    .replaceFirst('Exception: ', '');
                                              });
                                            }
                                          }
                                        },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: modalPrimary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 13),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  child: kaydediliyor
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Text(
                                          eklemeModu == 1 && mevcutIsci == null
                                              ? "Kayıtlı İşçiyi Ekle"
                                              : "Kaydet",
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                      ),
                    ),
                  ),
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      aramaCtrl.dispose();
    });
  }

  Widget _kayitliYontemButon({
    required bool isDark,
    required bool secili,
    required IconData ikon,
    required String etiket,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
        decoration: BoxDecoration(
          color: secili
              ? _themePrimary.withValues(alpha: isDark ? 0.24 : 0.14)
              : (isDark
                  ? Colors.white.withValues(alpha: 0.05)
                  : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: secili ? _themePrimary : AppTheme.cardBorder(isDark),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              ikon,
              size: 19,
              color: secili
                  ? _themePrimary
                  : (isDark ? Colors.white70 : const Color(0xFF475569)),
            ),
            const SizedBox(height: 4),
            Text(
              etiket,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: secili
                    ? (isDark ? Colors.white : _themePrimary)
                    : (isDark ? Colors.white70 : const Color(0xFF475569)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _silmeOnayi(
    FirestoreServisi servisi,
    String isciId,
    String isciAdi,
  ) async {
    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "Kapat",
      barrierColor: Colors.black.withValues(alpha: 0.65),
      transitionDuration: const Duration(milliseconds: 240),
      transitionBuilder: AnimasyonluDialog.gecisYapici,
      pageBuilder: (ctx, anim1, anim2) {
        return Stack(
          children: [
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
              child: Container(color: Colors.transparent),
            ),
            Center(
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 24),
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: AppTheme.cardGradient(true),
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: AppTheme.cardBorder(true)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.5),
                      blurRadius: 24,
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.person_remove,
                        color: Colors.redAccent,
                        size: 48,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        "İşçiyi Sil",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        "'$isciAdi' adlı işçiyi silmek istediğinize emin misiniz?",
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.grey[300], fontSize: 15),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.pop(ctx),
                              child: const Text(
                                "İptal",
                                style: TextStyle(color: Colors.grey),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                Navigator.pop(ctx);
                                try {
                                  await servisi.isciSil(
                                    widget.teamId,
                                    isciId,
                                    isciAdi,
                                  );
                                } catch (e) {
                                  if (mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text('Silme hatası: $e'),
                                      ),
                                    );
                                  }
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.redAccent,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                "Sil",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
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
          ],
        );
      },
    );
  }

  Future<void> _hesapBaglaDialog(
    FirestoreServisi servisi,
    Isci isci,
    List<Isci> tumIsciler,
  ) async {
    Map<String, dynamic>? seciliUye;

    showDialog(
      context: context,
      builder: (ctx) {
        final bool isDark = Theme.of(context).brightness == Brightness.dark;
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              backgroundColor: isDark ? const Color(0xFF0A0C10) : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: AppTheme.cardBorder(isDark)),
              ),
              titlePadding: const EdgeInsets.fromLTRB(24, 24, 24, 10),
              contentPadding: const EdgeInsets.symmetric(horizontal: 24),
              actionsPadding: const EdgeInsets.fromLTRB(24, 16, 24, 20),
              title: Row(
                children: [
                  Icon(
                    Icons.link_rounded,
                    color: const Color(0xFF3B82F6),
                    size: 24,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'Hesabı Bağla',
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Bu işçiye bağlamak istediğiniz ekip üyesini seçin. Her üyeye yalnızca bir işçi hesabı bağlanabilir.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.4,
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                    ),
                  ),
                  const SizedBox(height: 20),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxHeight: 260),
                    child: StreamBuilder<List<Map<String, dynamic>>>(
                      stream: servisi.getEkipUyeleriStream(widget.teamId),
                      builder: (context, snapshot) {
                        if (snapshot.connectionState ==
                            ConnectionState.waiting) {
                          return const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24.0),
                              child: CircularProgressIndicator(),
                            ),
                          );
                        }
                        if (snapshot.hasError) {
                          return Text(
                            'Hata: ${snapshot.error}',
                            style: const TextStyle(color: Colors.redAccent),
                          );
                        }

                        final tumUyeler = snapshot.data ?? [];

                        // Zaten eşleşmiş Uid'leri bul
                        final bagliUidler =
                            tumIsciler
                                .where(
                                  (i) =>
                                      i.id != isci.id && i.linkedUserId != null,
                                )
                                .map((i) => i.linkedUserId!)
                                .toSet();

                        // Eşleşmemiş üyeleri filtrele
                        final uyeler =
                            tumUyeler
                                .where(
                                  (uye) => !bagliUidler.contains(uye['uid']),
                                )
                                .toList();

                        if (uyeler.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    Icons.group_off_rounded,
                                    size: 44,
                                    color:
                                        isDark
                                            ? Colors.grey[600]
                                            : Colors.grey[400],
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Bağlanabilecek uygun üye kalmadı.',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color:
                                          isDark
                                              ? Colors.grey[400]
                                              : Colors.grey[600],
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '(Tüm ekip üyeleri zaten eşleştirilmiş)',
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                      color:
                                          isDark
                                              ? Colors.grey[600]
                                              : Colors.grey[500],
                                      fontSize: 11,
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        return Theme(
                          data: Theme.of(context).copyWith(
                            scrollbarTheme: ScrollbarThemeData(
                              thumbColor: WidgetStateProperty.all(
                                isDark ? Colors.white24 : Colors.black12,
                              ),
                            ),
                          ),
                          child: Scrollbar(
                            thumbVisibility: true,
                            child: ListView.separated(
                              shrinkWrap: true,
                              itemCount: uyeler.length,
                              padding: const EdgeInsets.only(right: 8),
                              separatorBuilder:
                                  (context, index) => const SizedBox(height: 8),
                              itemBuilder: (context, index) {
                                final uye = uyeler[index];
                                final String username =
                                    uye['username'] ?? 'İsimsiz';
                                final String email = uye['email'] ?? '';
                                final bool isSelected =
                                    seciliUye?['uid'] == uye['uid'];
                                final String ilkHarf =
                                    username.isNotEmpty
                                        ? username[0].toUpperCase()
                                        : '?';

                                return InkWell(
                                  onTap: () {
                                    setState(() {
                                      seciliUye = uye;
                                    });
                                  },
                                  borderRadius: BorderRadius.circular(14),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 180),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          isSelected
                                              ? const Color(
                                                0xFF3B82F6,
                                              ).withValues(
                                                alpha: isDark ? 0.15 : 0.08,
                                              )
                                              : (isDark
                                                  ? Colors.white.withValues(
                                                    alpha: 0.02,
                                                  )
                                                  : Colors.grey[50]),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color:
                                            isSelected
                                                ? const Color(0xFF3B82F6)
                                                : (isDark
                                                    ? Colors.white.withValues(
                                                      alpha: 0.06,
                                                    )
                                                    : Colors.grey[200]!),
                                        width: isSelected ? 1.5 : 1.0,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        // Profil Avatarı
                                        CircleAvatar(
                                          radius: 16,
                                          backgroundColor:
                                              isSelected
                                                  ? const Color(0xFF3B82F6)
                                                  : (isDark
                                                      ? Colors.grey[800]
                                                      : Colors.grey[300]),
                                          child: Text(
                                            ilkHarf,
                                            style: TextStyle(
                                              color:
                                                  isSelected
                                                      ? Colors.white
                                                      : (isDark
                                                          ? Colors.grey[200]
                                                          : Colors.grey[700]),
                                              fontWeight: FontWeight.bold,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 12),
                                        // Üye Bilgileri
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                username,
                                                style: TextStyle(
                                                  color:
                                                      isDark
                                                          ? Colors.white
                                                          : Colors.black87,
                                                  fontWeight:
                                                      isSelected
                                                          ? FontWeight.w600
                                                          : FontWeight.w500,
                                                  fontSize: 13,
                                                ),
                                              ),
                                              const SizedBox(height: 2),
                                              Text(
                                                email,
                                                style: TextStyle(
                                                  color:
                                                      isDark
                                                          ? Colors.grey[500]
                                                          : Colors.grey[500],
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        // Seçim İndikatörü (Radyo Buton)
                                        AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 180,
                                          ),
                                          width: 18,
                                          height: 18,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color:
                                                  isSelected
                                                      ? const Color(0xFF3B82F6)
                                                      : (isDark
                                                          ? Colors.grey[700]!
                                                          : Colors.grey[400]!),
                                              width: isSelected ? 5.5 : 1.5,
                                            ),
                                            color:
                                                isSelected
                                                    ? Colors.transparent
                                                    : Colors.transparent,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    'İptal',
                    style: TextStyle(
                      color: isDark ? Colors.grey[400] : Colors.grey[600],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF3B82F6),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed:
                      seciliUye == null
                          ? null
                          : () async {
                            try {
                              await servisi.isciyiUidIleHesabaBagla(
                                widget.teamId,
                                isci.id!,
                                seciliUye!['uid'],
                                seciliUye!['email'],
                              );
                              if (mounted && ctx.mounted) Navigator.pop(ctx);
                            } catch (e) {
                              if (mounted && context.mounted) {
                                showDialog(
                                  context: context,
                                  builder:
                                      (errCtx) => AlertDialog(
                                        backgroundColor:
                                            isDark
                                                ? const Color(0xFF1E1E1E)
                                                : Colors.white,
                                        title: Text(
                                          'Hata',
                                          style: TextStyle(
                                            color:
                                                isDark
                                                    ? Colors.white
                                                    : Colors.black87,
                                          ),
                                        ),
                                        content: Text(
                                          e.toString().replaceAll(
                                            'Exception: ',
                                            '',
                                          ),
                                          style: TextStyle(
                                            color:
                                                isDark
                                                    ? Colors.grey[350]
                                                    : Colors.black87,
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed:
                                                () => Navigator.pop(errCtx),
                                            child: const Text('Tamam'),
                                          ),
                                        ],
                                      ),
                                );
                              }
                            }
                          },
                  child: const Text(
                    'Bağla',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _baglantiKaldir(FirestoreServisi servisi, Isci isci) async {
    final bool? onay = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('Bağlantıyı Kaldır'),
            content: const Text(
              'Bu işçinin hesap bağlantısını kaldırmak istediğinize emin misiniz?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('İptal'),
              ),
              ElevatedButton(
                onPressed: () => Navigator.pop(ctx, true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.redAccent,
                ),
                child: const Text('Kaldır'),
              ),
            ],
          ),
    );

    if (onay == true) {
      try {
        await servisi.isciBaglantisiniKaldir(widget.teamId, isci.id!);
      } catch (e) {
        if (mounted) {
          showDialog(
            context: context,
            builder:
                (errCtx) => AlertDialog(
                  title: const Text('Hata'),
                  content: Text(e.toString().replaceAll('Exception: ', '')),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(errCtx),
                      child: const Text('Tamam'),
                    ),
                  ],
                ),
          );
        }
      }
    }
  }

  Widget _buildSearchField(bool isDark) {
    return Container(
      key: _searchKey,
      child: TextField(
        controller: _searchController,
        onChanged: (value) {
          setState(() {
            _searchQuery = _turkceKucukHarf(value);
          });
        },
        decoration: InputDecoration(
          hintText: 'İşçi Ara...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon:
              _searchQuery.isNotEmpty
                  ? IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      setState(() {
                        _searchQuery = '';
                      });
                    },
                  )
                  : null,
          filled: true,
          fillColor:
              isDark ? Colors.white.withValues(alpha: 0.05) : Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: BorderSide.none,
          ),
          contentPadding: const EdgeInsets.symmetric(vertical: 0),
        ),
      ),
    );
  }

  Future<void> _iscileriMetinOlarakPaylas(
    BuildContext context,
    bool isFinans,
    String teamId,
  ) async {
    try {
      final user = Provider.of<UserModel?>(context, listen: false);
      final servisi = FirestoreServisi(kullaniciId: user?.uid ?? '');
      final isciler = await servisi.getIscilerStream(teamId).first;
      if (isciler.isEmpty) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Paylaşılacak işçi kaydı bulunamadı.'),
            ),
          );
        }
        return;
      }
      isciler.sort((a, b) => _turkceMetinKarsilastir(a.ad, b.ad));
      final dateStr = DateFormat('dd.MM.yyyy').format(DateTime.now());
      final sb = StringBuffer();
      sb.writeln('👷 İŞÇİ LİSTESİ');
      sb.writeln('📅 Tarih: $dateStr');
      sb.writeln('👥 Toplam: ${isciler.length} İşçi');
      sb.writeln('──────────────────────────────');
      for (int i = 0; i < isciler.length; i++) {
        final isci = isciler[i];
        final maasText =
            isFinans
                ? ' | Günlük: ${isci.gunlukMaas.toStringAsFixed(0)} ₺'
                : '';
        sb.writeln('${i + 1}. ${isci.ad} (${isci.isciTuru})$maasText');
      }
      sb.writeln('──────────────────────────────');
      sb.writeln('Şantiye Puantaj Defteri');

      final size = MediaQuery.of(context).size;
      final origin = Rect.fromCenter(
        center: Offset(size.width / 2, size.height / 2),
        width: 10,
        height: 10,
      );

      await Share.share(sb.toString(), sharePositionOrigin: origin);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Paylaşım hatası: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<UserModel?>(context, listen: false);
    final servisi = FirestoreServisi(kullaniciId: user?.uid ?? '');
    final bool isDark = Theme.of(context).brightness == Brightness.dark;
    final rolProvider = Provider.of<RolProvider>(context);
    final bool isFinans = rolProvider.isFinansalErisim;

    return Stack(
      children: [
        Scaffold(
          extendBodyBehindAppBar: true,
          backgroundColor:
              isDark ? const Color(0xFF0C1219) : const Color(0xFFF0F7FA),
          appBar: FloatingLiquidAppBar(
            title: 'İşçiler',
            showPrivacyButton: true,
            showTourButton: true,
            onTourPressed: () => _turBaslat(zorla: true),
            actions: [
              Builder(
                builder:
                    (btnCtx) => IconButton(
                      icon: const Icon(Icons.share_rounded),
                      tooltip: 'İşçi Listesini Paylaş',
                      onPressed:
                          () => _iscileriMetinOlarakPaylas(
                            btnCtx,
                            isFinans,
                            widget.teamId,
                          ),
                    ),
              ),
            ],
          ),
          body: GlassPageSurface(
            preferSoftLightBackground: true,
            child: StreamBuilder<List<SantiyeOzelEkibi>>(
              stream: servisi.getSantiyeOzelEkipleriStream(widget.teamId),
              builder: (context, ekiplerSnap) {
                final ozelEkipler =
                    ekiplerSnap.data ?? const <SantiyeOzelEkibi>[];

                return StreamBuilder<List<Isci>>(
                  stream: servisi.getIscilerStream(widget.teamId),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return ListView(
                        padding: EdgeInsets.fromLTRB(
                          16,
                          FloatingLiquidAppBar.topPadding(
                            context,
                            extra: 4 + widget.ustEkBosluk,
                          ),
                          16,
                          _shellDockBodyPadding,
                        ),
                        children: [
                          _buildSearchField(isDark),
                          const SizedBox(height: 16),
                          const ShimmerYukleniyor(
                            satirSayisi: 6,
                            shrinkWrap: true,
                          ),
                        ],
                      );
                    }

                    final gercekIsciler =
                        snapshot.hasData ? [...snapshot.data!] : <Isci>[];
                    gercekIsciler.sort(
                      (a, b) => _turkceMetinKarsilastir(a.ad, b.ad),
                    );

                    // Arama filtresi
                    final searchFiltreli =
                        gercekIsciler.where((i) {
                          if (_searchQuery.isEmpty) return true;
                          return _turkceKucukHarf(i.ad).contains(_searchQuery);
                        }).toList();

                    // Üye rolunde: sadece kendi bağlı işçisini göster
                    final filtrelenmisIsciler =
                        isFinans
                            ? searchFiltreli
                            : searchFiltreli
                                .where((i) => i.linkedUserId == user?.uid)
                                .toList();

                    return AnimatedBuilder(
                      animation: _demoAnimController,
                      builder: (context, child) {
                        final bool demoAktif =
                            _turAktif || _demoAnimController.value > 0.01;

                        return ListView(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            FloatingLiquidAppBar.topPadding(
                              context,
                              extra: 4 + widget.ustEkBosluk,
                            ),
                            16,
                            _shellDockBodyPadding,
                          ),
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12.0),
                              child: _buildSearchField(isDark),
                            ),

                            // Özel Taşeron Ekipleri (Hakediş & Puantaj Parantezi)
                            if (ozelEkipler.isNotEmpty &&
                                _searchQuery.isEmpty) ...[
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: 8.0,
                                  top: 2.0,
                                ),
                                child: Row(
                                  children: [
                                    const Icon(
                                      Icons.groups_rounded,
                                      size: 16,
                                      color: Color(0xFFD97706),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Taşeron Ekipler & Anlaşmalar',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color:
                                            isDark
                                                ? Colors.white70
                                                : const Color(0xFF102A43),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 1.5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(
                                          0xFFD97706,
                                        ).withValues(alpha: 0.15),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${ozelEkipler.length} Ekip',
                                        style: const TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFFD97706),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              for (final ekip in ozelEkipler)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 12.0),
                                  child:
                                      SantiyeEkipYardimcisi.buildOzelEkipKarti(
                                        context: context,
                                        teamId: widget.teamId,
                                        ekip: ekip,
                                        servisi: servisi,
                                        privacyHidden: !isFinans,
                                        isDark: isDark,
                                      ),
                                ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8.0,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.person_outline_rounded,
                                      size: 16,
                                      color: _themeContrastIcon,
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      'Tüm Personel & Çalışanlar',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w800,
                                        color:
                                            isDark
                                                ? Colors.white70
                                                : const Color(0xFF102A43),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            // Örnek / Demo Veriler (Tur esnasında animasyonla içeri akar, bitince süzülerek kaybolur)
                            if (demoAktif)
                              FadeTransition(
                                opacity: _demoFadeAnimation,
                                child: SlideTransition(
                                  position: _demoSlideAnimation,
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (
                                        int i = 0;
                                        i < _demoIsciler.length;
                                        i++
                                      )
                                        _buildIsciKarti(
                                          isci: _demoIsciler[i],
                                          isDark: isDark,
                                          isFinans: isFinans,
                                          servisi: servisi,
                                          tumIsciler: filtrelenmisIsciler,
                                          badgeKey:
                                              i == 0 ? _demoCardBadgeKey : null,
                                          moreKey:
                                              i == 0 ? _demoCardMoreKey : null,
                                          isDemo: true,
                                        ),
                                    ],
                                  ),
                                ),
                              ),

                            // Gerçek İşçi Listesi
                            for (final isci in filtrelenmisIsciler)
                              _buildIsciKarti(
                                isci: isci,
                                isDark: isDark,
                                isFinans: isFinans,
                                servisi: servisi,
                                tumIsciler: filtrelenmisIsciler,
                              ),

                            // Veri Yok Uyarısı (Sadece demo aktif değilken ve liste boşken gösterilir)
                            if (!demoAktif && filtrelenmisIsciler.isEmpty)
                              GlassEmptyState(
                                icon:
                                    isFinans
                                        ? Icons.badge_outlined
                                        : Icons.link_off_rounded,
                                title:
                                    isFinans
                                        ? "Kayıtlı Çalışan Bulunmuyor"
                                        : "Bağlı Çalışan Bulunamadı",
                                description:
                                    isFinans
                                        ? "Ekibinizdeki ustaları ve personeli ekleyerek puantaj ve hakediş takiplerini gerçekleştirebilirsiniz."
                                        : "Hesabınız henüz bir çalışan profili ile eşleştirilmemiş. Lütfen yöneticiniz ile iletişime geçiniz.",
                                actionLabel:
                                    isFinans ? "Yeni Çalışan Ekle" : null,
                                actionIcon:
                                    isFinans
                                        ? Icons.person_add_alt_1_rounded
                                        : null,
                                onAction:
                                    isFinans
                                        ? () =>
                                            _isciEkleVeyaDuzenleDialog(servisi)
                                        : null,
                              ),
                          ],
                        );
                      },
                    );
                  },
                );
              },
            ),
          ),
          floatingActionButton:
              isFinans
                  ? Padding(
                    padding: EdgeInsets.only(
                      bottom:
                          Navigator.of(context).canPop()
                              ? 24
                              : _shellDockFabPadding,
                    ),
                    child: FloatingActionButton.extended(
                      key: _fabKey,
                      heroTag: 'isci_fab',
                      onPressed: () => _isciEkleVeyaDuzenleDialog(servisi),
                      icon: const Icon(Icons.person_add),
                      label: const Text("İşçi Ekle"),
                      backgroundColor: _themePrimary,
                      foregroundColor: Colors.white,
                    ),
                  )
                  : null,
        ),
        if (_turAktif)
          InteractiveTourOverlay(
            steps: _buildTourSteps(),
            onFinish: _turBitir,
            onSkip: _turBitir,
          ),
      ],
    );
  }

  Widget _buildIsciKarti({
    required Isci isci,
    required bool isDark,
    required bool isFinans,
    required FirestoreServisi servisi,
    required List<Isci> tumIsciler,
    Key? badgeKey,
    Key? moreKey,
    bool isDemo = false,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppTheme.cardGradient(isDark),
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.cardBorder(isDark), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () {
                  if (isDemo) return;
                  Navigator.push(
                    context,
                    SayfaGecisi.olcekli(
                      sayfa: IsciDetayEkrani(isci: isci, teamId: widget.teamId),
                    ),
                  );
                },
                child: Row(
                  children: [
                    // Sol İkon Kutusu - Ad & Soyad Baş Harfleri Rozeti
                    Stack(
                      clipBehavior: Clip.none,
                      children: [
                        _buildGlassInitialsBadge(
                          key: badgeKey,
                          isDark: isDark,
                          adSoyad: isci.ad,
                          color: _themeContrastIcon,
                        ),
                        // Bağlı hesap işareti
                        if (isci.linkedUserId != null)
                          Positioned(
                            right: -4,
                            bottom: -4,
                            child: Container(
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                color: const Color(0xFF3B82F6),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color:
                                      isDark
                                          ? const Color(0xFF101317)
                                          : Colors.white,
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.link_rounded,
                                size: 10,
                                color: Colors.white,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(width: 16),

                    // Orta Bilgi Alanı
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  isci.ad,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                              ),
                              if (isci.isciTuru == 'Taşeron Ekip' ||
                                  isci.ad.startsWith('['))
                                Container(
                                  margin: const EdgeInsets.only(left: 6),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(
                                      0xFFD97706,
                                    ).withValues(alpha: 0.15),
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(
                                      color: const Color(
                                        0xFFD97706,
                                      ).withValues(alpha: 0.35),
                                    ),
                                  ),
                                  child: const Text(
                                    '👥 Ekip',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFD97706),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          if (isFinans)
                            Text(
                              '${isci.gunlukMaas.toStringAsFixed(2)} TL / Gün',
                              style: TextStyle(
                                fontWeight: FontWeight.w500,
                                color:
                                    isDark
                                        ? Colors.grey[400]
                                        : Colors.grey[700],
                              ),
                            )
                          else
                            Text(
                              'Yevmiye gizli',
                              style: TextStyle(
                                fontSize: 13,
                                color: Colors.grey[500],
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Sağ Aksiyonlar - Üç Nokta Menüsü (sadece yetkili kullanıcılar görür)
            if (isFinans)
              Theme(
                data: Theme.of(context).copyWith(
                  popupMenuTheme: PopupMenuThemeData(
                    color: isDark ? const Color(0xFF161B22) : Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(
                        color:
                            isDark
                                ? Colors.white.withValues(alpha: 0.12)
                                : const Color(0xFFE2E8F0),
                        width: 1,
                      ),
                    ),
                    elevation: 6,
                  ),
                ),
                child: PopupMenuButton<String>(
                  key: moreKey,
                  icon: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color:
                          isDark
                              ? Colors.white.withValues(alpha: 0.06)
                              : const Color(0xFFF1F5F9),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.more_vert_rounded,
                      size: 19,
                      color: isDark ? Colors.white70 : const Color(0xFF475569),
                    ),
                  ),
                  tooltip: 'İşlemler',
                  elevation: 6,
                  padding: EdgeInsets.zero,
                  splashRadius: 20,
                  position: PopupMenuPosition.under,
                  onSelected: (value) {
                    if (isDemo) return;
                    switch (value) {
                      case 'duzenle':
                        _isciEkleVeyaDuzenleDialog(servisi, mevcutIsci: isci);
                        break;
                      case 'bagla':
                        if (isci.linkedUserId != null) {
                          _baglantiKaldir(servisi, isci);
                        } else {
                          _hesapBaglaDialog(servisi, isci, tumIsciler);
                        }
                        break;
                      case 'sil':
                        _silmeOnayi(servisi, isci.id!, isci.ad);
                        break;
                    }
                  },
                  itemBuilder:
                      (context) => [
                        PopupMenuItem<String>(
                          value: 'duzenle',
                          height: 42,
                          child: Row(
                            children: [
                              Icon(
                                Icons.edit_rounded,
                                size: 18,
                                color: _themeContrastIcon,
                              ),
                              const SizedBox(width: 12),
                              Text(
                                'Düzenle',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem<String>(
                          value: 'bagla',
                          height: 42,
                          child: Row(
                            children: [
                              Icon(
                                isci.linkedUserId != null
                                    ? Icons.link_off_rounded
                                    : Icons.link_rounded,
                                size: 18,
                                color:
                                    isci.linkedUserId != null
                                        ? const Color(0xFFEF4444)
                                        : const Color(0xFF3B82F6),
                              ),
                              const SizedBox(width: 12),
                              Text(
                                isci.linkedUserId != null
                                    ? 'Bağlantıyı Kaldır'
                                    : 'Hesaba Bağla',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      isci.linkedUserId != null
                                          ? const Color(0xFFEF4444)
                                          : (isDark
                                              ? Colors.white
                                              : const Color(0xFF0F172A)),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const PopupMenuDivider(height: 1),
                        const PopupMenuItem<String>(
                          value: 'sil',
                          height: 42,
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: Colors.redAccent,
                              ),
                              SizedBox(width: 12),
                              Text(
                                'İşçiyi Sil',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.redAccent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                ),
              ),
            const SizedBox(width: 4),

            // Her zaman gösterilen ok işareti
            Icon(
              Icons.arrow_forward_ios,
              size: 14,
              color: Colors.grey.withValues(alpha: 0.5),
            ),
          ],
        ),
      ),
    );
  }

  String _adSoyadBasHarfleri(String adSoyad) {
    final trimli = adSoyad.trim();
    if (trimli.isEmpty) return '?';
    final parcalar =
        trimli.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parcalar.isEmpty) return '?';
    if (parcalar.length == 1) {
      return parcalar[0][0].toUpperCase();
    }
    final ilk = parcalar.first[0].toUpperCase();
    final son = parcalar.last[0].toUpperCase();
    return '$ilk$son';
  }

  Widget _buildGlassInitialsBadge({
    Key? key,
    required bool isDark,
    required String adSoyad,
    required Color color,
  }) {
    final harfler = _adSoyadBasHarfleri(adSoyad);
    return Container(
      key: key,
      width: 48,
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: isDark ? 0.28 : 0.20),
            (isDark ? const Color(0xFF171B20) : Colors.white).withValues(
              alpha: isDark ? 0.85 : 0.95,
            ),
          ],
        ),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.35 : 0.25),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isDark ? 0.15 : 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        harfler,
        style: TextStyle(
          fontSize: harfler.length > 1 ? 16 : 18,
          fontWeight: FontWeight.w800,
          color: isDark ? Colors.white : color,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

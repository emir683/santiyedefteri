import 'package:cloud_firestore/cloud_firestore.dart';
import 'tema_ayarlari.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import 'bildirim_servisi.dart';
import 'data_models.dart';
import 'data/turkiye_il_ilce.dart';
import 'firestore_servisi.dart';
import 'format_yardimcisi.dart';
import 'models/kullanici_saha_profili.dart';
import 'widgets/floating_liquid_app_bar.dart';
import 'widgets/glass_surface.dart';
import 'kufur_filtre_servisi.dart';
import 'pazar_foto_servisi.dart';
import 'kullanici_ilan_limit_servisi.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'services/saha_pdf_servisi.dart';
import 'tur_servisi.dart';
import 'widgets/interactive_tour/interactive_tour_model.dart';
import 'widgets/interactive_tour/interactive_tour_overlay.dart';
import 'widgets/mesleki_kimlik_kalkani.dart';
import 'widgets/saha_animasyonlu_ikonlar.dart';

class SantiyePazariEkrani extends StatefulWidget {
  final String teamId;
  final int baslangicSekmesi; // 0: İlanlar, 1: Profilim
  final int baslangicProfilAltSekmesi; // 0: İlanlarım, 1: Favorilerim, 2: Mesajlarım, 3: Portföy, 4: Referanslar, 5: Verdiklerim
  final bool gomuluMod;
  final VoidCallback? onEkibeAktarildi;

  const SantiyePazariEkrani({
    super.key,
    required this.teamId,
    this.baslangicSekmesi = 0,
    this.baslangicProfilAltSekmesi = 0,
    this.gomuluMod = false,
    this.onEkibeAktarildi,
  });

  @override
  State<SantiyePazariEkrani> createState() => _SantiyePazariEkraniState();
}

class _SantiyePazariEkraniState extends State<SantiyePazariEkrani>
    with SingleTickerProviderStateMixin {
  Color get _themePrimary => AppTheme.primary(context);
  Color get _themeAccent => AppTheme.accent(context);
  Color get _themeContrastIcon => AppTheme.contrastIcon(context);
  List<Color> get _themeGradient => AppTheme.gradient(context);

  late int _seciliSekme; // 0: İlanlar, 1: Profilim
  int _profilAltSekme = 0; // 0: İlanlarım, 1: Favorilerim, 2: Mesajlarım

  String _seciliKategori =
      'tumu'; // 'tumu' | 'is_ilani' | 'usta_ekip' | 'sirket_vitrini'
  String _seciliInsaatKategorisi =
      'tumu'; // 'kalip_demir', 'kalip', 'demir', 'duz_isci', 'siva', vb.
  String _seciliSehir = 'Tüm Türkiye';
  String _seciliSeviyeFiltre =
      'tumu'; // 'tumu' | 'ekip' | 'usta' | 'normal_isci' | 'operator'
  String _seciliUcretTipiFiltre =
      'tumu'; // 'tumu' | 'metrekare' | 'goturu' | 'gunluk'
  String _seciliProjeTipi =
      'tumu'; // 'tumu' | 'konut' | 'villa' | 'ticari' | 'fabrika' | 'altyapi' | 'tadilat'
  bool _siralaTarihYeniMi = true; // true: En Yeni, false: En Eski

  final TextEditingController _aramaCtrl = TextEditingController();
  String _aramaMetni = '';

  final Set<String> _bildirilenIlanIdleri = {};
  final Set<String> _bildirilenAnlasmaKeyleri = {};

  // Lokal favori önbelleği (anlık UI yanıtı için)
  final Set<String> _yerelFavoriler = {};

  // İnteraktif Tur Rehberi
  final GlobalKey _pazarSekmeKey = GlobalKey();
  final GlobalKey _pazarAramaKey = GlobalKey();
  final GlobalKey _demoIlanKey = GlobalKey();
  final GlobalKey _ilanVerFabKey = GlobalKey();
  bool _turAktif = false;
  bool _pazarDogrulandiMi = false;
  bool _turKontrolEdildi = false;
  late AnimationController _demoAnimController;
  late Animation<double> _demoFadeAnim;
  late Animation<Offset> _demoSlideAnim;

  @override
  void initState() {
    super.initState();
    _seciliSekme = widget.baslangicSekmesi.clamp(0, 1);
    _profilAltSekme = widget.baslangicProfilAltSekmesi.clamp(0, 5);
    _demoAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 420),
    );
    _demoFadeAnim = CurvedAnimation(
      parent: _demoAnimController,
      curve: Curves.easeOutCubic,
    );
    _demoSlideAnim = Tween<Offset>(
      begin: const Offset(0, -0.06),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(parent: _demoAnimController, curve: Curves.easeOutCubic),
    );
  }

  Future<void> _turKontrol() async {
    if (!_pazarDogrulandiMi) return;
    final gosterildi = await TurServisi.pazarTurGosterildiMi();
    if (!gosterildi && mounted && _pazarDogrulandiMi) {
      await Future.delayed(const Duration(milliseconds: 500));
      if (mounted && _pazarDogrulandiMi) _turBaslat();
    }
  }

  void _turBaslat({bool manuel = false}) {
    if (!_pazarDogrulandiMi) return;
    setState(() {
      _seciliSekme = 0;
      _turAktif = true;
    });
    _demoAnimController.forward(from: 0.0);
  }

  Future<void> _turBitir() async {
    await _demoAnimController.reverse();
    if (mounted) {
      setState(() => _turAktif = false);
      await TurServisi.pazarTurGosterildiOlarakIsaretle();
    }
  }

  List<TourStep> _buildTourSteps() {
    return [
      TourStep(
        id: 'pazar_giris',
        title: 'Şantiye Pazarı & Vitrin 🤝',
        description:
            'Müteahhitler ekip ve taşeron bulabilir, kalfa/ustalar iş ilanlarına teklif verebilir, firmalar ise referans vitrinlerini sergileyebilir.',
        icon: Icons.storefront_rounded,
      ),
      TourStep(
        id: 'pazar_sekmeler',
        title: 'Pazar İlanları & Profilim',
        description:
            'Pazar İlanları ile tüm aktif ilanları inceleyin; Profilim & İlanlarım sekmesinden mesajlarınızı, tekliflerinizi, portföyünüzü ve referanslarınızı yönetin.',
        icon: Icons.swap_horiz_rounded,
        targetKey: _pazarSekmeKey,
        targetBorderRadius: 18,
      ),
      TourStep(
        id: 'pazar_arama',
        title: 'Akıllı Arama & İlan Alarmı',
        description:
            'İş kolu, şehir veya anahtar kelimeyle arama yapın. Sağdaki zil ikonundan kriterlerinize uygun yeni ilanlarda anında bildirim alarmı kurabilirsiniz.',
        icon: Icons.search_rounded,
        targetKey: _pazarAramaKey,
        targetBorderRadius: 18,
      ),
      TourStep(
        id: 'pazar_demo_ilan',
        title: 'Örnek İlan, Teklif & Noter PDF',
        description:
            'Her ilanda işveren rolü, bütçe/ücret tipi, proje detayı, direkt teklif gönderme, anlaşma sonrası ekibe otomatik aktarım ve Noter Onaylı Sözleşme PDF oluşturma özellikleri yer alır.',
        icon: Icons.description_outlined,
        targetKey: _demoIlanKey,
        targetBorderRadius: 18,
      ),
      TourStep(
        id: 'pazar_ilan_ac',
        title: 'Hızlı İlan Yayınla',
        description:
            'Buraya dokunarak müteahhit iş ilanı, usta/ekip iş arayışı veya firma tanıtım vitrini ilanınızı birkaç adımda yayınlayın.',
        icon: Icons.add_business_rounded,
        targetKey: _ilanVerFabKey,
        targetBorderRadius: 28,
      ),
    ];
  }

  Widget _buildDemoIlanKarti(BuildContext context, bool isDark) {
    return FadeTransition(
      opacity: _demoFadeAnim,
      child: SlideTransition(
        position: _demoSlideAnim,
        child: Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: KeyedSubtree(
            key: _demoIlanKey,
            child: PanelGlassWidgets.buildCard(
              context: context,
              padding: const EdgeInsets.all(14),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF2DD4BF).withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: const Color(0xFF2DD4BF).withValues(alpha: 0.45),
                        ),
                      ),
                      child: const Text(
                        'DEMO İLAN ÖRNEĞİ',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF2DD4BF),
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Text(
                        'Noter Sözleşmesi PDF',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFF59E0B),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Kaba İnşaat Kalıp & Demir Ekibi Aranıyor',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF102A43),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'İstanbul / Başakşehir • Konut Projesi • 450.000 ₺ (Götürü)',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white70 : Colors.black54,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.verified_rounded,
                      size: 14,
                      color: const Color(0xFF22C55E),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      'Anlaşma sonrası ekibi tek tuşla şantiyeye aktar',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(covariant SantiyePazariEkrani oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.baslangicSekmesi != widget.baslangicSekmesi) {
      setState(() {
        _seciliSekme = widget.baslangicSekmesi.clamp(0, 1);
      });
    }
    if (oldWidget.baslangicProfilAltSekmesi != widget.baslangicProfilAltSekmesi) {
      setState(() {
        _profilAltSekme = widget.baslangicProfilAltSekmesi.clamp(0, 5);
      });
    }
  }

  @override
  void dispose() {
    _demoAnimController.dispose();
    _aramaCtrl.dispose();
    super.dispose();
  }

  int get _aktifFiltreSayisi {
    int sayac = 0;
    if (_seciliKategori != 'tumu') sayac++;
    if (_seciliInsaatKategorisi != 'tumu') sayac++;
    if (_seciliSehir != 'Tüm Türkiye') sayac++;
    if (_seciliSeviyeFiltre != 'tumu') sayac++;
    if (_seciliUcretTipiFiltre != 'tumu') sayac++;
    if (_seciliProjeTipi != 'tumu') sayac++;
    return sayac;
  }

  Future<void> _telefonAra(String telefon) async {
    final clean = telefon.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    final uri = Uri.parse('tel:$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _whatsappMesajGonder(String telefon, String baslik) async {
    var clean = telefon.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.startsWith('0')) clean = '9$clean';
    if (!clean.startsWith('90') && clean.length == 10) clean = '90$clean';
    if (clean.isEmpty) return;
    final msg = Uri.encodeComponent(
      'Merhaba, Şantiye Puantaj Defteri uygulamasındaki "$baslik" ilanınız için iletişime geçiyorum.',
    );
    final uri = Uri.parse('https://wa.me/$clean?text=$msg');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _webSitesiAc(String url) async {
    if (url.trim().isEmpty) return;
    var clean = url.trim();
    if (!clean.startsWith('http://') && !clean.startsWith('https://')) {
      clean = 'https://$clean';
    }
    final uri = Uri.tryParse(clean);
    if (uri != null && await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _fotografBuyutDialog(BuildContext context, String imageUrl) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(16),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: PazarGorselYardimcisi.buildGorsel(
                  imageUrl,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: CircleAvatar(
                backgroundColor: Colors.black54,
                child: IconButton(
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<SantiyePazarIlani> _ornekBaslangicIlanlari() {
    final now = DateTime.now();
    return [
      SantiyePazarIlani(
        id: 'seed_ilan_1',
        olusturanUid: 'seed_muteahhit_1',
        olusturanAd: 'Kuzey Yapı & Taahhüt A.Ş.',
        kullaniciTipi: KullaniciRolu.muteahhit,
        ilanKategorisi: 'is_ilani',
        kategoriKodu: 'siva',
        projeTipi: 'konut',
        sgkDurumu: 'taseron_sozlesmesi',
        arananSeviye: 'ekip',
        ucretTipi: 'metrekare',
        ucretTutari: 420,
        tahminiMetrajVeyaGun: '4.500 m²',
        ekipKisiSayisi: 8,
        konaklamaVarMi: true,
        yemekVarMi: true,
        ulasimServisVarMi: true,
        isgKkdSaglanacakMi: true,
        fazlaMesaiVarMi: true,
        aletEkipmanDurumu: 'santiyeden',
        odemePeriyodu: 'haftalik',
        avansImkaniVarMi: true,
        baslamaTarihiTipi: 'hemen',
        baslik: '48 Dairelik Projeye Metrekare Usulü Sıvacı Ekibi Aranıyor',
        brans: 'Sıva (Kara & Alçı)',
        seviye: 'Taşeron / Ekip Başı',
        sehir: 'İstanbul',
        ilce: 'Başakşehir',
        sirketAdi: 'Kuzey Yapı & Taahhüt A.Ş.',
        kapasiteVeyaUcret: '420 ₺/m²',
        webSitesi: 'https://kuzeyyapi.com.tr',
        fotograflar: const [
          'https://images.unsplash.com/photo-1541888946425-d0fbb18615f8?w=800',
          'https://images.unsplash.com/photo-1504307651254-35680f356dfd?w=800',
          'https://images.unsplash.com/photo-1581094794329-c8112a89af12?w=800',
        ],
        aciklama:
            '4.500 m² alçı ve kara sıva işi için donanımlı ekip aranıyor. Noter onaylı taşeron sözleşmesi yapılır. Şantiyede koğuş, 3 öğün sıcak yemek ve haftalık düzenli hakediş mevcuttur.',
        telefon: '0532 000 00 00',
        tarih: now.subtract(const Duration(hours: 2)),
        acilMi: true,
        goruntulenmeSayisi: 142,
        favoriSayisi: 19,
        ilanVerenHarfRolu: 'muteahhit_proje',
        bagliSantiyeAdi: 'Başakşehir Kuzey Park Konutları',
        isSuresi: '45 İş Günü',
        yapiDetayi: '2 Blok 12 Kat • 48 Daire',
        odemeYontemi: 'hakedis_fatura',
        sozlesmeTipi: 'noter_onayli',
        faturaGerekliMi: true,
        teminatKesintisiVarMi: true,
      ),
      SantiyePazarIlani(
        id: 'seed_ilan_2',
        olusturanUid: 'seed_kalfa_1',
        olusturanAd: 'Kalfa Hasan Çelik (Kalıp & Demir Ekibi)',
        kullaniciTipi: KullaniciRolu.taseronKalfa,
        ilanKategorisi: 'is_ilani',
        kategoriKodu: 'kalip',
        projeTipi: 'konut',
        sgkDurumu: 'sgk_yapilacak',
        arananSeviye: 'usta',
        ucretTipi: 'gunluk',
        ucretTutari: 2600,
        tahminiMetrajVeyaGun: '4 Ay Süreli Şantiye',
        ekipKisiSayisi: 3,
        konaklamaVarMi: true,
        yemekVarMi: true,
        ulasimServisVarMi: true,
        isgKkdSaglanacakMi: true,
        fazlaMesaiVarMi: true,
        odemePeriyodu: 'haftalik',
        avansImkaniVarMi: true,
        deneyimYili: '3-5 Yıl',
        baslamaTarihiTipi: 'hemen',
        baslik: 'Çankaya Şantiyemizdeki Kalıp Ekibimize 3 Usta Aranıyor',
        brans: 'Sadece Kalıp (Ahşap & Çelik)',
        seviye: 'Kıdemli Usta / Kalfa',
        sehir: 'Ankara',
        ilce: 'Çankaya',
        sirketAdi: 'Çelik Kaba Yapı Ekibi',
        kapasiteVeyaUcret: '2.600 ₺/Gün',
        fotograflar: const [
          'https://images.unsplash.com/photo-1503387762-592deb58ef4e?w=800',
          'https://images.unsplash.com/photo-1590381105924-c72589b9ef3f?w=800',
        ],
        aciklama:
            'Devam eden 120 dairelik şantiyemizde mevcut 9 kişilik kalıp ekibimize hemen işbaşı yapacak 3 usta arıyoruz. Haftalık net ödeme + Cuma günleri avans verilir.',
        telefon: '0533 111 22 33',
        tarih: now.subtract(const Duration(hours: 5)),
        acilMi: true,
        goruntulenmeSayisi: 118,
        favoriSayisi: 14,
        ilanVerenHarfRolu: 'kalfa_ekip',
        bagliSantiyeAdi: 'Çankaya Vadi Konakları',
        isSuresi: '120 Gün',
        mesaiPolitikasi: 'Mesai Saati %50 Zamlı • Pazar Çift Yevmiye',
        sozlesmeTipi: 'santiye_protokolu',
      ),
      SantiyePazarIlani(
        id: 'seed_ilan_3',
        olusturanUid: 'seed_muteahhit_3',
        olusturanAd: 'Ege Taahhüt Mühendislik',
        kullaniciTipi: KullaniciRolu.muteahhit,
        ilanKategorisi: 'is_ilani',
        kategoriKodu: 'kalip',
        projeTipi: 'konut',
        sgkDurumu: 'taseron_sozlesmesi',
        arananSeviye: 'ekip',
        ucretTipi: 'metrekare',
        ucretTutari: 390,
        tahminiMetrajVeyaGun: '6.000 m²',
        ekipKisiSayisi: 10,
        konaklamaVarMi: true,
        yemekVarMi: true,
        ulasimServisVarMi: false,
        isgKkdSaglanacakMi: true,
        aletEkipmanDurumu: 'santiyeden',
        odemePeriyodu: 'onbes_gunluk',
        avansImkaniVarMi: true,
        baslik: 'Toplu Konut Projesine Sadece Kalıp Ekibi Aranıyor',
        brans: 'Sadece Kalıp (Ahşap & Çelik)',
        seviye: 'Taşeron Ekip',
        sehir: 'İzmir',
        ilce: 'Bornova',
        sirketAdi: 'Ege Taahhüt Mühendislik',
        kapasiteVeyaUcret: '390 ₺/m²',
        webSitesi: 'https://egetaahhut.com.tr',
        fotograflar: const [
          'https://images.unsplash.com/photo-1513694203232-719a280e022f?w=800',
          'https://images.unsplash.com/photo-1486406146926-c627a92ad1ab?w=800',
          'https://images.unsplash.com/photo-1541971875076-8f970d573be6?w=800',
        ],
        aciklama:
            'Perde ve döşeme kalıbı çakacak, projesine uygun çalışacak 8-12 kişilik sadece kalıpçı ekibi aranıyor. Malzeme ve vinç şantiyeden.',
        telefon: '0535 444 55 66',
        tarih: now.subtract(const Duration(hours: 8)),
        acilMi: true,
        goruntulenmeSayisi: 215,
        favoriSayisi: 27,
        ilanVerenHarfRolu: 'muteahhit_proje',
        bagliSantiyeAdi: 'Bornova Panorama Evleri',
        isSuresi: '60 İş Günü',
        yapiDetayi: '3 Blok 8 Kat • Tünel & Konvansiyonel Kalıp',
        sozlesmeTipi: 'noter_onayli',
      ),
      SantiyePazarIlani(
        id: 'seed_ilan_4',
        olusturanUid: 'seed_muteahhit_4',
        olusturanAd: 'Başkent Endüstriyel Yapı',
        kullaniciTipi: KullaniciRolu.muteahhit,
        ilanKategorisi: 'is_ilani',
        kategoriKodu: 'demir',
        projeTipi: 'fabrika',
        sgkDurumu: 'sgk_yapilacak',
        arananSeviye: 'ekip',
        ucretTipi: 'ton',
        ucretTutari: 3200,
        tahminiMetrajVeyaGun: '240 Ton Demir',
        ekipKisiSayisi: 6,
        konaklamaVarMi: true,
        yemekVarMi: true,
        odemePeriyodu: 'haftalik',
        baslik: 'Fabrika Radye Temel & Kolon Donatısı İçin Sadece Demir Ekibi',
        brans: 'Sadece Demir Bağlama',
        seviye: 'Demirci Ekibi',
        sehir: 'Kocaeli',
        ilce: 'Gebze',
        sirketAdi: 'Başkent Endüstriyel Yapı',
        kapasiteVeyaUcret: '3.200 ₺/Ton',
        webSitesi: 'https://baskentyapi.com',
        fotograflar: const [
          'https://images.unsplash.com/photo-1578575437130-527eed3abbec?w=800',
          'https://images.unsplash.com/photo-1589939705384-5185137a7f0f?w=800',
        ],
        aciklama:
            '240 ton donatı demiri büküm ve bağlama işi için sadece demir ustalarından oluşan MYK belgeli ekip arıyoruz.',
        telefon: '0536 777 88 99',
        tarih: now.subtract(const Duration(hours: 12)),
        acilMi: true,
        goruntulenmeSayisi: 174,
        favoriSayisi: 22,
        ilanVerenHarfRolu: 'muteahhit_proje',
        bagliSantiyeAdi: 'Gebze OSB Lojistik Fabrikası',
        isSuresi: '30 İş Günü',
        yapiDetayi: 'Endüstriyel Fabrika Radye Temel & Prefabrik Soket',
        sozlesmeTipi: 'resmi_taseron',
      ),
      SantiyePazarIlani(
        id: 'seed_ilan_5',
        olusturanUid: 'seed_ekip_1',
        olusturanAd: 'Usta Mehmet Demir & Ekibi',
        kullaniciTipi: KullaniciRolu.taseronKalfa,
        ilanKategorisi: 'usta_ekip',
        kategoriKodu: 'kalip_demir',
        arananSeviye: 'ekip',
        ucretTipi: 'metrekare',
        ucretTutari: 440,
        tahminiMetrajVeyaGun: 'Aylık 3.500 m² Kapasite',
        ekipKisiSayisi: 7,
        konaklamaVarMi: true,
        yemekVarMi: false,
        aletEkipmanDurumu: 'ustadan',
        deneyimYili: '10+ Yıl Başusta',
        belgeGerekliMi: true,
        baslik: '7 Kişilik MYK Belgeli Kalıp & Demir Ekibi (Hemen Boşta)',
        brans: 'Kalıp & Demir (Birlikte)',
        seviye: 'Ekip Başı',
        sehir: 'Bursa',
        ilce: 'Nilüfer',
        sirketAdi: 'Demir Kaba Yapı Ekibi',
        kapasiteVeyaUcret: '440 ₺/m²',
        webSitesi: 'https://mehmetustaekibi.com',
        fotograflar: const [
          'https://images.unsplash.com/photo-1508873696983-2df5293cb32f?w=800',
          'https://images.unsplash.com/photo-1541888946425-d0fbb18615f8?w=800',
          'https://images.unsplash.com/photo-1517581177682-a085bb7ffb15?w=800',
        ],
        aciklama:
            'Kendi el aletlerimiz, vibratör ve lazer hizalamamızla anahtar teslim kaba yapı kalıp ve demir işi alıyoruz. Noter sözleşmeli projelere şehir dışına gelebiliriz.',
        telefon: '0544 222 33 44',
        tarih: now.subtract(const Duration(days: 1)),
        acilMi: true,
        goruntulenmeSayisi: 310,
        favoriSayisi: 45,
        ilanVerenHarfRolu: 'bireysel_usta',
        ekipKadroDetayi: '1 Ekip Başı Kalfa, 4 Kalıp Ustası, 2 Demir Ustası',
        musaitlikDurumu: 'hemen_bosta',
        sehirDisinaGiderMi: true,
        ekipmanListesi: const [
          'Lazer Hizalama & Nivo',
          'Hilti & Kırıcı Delici Seti',
          'Kendi El Aletleri Tam',
          'Kendi Aracı / Kamyoneti Var',
        ],
        sertifikalar: const [
          'MYK Mesleki Yeterlilik Belgesi',
          'İSG Yüksekte Çalışma Belgesi',
          'SGK Girişine Uygun',
        ],
      ),
      SantiyePazarIlani(
        id: 'seed_ilan_6',
        olusturanUid: 'seed_sirket_1',
        olusturanAd: 'Kuzey İskele & Kalıp Sistemleri A.Ş.',
        kullaniciTipi: KullaniciRolu.muteahhit,
        ilanKategorisi: 'sirket_vitrini',
        kategoriKodu: 'iskele',
        arananSeviye: 'ekip',
        ucretTipi: 'metrekare',
        ucretTutari: 45,
        tahminiMetrajVeyaGun: '20.000 m² Stok',
        ekipKisiSayisi: 15,
        konaklamaVarMi: false,
        yemekVarMi: false,
        sirketAdi: 'Kuzey İskele & Kalıp A.Ş.',
        kapasiteVeyaUcret: '20.000 m² Flanşlı İskele',
        webSitesi: 'https://kuzeyiskele.com',
        fotograflar: const [
          'https://images.unsplash.com/photo-1525909002-1b05e0c869d8?w=800',
          'https://images.unsplash.com/photo-1565008447742-97f6f38c985c?w=800',
          'https://images.unsplash.com/photo-1541971875076-8f970d573be6?w=800',
        ],
        baslik: 'Kiralık Güvenlikli Dış Cephe İskelesi & Kurulum Ekibi',
        brans: 'İskele Kurulum & Söküm',
        seviye: 'Kurumsal Şirket',
        sehir: 'İstanbul',
        ilce: 'Tuzla',
        aciklama:
            'TSE belgeli flanşlı güvenlikli iskele kiralama ve profesyonel sertifikalı montaj-söküm ekiplerimizle Türkiye geneli hizmet vermekteyiz.',
        telefon: '0216 444 00 11',
        tarih: now.subtract(const Duration(days: 2)),
        acilMi: false,
        goruntulenmeSayisi: 420,
        favoriSayisi: 61,
        ilanVerenHarfRolu: 'reklam_firma',
        firmaTuru: 'iskele_kalip_kiralama',
        hizmetBolgesi: 'Tüm Türkiye',
        kurumsalFaturaVarMi: true,
        kampanyaBilgisi:
            '5.000 m² üzeri 3 aylık kiralamalarda nakliye ücretsiz + %10 iskonto',
        fiyatListesiOzeti:
            'Flanşlı Güvenlikli İskele Kira: 45 ₺/m²/Ay • Kurulum+Söküm: 95 ₺/m²',
      ),
    ];
  }

  List<KullaniciIsGecmisi> _ornekKullaniciIsGecmisi(String uid) {
    return [
      KullaniciIsGecmisi(
        id: 'mock_work_1',
        kullaniciUid: uid,
        projeAdi: 'Avrupa Konutları Başakşehir Etabı',
        isVerenVeyaSirket: 'Kuzey Yatırım & İnşaat',
        rolVeyaKapsam: 'Kaba Yapı & Kalıp-Demir Taşeronluğu',
        sehir: 'İstanbul',
        tamamlanmaYili: '2024',
        metrajVeyaBuyukluk: '38.000 m²',
        aciklama:
            'Proje süresinden 20 gün önce sıfır iş kazası ile teslim edilmiştir.',
        tarih: DateTime.now().subtract(const Duration(days: 120)),
      ),
      KullaniciIsGecmisi(
        id: 'mock_work_2',
        kullaniciUid: uid,
        projeAdi: 'Çankaya İş Merkezi & Rezidans',
        isVerenVeyaSirket: 'Anadolu Proje Geliştirme',
        rolVeyaKapsam: 'Tüm Şantiye İnce & Kaba İşçilikleri',
        sehir: 'Ankara',
        tamamlanmaYili: '2023',
        metrajVeyaBuyukluk: '16.500 m²',
        aciklama:
            'Radye temel, perde beton ve kat döşemeleri projeye tam uygun teslim edildi.',
        tarih: DateTime.now().subtract(const Duration(days: 300)),
      ),
    ];
  }

  List<KullaniciReferansi> _ornekKullaniciReferanslari(String uid) {
    return [
      KullaniciReferansi(
        id: 'mock_ref_1',
        hedefUid: uid,
        hedefAd: 'Yüklenici Firma / Ekip',
        referansVerenUid: 'ref_user_1',
        referansVerenAd: 'İnş. Müh. Serdar Aksoy',
        referansVerenSirket: 'Aksoy Proje & Mühendislik',
        referansVerenUnvan: 'Proje Müdürü',
        referansVerenTelefon: '0533 555 12 34',
        projeAdi: 'Başakşehir 120 Dairelik Toplu Konut',
        yorum:
            'İş disiplinleri ve hızları fevkalade. Proje metrajlarına ve ISG kurallarına harfiyen riayet ettiler. Yeni projelerimizde de kesinlikle ilk tercihimiz.',
        puan: 5.0,
        tarih: DateTime.now().subtract(const Duration(days: 45)),
      ),
      KullaniciReferansi(
        id: 'mock_ref_2',
        hedefUid: uid,
        hedefAd: 'Yüklenici Firma / Ekip',
        referansVerenUid: 'ref_user_2',
        referansVerenAd: 'Hakan Yılmaz',
        referansVerenSirket: 'Yılmazlar Taahhüt Ltd.',
        referansVerenUnvan: 'Şantiye Şefi',
        referansVerenTelefon: '0532 999 88 77',
        projeAdi: 'Nilüfer Plaza & Ticaret Merkezi',
        yorum:
            'Metraj teslimlerinde hiçbir fire veya gecikme yaşamadık. Ekip uyumu ve iş kalitesi çok başarılı.',
        puan: 4.9,
        tarih: DateTime.now().subtract(const Duration(days: 90)),
      ),
    ];
  }

  /// Arama Modalı (Overflow-free)
  Future<void> _aramaModalAc(BuildContext context) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            16,
            16,
            MediaQuery.viewInsetsOf(ctx).bottom + 20,
          ),
          child: PanelGlassWidgets.buildModalSheet(
            context: ctx,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    PanelGlassWidgets.buildIconBadge(
                      context: ctx,
                      icon: Icons.search_rounded,
                      accentColor: _themeContrastIcon,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'İlanlarda Ara',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color:
                              isDark ? Colors.white : const Color(0xFF102A43),
                        ),
                      ),
                    ),
                    if (_aramaMetni.isNotEmpty)
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _aramaCtrl.clear();
                            _aramaMetni = '';
                          });
                          Navigator.pop(ctx);
                        },
                        child: Text('Temizle'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                PanelGlassWidgets.buildInset(
                  context: ctx,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  child: TextField(
                    controller: _aramaCtrl,
                    autofocus: true,
                    onChanged: (v) => setState(() => _aramaMetni = v),
                    decoration: InputDecoration(
                      hintText:
                          'Sadece kalıp, düz işçi, sıvacı, demir, m² veya il...',
                      border: InputBorder.none,
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: _themeContrastIcon,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _themePrimary,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: Text(
                    'Sonuçları Göster',
                    style: TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Filtreler Modalı (Overflow-free)
  Future<void> _filtreModalAc(BuildContext context) async {
    final ilAdlari = [
      'Tüm Türkiye',
      ...TurkiyeIlIlce.iller.map((e) => e['il'] as String),
    ];

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.88,
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: PanelGlassWidgets.buildModalSheet(
                context: context,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          PanelGlassWidgets.buildIconBadge(
                            context: context,
                            icon: Icons.tune_rounded,
                            accentColor: _themeContrastIcon,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Pazar Filtreleri',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color:
                                    isDark
                                        ? Colors.white
                                        : const Color(0xFF102A43),
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              setModalState(() {
                                _seciliKategori = 'tumu';
                                _seciliInsaatKategorisi = 'tumu';
                                _seciliSehir = 'Tüm Türkiye';
                                _seciliSeviyeFiltre = 'tumu';
                                _seciliUcretTipiFiltre = 'tumu';
                                _seciliProjeTipi = 'tumu';
                              });
                              setState(() {});
                            },
                            child: Text('Sıfırla'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // İlan Türü
                      Text(
                        'İlan Türü (Kimden)',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _themeContrastIcon,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildFilterChoiceChip(
                            label: 'Tümü',
                            selected: _seciliKategori == 'tumu',
                            onTap: () {
                              setModalState(() => _seciliKategori = 'tumu');
                              setState(() {});
                            },
                          ),
                          _buildFilterChoiceChip(
                            label: 'İş İlanları (İş Veren)',
                            selected: _seciliKategori == 'is_ilani',
                            onTap: () {
                              setModalState(() => _seciliKategori = 'is_ilani');
                              setState(() {});
                            },
                          ),
                          _buildFilterChoiceChip(
                            label: 'Ustalar & Ekipler (İş Arayan)',
                            selected: _seciliKategori == 'usta_ekip',
                            onTap: () {
                              setModalState(
                                () => _seciliKategori = 'usta_ekip',
                              );
                              setState(() {});
                            },
                          ),
                          _buildFilterChoiceChip(
                            label: 'Şirketler & Ekipman',
                            selected: _seciliKategori == 'sirket_vitrini',
                            onTap: () {
                              setModalState(
                                () => _seciliKategori = 'sirket_vitrini',
                              );
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // İnşaat İş Kolları & Branş Kategorileri
                      Text(
                        'İnşaat Kategorisi / İş Kolu',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _themeContrastIcon,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildFilterChoiceChip(
                            label: 'Tüm Kategoriler',
                            selected: _seciliInsaatKategorisi == 'tumu',
                            onTap: () {
                              setModalState(
                                () => _seciliInsaatKategorisi = 'tumu',
                              );
                              setState(() {});
                            },
                          ),
                          ...InsaatKategorileri.tumu.map(
                            (kat) => _buildFilterChoiceChip(
                              label: kat['baslik'] as String,
                              selected: _seciliInsaatKategorisi == kat['id'],
                              onTap: () {
                                setModalState(
                                  () =>
                                      _seciliInsaatKategorisi =
                                          kat['id'] as String,
                                );
                                setState(() {});
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Proje Tipi
                      Text(
                        'Proje Tipi',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _themeContrastIcon,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildFilterChoiceChip(
                            label: 'Tüm Projeler',
                            selected: _seciliProjeTipi == 'tumu',
                            onTap: () {
                              setModalState(() => _seciliProjeTipi = 'tumu');
                              setState(() {});
                            },
                          ),
                          _buildFilterChoiceChip(
                            label: 'Konut / Toplu Konut',
                            selected: _seciliProjeTipi == 'konut',
                            onTap: () {
                              setModalState(() => _seciliProjeTipi = 'konut');
                              setState(() {});
                            },
                          ),
                          _buildFilterChoiceChip(
                            label: 'Villa / Müstakil',
                            selected: _seciliProjeTipi == 'villa',
                            onTap: () {
                              setModalState(() => _seciliProjeTipi = 'villa');
                              setState(() {});
                            },
                          ),
                          _buildFilterChoiceChip(
                            label: 'Ticari / AVM / Plaza',
                            selected: _seciliProjeTipi == 'ticari',
                            onTap: () {
                              setModalState(() => _seciliProjeTipi = 'ticari');
                              setState(() {});
                            },
                          ),
                          _buildFilterChoiceChip(
                            label: 'Fabrika / Sanayi',
                            selected: _seciliProjeTipi == 'fabrika',
                            onTap: () {
                              setModalState(() => _seciliProjeTipi = 'fabrika');
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Şehir
                      Text(
                        'Şehir / İl',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _themeContrastIcon,
                        ),
                      ),
                      const SizedBox(height: 6),
                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _seciliSehir,
                            isExpanded: true,
                            items:
                                ilAdlari
                                    .map(
                                      (il) => DropdownMenuItem(
                                        value: il,
                                        child: Text(
                                          il,
                                          style: TextStyle(
                                            fontSize: 13,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() => _seciliSehir = v);
                                setState(() {});
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Ücret Tipi
                      Text(
                        'Ücretlendirme Tipi',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _themeContrastIcon,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          _buildFilterChoiceChip(
                            label: 'Tüm Ücretler',
                            selected: _seciliUcretTipiFiltre == 'tumu',
                            onTap: () {
                              setModalState(
                                () => _seciliUcretTipiFiltre = 'tumu',
                              );
                              setState(() {});
                            },
                          ),
                          _buildFilterChoiceChip(
                            label: 'm² Hesabı (₺/m²)',
                            selected: _seciliUcretTipiFiltre == 'metrekare',
                            onTap: () {
                              setModalState(
                                () => _seciliUcretTipiFiltre = 'metrekare',
                              );
                              setState(() {});
                            },
                          ),
                          _buildFilterChoiceChip(
                            label: 'Götürü (Paket ₺)',
                            selected: _seciliUcretTipiFiltre == 'goturu',
                            onTap: () {
                              setModalState(
                                () => _seciliUcretTipiFiltre = 'goturu',
                              );
                              setState(() {});
                            },
                          ),
                          _buildFilterChoiceChip(
                            label: 'Günlük Ücret (₺/Gün)',
                            selected: _seciliUcretTipiFiltre == 'gunluk',
                            onTap: () {
                              setModalState(
                                () => _seciliUcretTipiFiltre = 'gunluk',
                              );
                              setState(() {});
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),

                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _themePrimary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          'Filtreleri Uygula',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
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

  Widget _buildFilterChoiceChip({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    IconData? icon,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color:
              selected
                  ? _themePrimary.withValues(alpha: 0.18)
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                selected
                    ? _themeContrastIcon
                    : Colors.white.withValues(alpha: 0.08),
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(
                icon,
                size: 14,
                color:
                    selected
                        ? _themeContrastIcon
                        : (isDark ? Colors.white70 : Colors.black87),
              ),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color:
                    selected
                        ? _themeContrastIcon
                        : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// İlan Detay Modalı (Görüntülenme Sayacı ve Favorileme Entegre)
  Future<void> _ilanDetayModalAc({
    required BuildContext context,
    required FirestoreServisi servisi,
    required SantiyePazarIlani ilan,
    required String benimUid,
    required String benimAd,
    required String benimTelefon,
    required List<PazarAnlasmaTeklifi> anlasmalar,
    required bool favorideMi,
    required Function(bool yeniDurum) onFavoriToggle,
    KullaniciSahaProfili? benimProfil,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final benimIlanim = ilan.olusturanUid == benimUid;

    // Görüntülenme sayısını arka planda artır
    servisi.pazarIlaniGoruntulenmeArtir(ilan.id, ilan.olusturanUid);

    final mevcutAnlasma = anlasmalar.cast<PazarAnlasmaTeklifi?>().firstWhere(
      (a) =>
          a != null &&
          (a.ilanId == ilan.id ||
              (a.aliciUid == ilan.olusturanUid && a.gonderenUid == benimUid)),
      orElse: () => null,
    );

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.9,
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: PanelGlassWidgets.buildModalSheet(
                context: ctx,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Üst Başlık, Favori ve Kapat Butonları (Overflow-free)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              ilan.baslik,
                              style: TextStyle(
                                fontSize: 16.5,
                                fontWeight: FontWeight.w800,
                                color:
                                    isDark
                                        ? Colors.white
                                        : const Color(0xFF102A43),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          // Favori Butonu
                          IconButton(
                            icon: Icon(
                              favorideMi
                                  ? Icons.favorite_rounded
                                  : Icons.favorite_border_rounded,
                              color:
                                  favorideMi ? Colors.redAccent : Colors.grey,
                            ),
                            tooltip:
                                favorideMi
                                    ? 'Favorilerden Çıkar'
                                    : 'Favorilere Ekle',
                            onPressed: () {
                              final yeni = !favorideMi;
                              setModalState(() => favorideMi = yeni);
                              onFavoriToggle(yeni);
                            },
                          ),
                          if (!benimIlanim)
                            PopupMenuButton<String>(
                              icon: const Icon(Icons.more_vert_rounded, size: 20),
                              tooltip: 'Diğer İşlemler',
                              onSelected: (val) {
                                if (val == 'sikayet') {
                                  _ilanSikayetModalAc(
                                    context: context,
                                    servisi: servisi,
                                    ilan: ilan,
                                    benimUid: benimUid,
                                    benimAd: benimAd,
                                  );
                                } else if (val == 'engelle') {
                                  _kullaniciEngelleOnayDialog(
                                    context: context,
                                    servisi: servisi,
                                    hedefUid: ilan.olusturanUid,
                                    hedefAd: ilan.olusturanAd,
                                  );
                                }
                              },
                              itemBuilder: (pCtx) => [
                                const PopupMenuItem(
                                  value: 'sikayet',
                                  child: Row(
                                    children: [
                                      Icon(Icons.flag_outlined, color: Colors.redAccent, size: 20),
                                      SizedBox(width: 8),
                                      Text('İlanı Şikayet Et / Bildir', style: TextStyle(fontSize: 13, color: Colors.redAccent)),
                                    ],
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'engelle',
                                  child: Row(
                                    children: [
                                      Icon(Icons.block_rounded, color: Colors.orangeAccent, size: 20),
                                      SizedBox(width: 8),
                                      Text('Kullanıcıyı Engelle', style: TextStyle(fontSize: 13)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),

                      // İLAN SAHİBİNE ÖZEL SÜRE BİLGİSİ (Sadece ilanı koyan kişi görebilir)
                      if (ilan.olusturanUid == benimUid) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: ilan.suresiDolduMu
                                ? Colors.red.withValues(alpha: 0.12)
                                : const Color(0xFF10B981).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: ilan.suresiDolduMu
                                  ? Colors.red.withValues(alpha: 0.4)
                                  : const Color(0xFF10B981).withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                ilan.suresiDolduMu
                                    ? Icons.timer_off_rounded
                                    : Icons.hourglass_top_rounded,
                                size: 16,
                                color: ilan.suresiDolduMu
                                    ? Colors.red
                                    : const Color(0xFF10B981),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  ilan.suresiDolduMu
                                      ? 'Bu ilanın yayın süresi doldu (Pazarda gizlendi).'
                                      : 'Kalan İlan Süreniz: ${ilan.kalanSureMetni} (Sadece siz görebilirsiniz)',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: ilan.suresiDolduMu
                                        ? Colors.red
                                        : const Color(0xFF10B981),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],

                      if (ilan.oneCikarildiMi) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: Colors.amber.shade700.withValues(alpha: 0.4),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.star_rounded,
                                size: 16,
                                color: Colors.amber.shade800,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Bu ilan vitrinde Öne Çıkarılmıştır',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.amber.shade900,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],

                      // GÖRÜNTÜLENME & FAVORİ SAYACI ŞERİDİ
                      PanelGlassWidgets.buildInset(
                        context: ctx,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.remove_red_eye_rounded,
                              size: 16,
                              color: _themeContrastIcon,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${ilan.goruntulenmeSayisi + 1} kişi gördü',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color:
                                    isDark
                                        ? Colors.white70
                                        : const Color(0xFF102A43),
                              ),
                            ),
                            const Spacer(),
                            Icon(
                              Icons.favorite_rounded,
                              size: 16,
                              color: Colors.redAccent,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '${ilan.favoriSayisi + (favorideMi ? 1 : 0)} favori',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color:
                                    isDark
                                        ? Colors.white70
                                        : const Color(0xFF102A43),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      // İLAN FOTOĞRAFLARI (Varsa Yatay Galeri)
                      if (ilan.fotograflar.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        SizedBox(
                          height: 130,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: ilan.fotograflar.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (ctx, i) {
                              final url = ilan.fotograflar[i];
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => _fotografBuyutDialog(context, url),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Stack(
                                    children: [
                                      PazarGorselYardimcisi.buildGorsel(
                                        url,
                                        width: 170,
                                        height: 130,
                                        fit: BoxFit.cover,
                                      ),
                                      Positioned(
                                        bottom: 6,
                                        right: 6,
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: Colors.black54,
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            '${i + 1}/${ilan.fotograflar.length}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],

                      // WEB SİTESİ BUTONU (Varsa)
                      if (ilan.webSitesi.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: () => _webSitesiAc(ilan.webSitesi),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: _themePrimary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _themePrimary.withValues(alpha: 0.3),
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.language_rounded,
                                  size: 16,
                                  color: _themeContrastIcon,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Web Sitesi: ${ilan.webSitesi}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: _themeContrastIcon,
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.open_in_new_rounded,
                                  size: 14,
                                  color: _themeContrastIcon,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],

                      const SizedBox(height: 10),

                      // İLAN SAHİBİ / FİRMA - DETAYLARI GÖRMEK İÇİN TIKLAYIN KARTI
                      InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          _yayinlayanProfiliVeReferanslariModalAc(
                            context: context,
                            servisi: servisi,
                            hedefUid: ilan.olusturanUid,
                            hedefAd: ilan.olusturanAd,
                            hedefBrans: ilan.brans,
                            hedefSeviye: ilan.seviye,
                            hedefSirket: ilan.sirketAdi,
                            hedefSehir: ilan.sehir,
                            hedefTelefon: ilan.telefon,
                            benimUid: benimUid,
                            benimAd: benimAd,
                            hedefHakkinda: ilan.aciklama,
                            hedefWebSitesi: ilan.webSitesi,
                            hedefFotograflar: ilan.fotograflar,
                          );
                        },
                        child: PanelGlassWidgets.buildCard(
                          context: ctx,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              PanelGlassWidgets.buildIconBadge(
                                context: ctx,
                                icon: KullaniciRolu.rolIkonu(
                                  ilan.kullaniciTipi,
                                ),
                                accentColor: _themeContrastIcon,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            ilan.sirketAdi.isNotEmpty
                                                ? ilan.sirketAdi
                                                : ilan.olusturanAd,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 14.5,
                                              fontWeight: FontWeight.w800,
                                              color:
                                                  isDark
                                                      ? Colors.white
                                                      : const Color(0xFF102A43),
                                            ),
                                          ),
                                        ),
                                        if (benimIlanim) ...[
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 2,
                                            ),
                                            decoration: BoxDecoration(
                                              color: const Color(
                                                0xFF0F7C86,
                                              ).withValues(alpha: 0.15),
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              'Benim İlanım',
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.w800,
                                                color: _themeContrastIcon,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      '${ilan.olusturanAd} • ${ilan.brans} (${ilan.seviye})',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color:
                                            isDark
                                                ? Colors.white60
                                                : Colors.black54,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.touch_app_rounded,
                                          size: 13,
                                          color: _themeContrastIcon,
                                        ),
                                        const SizedBox(width: 4),
                                        Flexible(
                                          child: Text(
                                            'Detayları görmek için tıklayın (Tanıtım, Referanslar, Yorumlar)',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: _themeContrastIcon,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 6),
                              Icon(
                                Icons.chevron_right_rounded,
                                color: _themeContrastIcon,
                                size: 22,
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Rozetler: Kategori, Proje, Ücret, Konum
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          if (ilan.kategoriKodu.isNotEmpty)
                            _buildDetayRozet(
                              icon: Icons.category_rounded,
                              label: InsaatKategorileri.kategoriAdi(
                                ilan.kategoriKodu,
                              ),
                              color: _themeContrastIcon,
                            ),
                          _buildDetayRozet(
                            icon: Icons.location_on_outlined,
                            label:
                                '${ilan.sehir}${ilan.ilce.isNotEmpty ? " / ${ilan.ilce}" : ""}',
                            color: _themeContrastIcon,
                          ),
                          _buildDetayRozet(
                            icon: Icons.payments_outlined,
                            label: ilan.ucretEtiketi,
                            color: const Color(0xFFD97706),
                          ),
                          if (ilan.tahminiMetrajVeyaGun.isNotEmpty)
                            _buildDetayRozet(
                              icon: Icons.straighten_rounded,
                              label: 'Miktar: ${ilan.tahminiMetrajVeyaGun}',
                              color: const Color(0xFF0E7490),
                            ),
                          if (ilan.ilanKategorisi != 'sirket_vitrini')
                            _buildDetayRozet(
                              icon: Icons.groups_rounded,
                              label: '${ilan.ekipKisiSayisi} Kişi',
                              color: _themeContrastIcon,
                            ),
                          if (ilan.projeTipi.isNotEmpty &&
                              ilan.ilanKategorisi != 'sirket_vitrini')
                            _buildDetayRozet(
                              icon: Icons.apartment_rounded,
                              label: SantiyePazarIlani.projeTipiBasligi(
                                ilan.projeTipi,
                              ),
                              color: const Color(0xFF0E7490),
                            ),
                          if (ilan.bagliSantiyeAdi.isNotEmpty)
                            _buildDetayRozet(
                              icon: Icons.domain_verification_rounded,
                              label: 'Proje: ${ilan.bagliSantiyeAdi}',
                              color: const Color(0xFF0F7C86),
                            ),
                          if (ilan.isSuresi.isNotEmpty)
                            _buildDetayRozet(
                              icon: Icons.timer_outlined,
                              label: 'Süre: ${ilan.isSuresi}',
                              color: const Color(0xFF0E7490),
                            ),
                          if (ilan.sozlesmeTipi.isNotEmpty)
                            _buildDetayRozet(
                              icon: Icons.gavel_rounded,
                              label: SantiyePazarIlani.sozlesmeTipiBasligi(
                                ilan.sozlesmeTipi,
                              ),
                              color:
                                  ilan.sozlesmeTipi == 'noter_onayli'
                                      ? const Color(0xFFB45309)
                                      : const Color(0xFF0F7C86),
                            ),
                          if (ilan.ilanKategorisi == 'usta_ekip')
                            _buildDetayRozet(
                              icon: Icons.event_available_rounded,
                              label: SantiyePazarIlani.musaitlikDurumuBasligi(
                                ilan.musaitlikDurumu,
                              ),
                              color: const Color(0xFF10B981),
                            ),
                          if (ilan.sehirDisinaGiderMi)
                            _buildDetayRozet(
                              icon: Icons.flight_takeoff_rounded,
                              label: 'Şehir Dışına Gider',
                              color: const Color(0xFF6366F1),
                            ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // FİRMA / TEDARİKÇİ VİTRİN ÖZEL BÖLÜMÜ
                      if (ilan.ilanKategorisi == 'sirket_vitrini' ||
                          ilan.ilanVerenHarfRolu == 'reklam_firma') ...[
                        Text(
                          'Kurumsal Hizmet & Tedarik Bilgileri',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: _themeContrastIcon,
                          ),
                        ),
                        const SizedBox(height: 6),
                        PanelGlassWidgets.buildInset(
                          context: ctx,
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 12,
                                runSpacing: 8,
                                children: [
                                  _buildSartItem(
                                    icon: Icons.business_rounded,
                                    label: 'Firma Faaliyet Türü',
                                    value: SantiyePazarIlani.firmaTuruBasligi(
                                      ilan.firmaTuru,
                                    ),
                                    positive: true,
                                  ),
                                  if (ilan.hizmetBolgesi.isNotEmpty)
                                    _buildSartItem(
                                      icon: Icons.map_rounded,
                                      label: 'Hizmet Bölgesi',
                                      value: ilan.hizmetBolgesi,
                                      positive: true,
                                    ),
                                  _buildSartItem(
                                    icon: Icons.receipt_long_rounded,
                                    label: 'Kurumsal Fatura',
                                    value:
                                        ilan.kurumsalFaturaVarMi
                                            ? 'Faturalı / Resmi'
                                            : 'Bireysel',
                                    positive: ilan.kurumsalFaturaVarMi,
                                  ),
                                  if (ilan.tahminiMetrajVeyaGun.isNotEmpty)
                                    _buildSartItem(
                                      icon: Icons.inventory_2_rounded,
                                      label: 'Stok / Kapasite',
                                      value: ilan.tahminiMetrajVeyaGun,
                                      positive: true,
                                    ),
                                ],
                              ),
                              if (ilan.kampanyaBilgisi.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.amber.withValues(alpha: 0.14),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.local_offer_rounded,
                                        size: 15,
                                        color: Colors.amber.shade800,
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          'Kampanya: ${ilan.kampanyaBilgisi}',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color:
                                                isDark
                                                    ? Colors.amber.shade200
                                                    : Colors.amber.shade900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              if (ilan.fiyatListesiOzeti.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  'Birim Fiyat / Kiralama Özeti: ${ilan.fiyatListesiOzeti}',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color:
                                        isDark
                                            ? Colors.white70
                                            : Colors.black87,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ] else ...[
                        // Şantiye Şartları, Sözleşme & İmkanlar
                        Text(
                          'Şantiye Şartları, Sözleşme & İmkanlar',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: _themeContrastIcon,
                          ),
                        ),
                        const SizedBox(height: 6),
                        PanelGlassWidgets.buildInset(
                          context: ctx,
                          padding: const EdgeInsets.all(10),
                          child: Wrap(
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              if (ilan.yapiDetayi.isNotEmpty)
                                _buildSartItem(
                                  icon: Icons.domain_rounded,
                                  label: 'Yapı / Kat Detayı',
                                  value: ilan.yapiDetayi,
                                  positive: true,
                                ),
                              _buildSartItem(
                                icon: Icons.payments_rounded,
                                label: 'Ödeme Şekli',
                                value: SantiyePazarIlani.odemeYontemiBasligi(
                                  ilan.odemeYontemi,
                                ),
                                positive: true,
                              ),
                              _buildSartItem(
                                icon: Icons.gavel_rounded,
                                label: 'Sözleşme Türü',
                                value: SantiyePazarIlani.sozlesmeTipiBasligi(
                                  ilan.sozlesmeTipi,
                                ),
                                positive: true,
                              ),
                              _buildSartItem(
                                icon: Icons.hotel_rounded,
                                label: 'Koğuş / Kalacak Yer',
                                value: ilan.konaklamaVarMi ? 'Var' : 'Yok',
                                positive: ilan.konaklamaVarMi,
                              ),
                              _buildSartItem(
                                icon: Icons.restaurant_rounded,
                                label: 'Yemek Durumu',
                                value:
                                    ilan.yemekVarMi
                                        ? 'Yemek Dahil'
                                        : 'Kendisine Ait',
                                positive: ilan.yemekVarMi,
                              ),
                              _buildSartItem(
                                icon: Icons.directions_bus_rounded,
                                label: 'Servis / Ulaşım',
                                value:
                                    ilan.ulasimServisVarMi
                                        ? 'Servis Var'
                                        : 'Yok',
                                positive: ilan.ulasimServisVarMi,
                              ),
                              _buildSartItem(
                                icon: Icons.verified_user_rounded,
                                label: 'Sigorta / SGK',
                                value: SantiyePazarIlani.sgkDurumBasligi(
                                  ilan.sgkDurumu,
                                ),
                                positive: true,
                              ),
                              _buildSartItem(
                                icon: Icons.health_and_safety_rounded,
                                label: 'İSG & KKD Ekipmanı',
                                value:
                                    ilan.isgKkdSaglanacakMi
                                        ? 'Şantiyeden Verilir'
                                        : 'Usta Getirir',
                                positive: ilan.isgKkdSaglanacakMi,
                              ),
                              _buildSartItem(
                                icon: Icons.construction_rounded,
                                label: 'Takım & Aletler',
                                value:
                                    ilan.aletEkipmanDurumu == 'santiyeden'
                                        ? 'Şantiyeden'
                                        : (ilan.aletEkipmanDurumu == 'ortak'
                                            ? 'Ortak Kullanım'
                                            : 'Usta Kendisi Getirir'),
                                positive: true,
                              ),
                              _buildSartItem(
                                icon: Icons.account_balance_wallet_rounded,
                                label: 'Hakediş & Ödeme',
                                value:
                                    ilan.odemePeriyodu == 'haftalik'
                                        ? 'Haftalık Hakediş'
                                        : (ilan.odemePeriyodu == 'onbes_gunluk'
                                            ? '15 Günlük'
                                            : (ilan.odemePeriyodu == 'etap_bazli'
                                                ? 'Etap / Kat Bazlı'
                                                : 'Aylık')),
                                positive: true,
                              ),
                              if (ilan.faturaGerekliMi)
                                _buildSartItem(
                                  icon: Icons.receipt_rounded,
                                  label: 'Fatura Şartı',
                                  value: 'Fatura Kesilmeli',
                                  positive: true,
                                ),
                              if (ilan.teminatKesintisiVarMi)
                                _buildSartItem(
                                  icon: Icons.shield_outlined,
                                  label: 'Geçici Kabul Teminatı',
                                  value: 'Var (%5-%10)',
                                  positive: true,
                                ),
                              if (ilan.fazlaMesaiVarMi ||
                                  ilan.mesaiPolitikasi.isNotEmpty)
                                _buildSartItem(
                                  icon: Icons.access_time_filled_rounded,
                                  label: 'Fazla Mesai',
                                  value:
                                      ilan.mesaiPolitikasi.isNotEmpty
                                          ? ilan.mesaiPolitikasi
                                          : 'Mesai Ücreti Var',
                                  positive: true,
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // USTA / EKİP YETKİNLİKLERİ, KADRO, SERTİFİKA & EKİPMAN LİSTESİ
                      if (ilan.ekipKadroDetayi.isNotEmpty ||
                          ilan.ekipmanListesi.isNotEmpty ||
                          ilan.sertifikalar.isNotEmpty) ...[
                        Text(
                          'Kadro Dağılımı, Belgeler & Ekipmanlar',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: _themeContrastIcon,
                          ),
                        ),
                        const SizedBox(height: 6),
                        PanelGlassWidgets.buildInset(
                          context: ctx,
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (ilan.ekipKadroDetayi.isNotEmpty) ...[
                                Row(
                                  children: [
                                    Icon(
                                      Icons.groups_2_rounded,
                                      size: 16,
                                      color: _themeContrastIcon,
                                    ),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'Kadro: ${ilan.ekipKadroDetayi}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              isDark
                                                  ? Colors.white
                                                  : const Color(0xFF102A43),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                              ],
                              if (ilan.sertifikalar.isNotEmpty) ...[
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children:
                                      ilan.sertifikalar
                                          .map(
                                            (s) => _buildDetayRozet(
                                              icon: Icons.verified_rounded,
                                              label: s,
                                              color: const Color(0xFF10B981),
                                            ),
                                          )
                                          .toList(),
                                ),
                                const SizedBox(height: 6),
                              ],
                              if (ilan.ekipmanListesi.isNotEmpty)
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children:
                                      ilan.ekipmanListesi
                                          .map(
                                            (e) => _buildDetayRozet(
                                              icon: Icons.handyman_rounded,
                                              label: e,
                                              color: const Color(0xFF0E7490),
                                            ),
                                          )
                                          .toList(),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                      ],

                      // Açıklama
                      Text(
                        'İlan Açıklaması',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          color: _themeContrastIcon,
                        ),
                      ),
                      const SizedBox(height: 6),
                      PanelGlassWidgets.buildInset(
                        context: ctx,
                        padding: const EdgeInsets.all(12),
                        child: Text(
                          ilan.aciklama,
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.45,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // Eylem Butonları
                      if (!benimIlanim) ...[
                        ElevatedButton.icon(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _themePrimary,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.chat_bubble_rounded),
                          label: Text(
                            mevcutAnlasma != null
                                ? 'Mesajlaşmaya Git (Sohbeti Aç)'
                                : 'Mesaj Gönder & Teklif Ver',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            if (mevcutAnlasma != null) {
                              _mesajlasmaSohbetModalAc(
                                context: context,
                                servisi: servisi,
                                anlasma: mevcutAnlasma,
                                benimUid: benimUid,
                                benimAd: benimAd,
                              );
                            } else {
                              _iletisimVeAnlasmaTeklifiModalAc(
                                context: context,
                                servisi: servisi,
                                benimUid: benimUid,
                                benimAd: benimAd,
                                benimTelefon: benimTelefon,
                                ilan: ilan,
                                benimProfil: benimProfil,
                              );
                            }
                          },
                        ),
                        const SizedBox(height: 8),

                        // Doğrudan Kadroya / Projeye Dahil Et ve Noter Sözleşmesi Hazırla Butonları
                        Row(
                          children: [
                            if (widget.teamId.isNotEmpty) ...[
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFF0F7C86),
                                    side: const BorderSide(
                                      color: Color(0xFF0F7C86),
                                      width: 1.2,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 11,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                  icon: Icon(
                                    ilan.ekipKisiSayisi > 1
                                        ? Icons.domain_add_rounded
                                        : Icons.person_add_alt_1_rounded,
                                    size: 17,
                                  ),
                                  label: Text(
                                    ilan.ekipKisiSayisi > 1
                                        ? 'Ekibi Projeye Dahil Et'
                                        : 'İşçiyi Ekibe Ekle',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  onPressed: () {
                                    Navigator.pop(ctx);
                                    _dogrudanEkibeVeyaProjeyeDahilEtBaslat(
                                      context: context,
                                      servisi: servisi,
                                      ilan: ilan,
                                      mevcutAnlasma: mevcutAnlasma,
                                      benimUid: benimUid,
                                      benimAd: benimAd,
                                      benimTelefon: benimTelefon,
                                    );
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            Expanded(
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFFB45309),
                                  side: const BorderSide(
                                    color: Color(0xFFD97706),
                                    width: 1.2,
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 11,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                icon: const Icon(
                                  Icons.picture_as_pdf_rounded,
                                  size: 17,
                                ),
                                label: const Text(
                                  'Sözleşme & Noter PDF',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                onPressed: () {
                                  Navigator.pop(ctx);
                                  _ilanUzerindenSozlesmeSartlariAc(
                                    context: context,
                                    servisi: servisi,
                                    ilan: ilan,
                                    mevcutAnlasma: mevcutAnlasma,
                                    benimUid: benimUid,
                                    benimAd: benimAd,
                                    benimTelefon: benimTelefon,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),

                        Row(
                          children: [
                            if (ilan.telefon.trim().isNotEmpty) ...[
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: _themeContrastIcon,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: const Icon(Icons.chat_outlined, size: 18),
                                  label: const Text('WhatsApp'),
                                  onPressed:
                                      () => _whatsappMesajGonder(
                                        ilan.telefon,
                                        ilan.baslik,
                                      ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: _themeContrastIcon,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: const Icon(Icons.phone_outlined, size: 18),
                                  label: const Text('Ara'),
                                  onPressed: () => _telefonAra(ilan.telefon),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ] else ...[
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: const Color(0xFFB45309),
                            side: const BorderSide(color: Color(0xFFD97706)),
                            minimumSize: const Size(double.infinity, 44),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                          label: const Text(
                            'Bu İlan İçin Sözleşme / Noter Şartnamesi PDF Hazırla',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          onPressed: () {
                            Navigator.pop(ctx);
                            _ilanUzerindenSozlesmeSartlariAc(
                              context: context,
                              servisi: servisi,
                              ilan: ilan,
                              mevcutAnlasma: mevcutAnlasma,
                              benimUid: benimUid,
                              benimAd: benimAd,
                              benimTelefon: benimTelefon,
                            );
                          },
                        ),
                        const SizedBox(height: 8),
                        if (!ilan.id.startsWith('profil_'))
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.redAccent.withValues(
                                alpha: 0.15,
                              ),
                              foregroundColor: Colors.redAccent,
                              elevation: 0,
                              minimumSize: const Size(double.infinity, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(color: Colors.redAccent),
                              ),
                            ),
                            icon: Icon(Icons.delete_outline_rounded),
                            label: Text(
                              'İlanı Yayından Kaldır (Sil)',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            onPressed: () async {
                              if (ilan.id.startsWith('profil_')) {
                                await servisi.sahaProfiliniGuncelle({
                                  'vitrindeGoster': false,
                                });
                              } else {
                                await servisi.pazarIlaniSil(ilan.id);
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'İlanınız yayından kaldırıldı.',
                                    ),
                                  ),
                                );
                              }
                            },
                          ),
                      ],

                      // İlanı Şikayet Et (Kullanıcı tarafından oluşturulan içerik - UGC Moderasyonu)
                      if (!benimIlanim) ...[
                        const SizedBox(height: 16),
                        Center(
                          child: TextButton.icon(
                            icon: const Icon(
                              Icons.flag_outlined,
                              size: 15,
                              color: Colors.grey,
                            ),
                            label: const Text(
                              'Bu ilanda uygunsuz bir durum mu var? Bildir',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                                decoration: TextDecoration.underline,
                              ),
                            ),
                            onPressed: () {
                              Navigator.pop(ctx);
                              _ilanSikayetModalAc(
                                context: context,
                                servisi: servisi,
                                ilan: ilan,
                                benimUid: benimUid,
                                benimAd: benimAd,
                              );
                            },
                          ),
                        ),
                      ],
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

  /// Apple Guideline 1.2 Uyumlu İlan Bildirme / Şikayet Etme Modalı
  Future<void> _ilanSikayetModalAc({
    required BuildContext context,
    required FirestoreServisi servisi,
    required SantiyePazarIlani ilan,
    required String benimUid,
    required String benimAd,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    String seciliSebep = 'Yanıltıcı / Sahte İlan';
    final aciklamaCtrl = TextEditingController();
    bool kullaniciyiDaEngelle = true;
    bool gonderiliyor = false;

    final sebepler = [
      'Yanıltıcı / Sahte İlan',
      'Müstehcen / Uygunsuz İçerik',
      'Hakaret, Küfür veya Tehdit',
      'Dolandırıcılık / Güvensiz İşlem',
      'Telif veya Marka İhlali',
      'Diğer Kural İhlali',
    ];

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(sCtx).viewInsets.bottom,
              ),
              child: Container(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(sCtx).height * 0.85,
                ),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: PanelGlassWidgets.buildModalSheet(
                  context: sCtx,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Üst Başlık
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: Colors.redAccent.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.flag_rounded,
                                color: Colors.redAccent,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 10),
                            const Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'İlanı Bildir / Şikayet Et',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'Topluluk kurallarına aykırı içerik',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close_rounded, size: 20),
                              onPressed: () => Navigator.pop(sCtx),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        // Bilgi Kutusu
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white10
                                  : const Color(0xFFE2E8F0),
                            ),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.security_rounded,
                                size: 16,
                                color: Color(0xFF0F7C86),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Topluluk kurallarımız gereği bildirilen ilanlar moderatörlerimizce incelenip 24 saat içerisinde yayından kaldırılır.',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: isDark
                                        ? Colors.white70
                                        : const Color(0xFF475569),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        const Text(
                          'Şikayet Sebebi:',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),

                        // Sebepler Listesi
                        ...sebepler.map((sebep) {
                          final secili = seciliSebep == sebep;
                          return InkWell(
                            onTap: () => setModalState(() => seciliSebep = sebep),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 6,
                                horizontal: 4,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    secili
                                        ? Icons.radio_button_checked_rounded
                                        : Icons.radio_button_off_rounded,
                                    size: 18,
                                    color: secili
                                        ? Colors.redAccent
                                        : Colors.grey,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      sebep,
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: secili
                                            ? FontWeight.w700
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),

                        const SizedBox(height: 12),
                        const Text(
                          'Ek Açıklama (İsteğe bağlı):',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: aciklamaCtrl,
                          maxLines: 2,
                          style: const TextStyle(fontSize: 12.5),
                          decoration: InputDecoration(
                            hintText: 'Durumu kısaca açıklayabilirsiniz...',
                            hintStyle: const TextStyle(fontSize: 12),
                            filled: true,
                            fillColor: isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : Colors.black.withValues(alpha: 0.03),
                            contentPadding: const EdgeInsets.all(10),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: BorderSide(
                                color: isDark
                                    ? Colors.white12
                                    : Colors.black12,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Kullanıcıyı Engelle Checkbox
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: kullaniciyiDaEngelle,
                          dense: true,
                          title: const Text(
                            'Bu kullanıcıyı da engelle (İlanlarını bir daha görme)',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          activeColor: Colors.redAccent,
                          controlAffinity: ListTileControlAffinity.leading,
                          onChanged: (val) => setModalState(
                            () => kullaniciyiDaEngelle = val ?? false,
                          ),
                        ),
                        const SizedBox(height: 14),

                        // Gönder Butonu
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.redAccent,
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 46),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          onPressed: gonderiliyor
                              ? null
                              : () async {
                                  setModalState(() => gonderiliyor = true);
                                  await servisi.pazarIlaniniSikayetEt(
                                    ilanId: ilan.id,
                                    ilanBaslik: ilan.baslik,
                                    sikayetEdilenUid: ilan.olusturanUid,
                                    sikayetEdenUid: benimUid,
                                    sikayetEdenAd: benimAd,
                                    sebep: seciliSebep,
                                    aciklama: aciklamaCtrl.text.trim(),
                                  );
                                  if (kullaniciyiDaEngelle) {
                                    await servisi.kullaniciyiEngelle(
                                      ilan.olusturanUid,
                                    );
                                  }
                                  if (!sCtx.mounted) return;
                                  Navigator.pop(sCtx);
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Bildiriminiz iletildi. İçerik ve kullanıcı incelemeye alındı.',
                                        ),
                                        backgroundColor: Color(0xFF10B981),
                                      ),
                                    );
                                  }
                                },
                          child: gonderiliyor
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Text(
                                  'Şikayeti Gönder',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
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
  }

  /// Apple Guideline 1.2 Uyumlu Kullanıcı Engelleme Onay Dialogu
  Future<void> _kullaniciEngelleOnayDialog({
    required BuildContext context,
    required FirestoreServisi servisi,
    required String hedefUid,
    required String hedefAd,
  }) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.block_rounded, color: Colors.orangeAccent),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Kullanıcıyı Engelle',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Text(
          '$hedefAd adlı kullanıcıyı engellemek istediğinizden emin misiniz? Bu kullanıcının paylaştığı ilanlar, vitrinler ve mesajlar artık size gösterilmeyecektir.',
          style: const TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: const Text('Vazgeç'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.pop(dCtx, true),
            child: const Text('Engelle'),
          ),
        ],
      ),
    );

    if (onay == true) {
      await servisi.kullaniciyiEngelle(hedefUid);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('$hedefAd engellendi. İlanları artık listelenmeyecek.'),
            backgroundColor: Colors.orange,
          ),
        );
      }
    }
  }

  Widget _buildSartItem({
    required IconData icon,
    required String label,
    required String value,
    required bool positive,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          icon,
          size: 14,
          color: positive ? _themeContrastIcon : Colors.grey,
        ),
        const SizedBox(width: 4),
        Flexible(
          child: Text.rich(
            TextSpan(
              text: '$label: ',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: Colors.grey,
              ),
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: positive ? _themeContrastIcon : Colors.black87,
                  ),
                ),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildDetayRozet({
    required IconData icon,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// Canlı Mesajlaşma & Sohbet Ekranı
  Future<void> _mesajlasmaSohbetModalAc({
    required BuildContext context,
    required FirestoreServisi servisi,
    required PazarAnlasmaTeklifi anlasma,
    required String benimUid,
    required String benimAd,
  }) async {
    final msgCtrl = TextEditingController();
    final scrollCtrl = ScrollController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final karsiTarafAd =
        anlasma.gonderenUid == benimUid ? anlasma.aliciAd : anlasma.gonderenAd;
    final aktarildiMi = anlasma.durum == 'ekibe_aktarildi';

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              height: MediaQuery.sizeOf(context).height * 0.88,
              padding: EdgeInsets.fromLTRB(
                14,
                12,
                14,
                MediaQuery.viewInsetsOf(context).bottom + 12,
              ),
              child: PanelGlassWidgets.buildModalSheet(
                context: context,
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Row(
                      children: [
                        PanelGlassWidgets.buildIconBadge(
                          context: context,
                          icon: Icons.chat_bubble_rounded,
                          accentColor: _themeContrastIcon,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                karsiTarafAd,
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF102A43),
                                ),
                              ),
                              Text(
                                '${anlasma.ekipAdi} • ${anlasma.ilanBaslik}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color:
                                      isDark ? Colors.white60 : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: Icon(Icons.close_rounded, size: 20),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(height: 16),

                    Expanded(
                      child:
                          anlasma.mesajlar.isEmpty
                              ? Center(
                                child: Text(
                                  'Henüz mesaj yok. İlk mesajı siz gönderin.',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color:
                                        isDark
                                            ? Colors.white54
                                            : Colors.black45,
                                  ),
                                ),
                              )
                              : ListView.builder(
                                controller: scrollCtrl,
                                itemCount: anlasma.mesajlar.length,
                                itemBuilder: (context, idx) {
                                  final msg = anlasma.mesajlar[idx];
                                  final benMi = msg['gonderenUid'] == benimUid;
                                  final metin = msg['mesaj']?.toString() ?? '';
                                  final gonderen =
                                      msg['gonderenAd']?.toString() ?? '';

                                  final bubbleBg =
                                      benMi
                                          ? _themePrimary
                                          : (isDark
                                              ? Colors.white.withValues(
                                                alpha: 0.12,
                                              )
                                              : Colors.black.withValues(
                                                alpha: 0.07,
                                              ));
                                  final bubbleTextColor =
                                      benMi
                                          ? (ThemeData.estimateBrightnessForColor(
                                                    _themePrimary,
                                                  ) ==
                                                  Brightness.light
                                              ? const Color(0xFF0F172A)
                                              : Colors.white)
                                          : (isDark
                                              ? Colors.white
                                              : const Color(0xFF0F172A));

                                  return Align(
                                    alignment:
                                        benMi
                                            ? Alignment.centerRight
                                            : Alignment.centerLeft,
                                    child: Container(
                                      margin: const EdgeInsets.symmetric(
                                        vertical: 4,
                                      ),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 8,
                                      ),
                                      constraints: BoxConstraints(
                                        maxWidth:
                                            MediaQuery.sizeOf(context).width *
                                            0.75,
                                      ),
                                      decoration: BoxDecoration(
                                        color: bubbleBg,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Column(
                                        crossAxisAlignment:
                                            benMi
                                                ? CrossAxisAlignment.end
                                                : CrossAxisAlignment.start,
                                        children: [
                                          if (!benMi)
                                            Text(
                                              gonderen,
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                color: _themeContrastIcon,
                                              ),
                                            ),
                                          Text(
                                            metin,
                                            style: TextStyle(
                                              fontSize: 13,
                                              color: bubbleTextColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                    ),

                    // ANLAŞMA ÖZETİ & SÖZLEŞME ŞERİDİ
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color:
                            isDark
                                ? Colors.white.withValues(alpha: 0.05)
                                : Colors.black.withValues(alpha: 0.04),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.gavel_rounded,
                            size: 15,
                            color: _themeContrastIcon,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Şartlar: ${anlasma.birimUcret.toStringAsFixed(0)} ₺/${anlasma.birimMetni} • ${anlasma.ekipKisiSayisi} Kişi${anlasma.noterOnayliMi ? " • Noter Şartlı" : ""}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color:
                                    isDark
                                        ? Colors.white70
                                        : const Color(0xFF102A43),
                              ),
                            ),
                          ),
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () async {
                              final guncel =
                                  await _sozlesmeVeAnlasmaSartlariModalAc(
                                    parentContext: context,
                                    servisi: servisi,
                                    anlasma: anlasma,
                                    benimUid: benimUid,
                                    benimAd: benimAd,
                                  );
                              if (guncel != null) {
                                anlasma = guncel;
                                setModalState(() {});
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFFD97706,
                                ).withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: const [
                                  Icon(
                                    Icons.picture_as_pdf_rounded,
                                    size: 13,
                                    color: Color(0xFFD97706),
                                  ),
                                  SizedBox(width: 4),
                                  Text(
                                    'Şartlar & PDF',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFFD97706),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    if (aktarildiMi) ...[
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          vertical: 8,
                          horizontal: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF10B981).withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFF10B981).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: Color(0xFF10B981),
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                'Anlaşma onaylandı ve "${anlasma.santiyeAdi}" şantiyesine aktarıldı.',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF10B981),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ] else if (widget.teamId.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      InkWell(
                        onTap: () {
                          final karsiTarafUid = anlasma.gonderenUid == benimUid
                              ? anlasma.aliciUid
                              : anlasma.gonderenUid;
                          final karsiTarafTelefon = anlasma.aliciTelefon.isNotEmpty
                              ? anlasma.aliciTelefon
                              : anlasma.gonderenTelefon;

                          _anlasmaOnayVeEkibeAktarModal(
                            parentContext: context,
                            servisi: servisi,
                            anlasma: anlasma,
                            benimUid: benimUid,
                            benimAd: benimAd,
                            karsiTarafUid: karsiTarafUid,
                            karsiTarafAd: karsiTarafAd,
                            karsiTarafTelefon: karsiTarafTelefon,
                            onTamamlandi: () {
                              setModalState(() {});
                            },
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 8,
                            horizontal: 12,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF0F7C86,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: const Color(
                                0xFF0F7C86,
                              ).withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.handshake_rounded,
                                size: 16,
                                color: _themeContrastIcon,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  anlasma.ekipKisiSayisi > 1
                                      ? 'Ekibi Projeye (Şantiyeye) Dahil Et'
                                      : 'İşçiyi / Ustayı Ekibe & Kadroya Ekle',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: _themeContrastIcon,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 8),

                    Row(
                      children: [
                        Expanded(
                          child: PanelGlassWidgets.buildInset(
                            context: context,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 2,
                            ),
                            child: TextField(
                              controller: msgCtrl,
                              decoration: const InputDecoration(
                                hintText: 'Mesajınızı yazın...',
                                border: InputBorder.none,
                              ),
                              onSubmitted:
                                  (text) => _mesajGonderTrigger(
                                    text: text,
                                    anlasma: anlasma,
                                    servisi: servisi,
                                    benimUid: benimUid,
                                    benimAd: benimAd,
                                    msgCtrl: msgCtrl,
                                    setModalState: setModalState,
                                    scrollCtrl: scrollCtrl,
                                  ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          style: IconButton.styleFrom(
                            backgroundColor: _themePrimary,
                            foregroundColor: Colors.white,
                          ),
                          icon: const Icon(Icons.send_rounded, size: 18),
                          onPressed:
                              () => _mesajGonderTrigger(
                                text: msgCtrl.text,
                                anlasma: anlasma,
                                servisi: servisi,
                                benimUid: benimUid,
                                benimAd: benimAd,
                                msgCtrl: msgCtrl,
                                setModalState: setModalState,
                                scrollCtrl: scrollCtrl,
                              ),
                        ),
                      ],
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

  /// İlan detayından doğrudan "Ekibi Projeye Dahil Et" veya "İşçiyi Ekibe Ekle" akışını başlatır
  Future<void> _dogrudanEkibeVeyaProjeyeDahilEtBaslat({
    required BuildContext context,
    required FirestoreServisi servisi,
    required SantiyePazarIlani ilan,
    required PazarAnlasmaTeklifi? mevcutAnlasma,
    required String benimUid,
    required String benimAd,
    required String benimTelefon,
  }) async {
    PazarAnlasmaTeklifi aktifAnlasma =
        mevcutAnlasma ??
        PazarAnlasmaTeklifi(
          id: 'anlasma_${DateTime.now().millisecondsSinceEpoch}',
          ilanId: ilan.id,
          ilanBaslik: ilan.baslik,
          gonderenUid: benimUid,
          gonderenAd: benimAd,
          gonderenTelefon: benimTelefon,
          gonderenTeamId: widget.teamId,
          aliciUid: ilan.olusturanUid,
          aliciAd: ilan.olusturanAd,
          aliciTelefon: ilan.telefon,
          brans: ilan.brans,
          ekipAdi: _bransdanEkipAdiUret(ilan.brans, ilan.arananSeviye),
          santiyeId: ilan.bagliSantiyeId,
          santiyeAdi:
              ilan.bagliSantiyeAdi.isNotEmpty
                  ? ilan.bagliSantiyeAdi
                  : 'Ana Şantiye',
          ucretTipi:
              ilan.ucretTipi == 'teklife_acik'
                  ? (ilan.ekipKisiSayisi > 1 ? 'metrekare' : 'gunluk')
                  : ilan.ucretTipi,
          birimUcret:
              ilan.ucretTutari > 0
                  ? ilan.ucretTutari
                  : (ilan.ekipKisiSayisi > 1 ? 450 : 2200),
          tahminiIsMiktari:
              double.tryParse(
                ilan.tahminiMetrajVeyaGun
                    .replaceAll(RegExp(r'[^0-9.,]'), '')
                    .replaceAll(',', '.'),
              ) ??
              (ilan.ekipKisiSayisi > 1 ? 100 : 1),
          ekipKisiSayisi: ilan.ekipKisiSayisi > 0 ? ilan.ekipKisiSayisi : 1,
          anlasmaTuru: ilan.ekipKisiSayisi > 1 ? 'ekip_projeye' : 'isci_ekibe',
          sozlesmeTipi: ilan.sozlesmeTipi,
          noterOnayliMi: ilan.sozlesmeTipi == 'noter_onayli',
          odemeYontemi: ilan.odemeYontemi,
          odemePeriyodu: ilan.odemePeriyodu,
          isSuresiVeyaTeslim: ilan.isSuresi,
          konaklamaVarMi: ilan.konaklamaVarMi,
          yemekVarMi: ilan.yemekVarMi,
          ulasimVarMi: ilan.ulasimServisVarMi,
          durum: 'bekliyor',
          mesajlar: [
            {
              'gonderenUid': benimUid,
              'gonderenAd': benimAd,
              'mesaj':
                  'Merhaba, "${ilan.baslik}" ilanınız üzerinden kadro/proje anlaşması başlatıldı.',
              'tarih': DateTime.now().toIso8601String(),
            },
          ],
          guncellenmeTarihi: DateTime.now(),
        );

    await _anlasmaOnayVeEkibeAktarModal(
      parentContext: context,
      servisi: servisi,
      anlasma: aktifAnlasma,
      benimUid: benimUid,
      benimAd: benimAd,
      karsiTarafUid: ilan.olusturanUid,
      karsiTarafAd: ilan.olusturanAd,
      karsiTarafTelefon: ilan.telefon,
      onTamamlandi: () {
        if (mounted) setState(() {});
      },
    );
  }

  /// İlan detayından doğrudan Sözleşme Şartları & Noter PDF ekranını açar
  Future<void> _ilanUzerindenSozlesmeSartlariAc({
    required BuildContext context,
    required FirestoreServisi servisi,
    required SantiyePazarIlani ilan,
    required PazarAnlasmaTeklifi? mevcutAnlasma,
    required String benimUid,
    required String benimAd,
    required String benimTelefon,
  }) async {
    final bool tedarikMi =
        ilan.ilanKategorisi == 'sirket_vitrini' ||
        ilan.ilanVerenHarfRolu == 'reklam_firma';
    final PazarAnlasmaTeklifi taslakAnlasma =
        mevcutAnlasma ??
        PazarAnlasmaTeklifi(
          id: 'anlasma_${DateTime.now().millisecondsSinceEpoch}',
          ilanId: ilan.id,
          ilanBaslik: ilan.baslik,
          gonderenUid: benimUid,
          gonderenAd: benimAd,
          gonderenTelefon: benimTelefon,
          gonderenTeamId: widget.teamId,
          aliciUid: ilan.olusturanUid,
          aliciAd:
              ilan.sirketAdi.isNotEmpty ? ilan.sirketAdi : ilan.olusturanAd,
          aliciTelefon: ilan.telefon,
          brans: ilan.brans,
          ekipAdi:
              tedarikMi
                  ? (ilan.sirketAdi.isNotEmpty ? ilan.sirketAdi : ilan.baslik)
                  : _bransdanEkipAdiUret(ilan.brans, ilan.arananSeviye),
          santiyeId: ilan.bagliSantiyeId,
          santiyeAdi:
              ilan.bagliSantiyeAdi.isNotEmpty
                  ? ilan.bagliSantiyeAdi
                  : '${ilan.sehir} Projesi',
          ucretTipi:
              ilan.ucretTipi == 'teklife_acik'
                  ? (ilan.ekipKisiSayisi > 1 ? 'metrekare' : 'gunluk')
                  : ilan.ucretTipi,
          birimUcret:
              ilan.ucretTutari > 0
                  ? ilan.ucretTutari
                  : (ilan.ekipKisiSayisi > 1 ? 450 : 2200),
          tahminiIsMiktari:
              double.tryParse(
                ilan.tahminiMetrajVeyaGun
                    .replaceAll(RegExp(r'[^0-9.,]'), '')
                    .replaceAll(',', '.'),
              ) ??
              (ilan.ekipKisiSayisi > 1 ? 100 : 30),
          ekipKisiSayisi: ilan.ekipKisiSayisi > 0 ? ilan.ekipKisiSayisi : 1,
          anlasmaTuru:
              tedarikMi
                  ? 'tedarik_kiralama'
                  : (ilan.ekipKisiSayisi > 1 ? 'ekip_projeye' : 'isci_ekibe'),
          sozlesmeTipi: ilan.sozlesmeTipi,
          noterOnayliMi: ilan.sozlesmeTipi == 'noter_onayli',
          odemeYontemi: ilan.odemeYontemi,
          odemePeriyodu: ilan.odemePeriyodu,
          isSuresiVeyaTeslim: ilan.isSuresi,
          konaklamaVarMi: ilan.konaklamaVarMi,
          yemekVarMi: ilan.yemekVarMi,
          ulasimVarMi: ilan.ulasimServisVarMi,
          durum: 'bekliyor',
          mesajlar: const [],
          guncellenmeTarihi: DateTime.now(),
        );

    await _sozlesmeVeAnlasmaSartlariModalAc(
      parentContext: context,
      servisi: servisi,
      anlasma: taslakAnlasma,
      benimUid: benimUid,
      benimAd: benimAd,
    );
  }

  /// Anlaşma Şartları Düzenleme & Noter Onayına Uygun Resmi Sözleşme PDF Üretme Modalı
  Future<PazarAnlasmaTeklifi?> _sozlesmeVeAnlasmaSartlariModalAc({
    required BuildContext parentContext,
    required FirestoreServisi servisi,
    required PazarAnlasmaTeklifi anlasma,
    required String benimUid,
    required String benimAd,
  }) async {
    String seciliAnlasmaTuru =
        anlasma.anlasmaTuru.isNotEmpty
            ? anlasma.anlasmaTuru
            : (anlasma.ekipKisiSayisi > 1 ? 'ekip_projeye' : 'isci_ekibe');
    String seciliSozlesmeTipi =
        anlasma.sozlesmeTipi.isNotEmpty
            ? anlasma.sozlesmeTipi
            : 'resmi_taseron';
    bool noterOnayliMi =
        anlasma.noterOnayliMi || seciliSozlesmeTipi == 'noter_onayli';
    String seciliUcretTipi =
        anlasma.ucretTipi.isNotEmpty ? anlasma.ucretTipi : 'metrekare';
    String seciliOdemeYontemi =
        anlasma.odemeYontemi.isNotEmpty ? anlasma.odemeYontemi : 'nakit_havale';
    String seciliOdemePeriyodu =
        anlasma.odemePeriyodu.isNotEmpty ? anlasma.odemePeriyodu : 'haftalik';

    final santiyeAdiCtrl = TextEditingController(
      text:
          anlasma.santiyeAdi.isNotEmpty ? anlasma.santiyeAdi : 'Merkez Şantiye',
    );
    final ekipAdiCtrl = TextEditingController(text: anlasma.ekipAdi);
    final kisiSayisiCtrl = TextEditingController(
      text: anlasma.ekipKisiSayisi.toString(),
    );
    final birimUcretCtrl = TextEditingController(
      text:
          anlasma.birimUcret > 0
              ? anlasma.birimUcret.toStringAsFixed(0)
              : '450',
    );
    final miktarCtrl = TextEditingController(
      text:
          anlasma.tahminiIsMiktari > 0
              ? anlasma.tahminiIsMiktari.toStringAsFixed(0)
              : '100',
    );
    final avansCtrl = TextEditingController(
      text:
          anlasma.avansTutari > 0
              ? anlasma.avansTutari.toStringAsFixed(0)
              : '0',
    );
    final isverenTcCtrl = TextEditingController(text: anlasma.isverenTcVergiNo);
    final yukleniciTcCtrl = TextEditingController(
      text: anlasma.yukleniciTcVergiNo,
    );
    final baslangicCtrl = TextEditingController(
      text:
          anlasma.isBaslangicTarihi.isNotEmpty
              ? anlasma.isBaslangicTarihi
              : FormatYardimcisi.tarihFormatla(DateTime.now()),
    );
    final sureCtrl = TextEditingController(
      text:
          anlasma.isSuresiVeyaTeslim.isNotEmpty
              ? anlasma.isSuresiVeyaTeslim
              : '45 İş Günü',
    );
    final gecikmeCtrl = TextEditingController(text: anlasma.gecikmeCezasi);
    final garantiCtrl = TextEditingController(text: anlasma.garantiSuresi);
    final sgkIsgCtrl = TextEditingController(text: anlasma.sgkVeIsgSarti);
    final malzemeCtrl = TextEditingController(text: anlasma.malzemeAletSarti);
    final ozelSartlarCtrl = TextEditingController(text: anlasma.ozelSartlar);

    bool konaklamaVarMi = anlasma.konaklamaVarMi;
    bool yemekVarMi = anlasma.yemekVarMi;
    bool ulasimVarMi = anlasma.ulasimVarMi;
    bool kaydediliyor = false;
    PazarAnlasmaTeklifi? kaydedilenAnlasma;

    PazarAnlasmaTeklifi guncelModelOlustur({List<Map<String, dynamic>>? mesajlar}) {
      final double bUcret = Formatlayici.parse(birimUcretCtrl.text);
      final double miktar =
          Formatlayici.tryParse(miktarCtrl.text) ?? 1;
      final double avans = Formatlayici.parse(avansCtrl.text);
      final int kisi = Formatlayici.intTryParse(kisiSayisiCtrl.text) ?? 1;

      String birim = 'm²';
      if (seciliUcretTipi == 'oda') birim = 'Oda';
      if (seciliUcretTipi == 'adet') birim = 'Adet';
      if (seciliUcretTipi == 'daire') birim = 'Daire';
      if (seciliUcretTipi == 'ton') birim = 'Ton';
      if (seciliUcretTipi == 'gunluk') birim = 'Gün';
      if (seciliUcretTipi == 'aylik') birim = 'Ay';
      if (seciliUcretTipi == 'saatlik') birim = 'Saat';
      if (seciliUcretTipi == 'goturu') birim = 'Paket';

      return anlasma.copyWith(
        ekipAdi:
            ekipAdiCtrl.text.trim().isNotEmpty
                ? ekipAdiCtrl.text.trim()
                : anlasma.ekipAdi,
        santiyeAdi:
            santiyeAdiCtrl.text.trim().isNotEmpty
                ? santiyeAdiCtrl.text.trim()
                : 'Merkez Şantiye',
        ucretTipi: seciliUcretTipi,
        isBirimi: birim,
        birimUcret: bUcret,
        tahminiIsMiktari: miktar,
        ekipKisiSayisi: seciliAnlasmaTuru == 'isci_ekibe' ? 1 : kisi,
        anlasmaTuru: seciliAnlasmaTuru,
        sozlesmeTipi: noterOnayliMi ? 'noter_onayli' : seciliSozlesmeTipi,
        noterOnayliMi: noterOnayliMi,
        isverenTcVergiNo: isverenTcCtrl.text.trim(),
        yukleniciTcVergiNo: yukleniciTcCtrl.text.trim(),
        odemeYontemi: seciliOdemeYontemi,
        odemePeriyodu: seciliOdemePeriyodu,
        avansTutari: avans,
        isBaslangicTarihi: baslangicCtrl.text.trim(),
        isSuresiVeyaTeslim: sureCtrl.text.trim(),
        gecikmeCezasi: gecikmeCtrl.text.trim(),
        garantiSuresi: garantiCtrl.text.trim(),
        konaklamaVarMi: konaklamaVarMi,
        yemekVarMi: yemekVarMi,
        ulasimVarMi: ulasimVarMi,
        sgkVeIsgSarti: sgkIsgCtrl.text.trim(),
        malzemeAletSarti: malzemeCtrl.text.trim(),
        ozelSartlar: ozelSartlarCtrl.text.trim(),
        mesajlar: mesajlar ?? anlasma.mesajlar,
        guncellenmeTarihi: DateTime.now(),
      );
    }

    await showModalBottomSheet(
      context: parentContext,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (mCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final double bUcret = Formatlayici.parse(birimUcretCtrl.text);
            final double miktar =
                Formatlayici.tryParse(miktarCtrl.text) ?? 1;
            final double toplamTutar =
                seciliUcretTipi == 'goturu' ? bUcret : (bUcret * miktar);

            return Container(
              height: MediaQuery.sizeOf(context).height * 0.92,
              padding: EdgeInsets.fromLTRB(
                14,
                12,
                14,
                MediaQuery.viewInsetsOf(context).bottom + 14,
              ),
              child: PanelGlassWidgets.buildModalSheet(
                context: context,
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ÜST BAŞLIK
                    Row(
                      children: [
                        PanelGlassWidgets.buildIconBadge(
                          context: context,
                          icon: Icons.gavel_rounded,
                          accentColor: const Color(0xFFD97706),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Anlaşma Şartları & Resmi Sözleşme',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF102A43),
                                ),
                              ),
                              Text(
                                'Noter onayına uygun resmi taşeron, işçi veya tedarik sözleşmesi',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color:
                                      isDark ? Colors.white60 : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: () => Navigator.pop(mCtx),
                        ),
                      ],
                    ),
                    const Divider(height: 16),

                    // KAYDIRILABİLİR FORM ALANI
                    Expanded(
                      child: SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            // 1. SÖZLEŞME KAPSAMI SEÇİMİ
                            Text(
                              '1. Anlaşma & Sözleşme Kapsamı',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _themeContrastIcon,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                ChoiceChip(
                                  label: const Text(
                                    'Taşeron / Ekip Projeye Dahil',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  selected: seciliAnlasmaTuru == 'ekip_projeye',
                                  onSelected: (_) {
                                    setModalState(
                                      () => seciliAnlasmaTuru = 'ekip_projeye',
                                    );
                                  },
                                ),
                                ChoiceChip(
                                  label: const Text(
                                    'Usta / İşçi Ekibe Dahil',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  selected: seciliAnlasmaTuru == 'isci_ekibe',
                                  onSelected: (_) {
                                    setModalState(() {
                                      seciliAnlasmaTuru = 'isci_ekibe';
                                      seciliUcretTipi = 'gunluk';
                                      kisiSayisiCtrl.text = '1';
                                    });
                                  },
                                ),
                                ChoiceChip(
                                  label: const Text(
                                    'Firma Tedarik / Kiralama',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  selected:
                                      seciliAnlasmaTuru == 'tedarik_kiralama',
                                  onSelected: (_) {
                                    setModalState(
                                      () =>
                                          seciliAnlasmaTuru =
                                              'tedarik_kiralama',
                                    );
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // NOTER TASDİK ŞERHİ SWITCH KARTI
                            PanelGlassWidgets.buildInset(
                              context: context,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.verified_rounded,
                                    color: Color(0xFFD97706),
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Noter Onaylı Sözleşme Formatı (T.C. Noter Tasdik Şerhli)',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w800,
                                            color:
                                                isDark
                                                    ? Colors.white
                                                    : const Color(0xFF102A43),
                                          ),
                                        ),
                                        Text(
                                          'PDF çıktısına resmi Noterlik Yevmiye/Mühür tasdik bloğu ve TBK/İş Kanunu maddeleri eklenir.',
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            color:
                                                isDark
                                                    ? Colors.white60
                                                    : Colors.black54,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Switch.adaptive(
                                    value: noterOnayliMi,
                                    activeThumbColor: const Color(0xFFD97706),
                                    onChanged: (v) {
                                      setModalState(() {
                                        noterOnayliMi = v;
                                        if (v) {
                                          seciliSozlesmeTipi = 'noter_onayli';
                                        }
                                      });
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),

                            // 2. TARAFLARIN KİMLİK / VERGİ NUMARALARI & PROJE ADI
                            Text(
                              '2. Taraf Bilgileri & Proje / Şantiye',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _themeContrastIcon,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: TextField(
                                      controller: isverenTcCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'İşveren T.C. / Vergi No',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: TextField(
                                      controller: yukleniciTcCtrl,
                                      keyboardType: TextInputType.number,
                                      decoration: const InputDecoration(
                                        labelText: 'Yüklenici/Usta T.C./VKN',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: TextField(
                                      controller: santiyeAdiCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Proje / Şantiye Adı',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: TextField(
                                      controller: ekipAdiCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Ekip / İş Başlığı',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),

                            // 3. MALİ ŞARTLAR, BİRİM FİYAT & AVANS
                            Text(
                              '3. Birim Fiyat, Miktar, Avans & Ödeme Planı',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _themeContrastIcon,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        value: seciliUcretTipi,
                                        isExpanded: true,
                                        items: const [
                                          DropdownMenuItem(
                                            value: 'metrekare',
                                            child: Text('m² Birim Fiyat'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'ton',
                                            child: Text('Ton Bazlı'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'daire',
                                            child: Text('Daire Başı'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'oda',
                                            child: Text('Oda Başı'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'adet',
                                            child: Text('Adet / Montaj'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'gunluk',
                                            child: Text('Günlük Yevmiye'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'aylik',
                                            child: Text('Aylık Sabit/Kira'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'goturu',
                                            child: Text('Götürü Paket'),
                                          ),
                                        ],
                                        onChanged: (v) {
                                          if (v != null) {
                                            setModalState(
                                              () => seciliUcretTipi = v,
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: TextField(
                                      controller: birimUcretCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      inputFormatters: const [
                                        SayiFormatlayici(),
                                      ],
                                      onChanged: (_) => setModalState(() {}),
                                      decoration: const InputDecoration(
                                        labelText: 'Birim Ücret (₺)',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: TextField(
                                      controller: miktarCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      inputFormatters: const [
                                        SayiFormatlayici(),
                                      ],
                                      onChanged: (_) => setModalState(() {}),
                                      decoration: const InputDecoration(
                                        labelText: 'Tahmini Miktar / Gün',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: TextField(
                                      controller: avansCtrl,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                            decimal: true,
                                          ),
                                      inputFormatters: const [
                                        SayiFormatlayici(),
                                      ],
                                      decoration: const InputDecoration(
                                        labelText: 'Başlangıç Avansı (₺)',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        value: seciliOdemeYontemi,
                                        isExpanded: true,
                                        items: const [
                                          DropdownMenuItem(
                                            value: 'nakit_havale',
                                            child: Text('Nakit / Banka EFT'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'hakedis_fatura',
                                            child: Text('Resmi Hakediş+Fatura'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'cek_vadeli',
                                            child: Text('Çek / Vadeli Ödeme'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'barter_daire',
                                            child: Text('Barter / Daire Takas'),
                                          ),
                                        ],
                                        onChanged: (v) {
                                          if (v != null) {
                                            setModalState(
                                              () => seciliOdemeYontemi = v,
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: DropdownButtonHideUnderline(
                                      child: DropdownButton<String>(
                                        value: seciliOdemePeriyodu,
                                        isExpanded: true,
                                        items: const [
                                          DropdownMenuItem(
                                            value: 'haftalik',
                                            child: Text('Haftalık Hakediş'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'onbes_gunluk',
                                            child: Text('15 Günlük Hakediş'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'aylik',
                                            child: Text('Aylık Hakediş'),
                                          ),
                                          DropdownMenuItem(
                                            value: 'etap_bazli',
                                            child: Text('Kat / Etap Teslimi'),
                                          ),
                                        ],
                                        onChanged: (v) {
                                          if (v != null) {
                                            setModalState(
                                              () => seciliOdemePeriyodu = v,
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF0F7C86,
                                ).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text(
                                    'Hesaplanan Toplam Sözleşme Bedeli:',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    FormatYardimcisi.paraFormatla(toplamTutar),
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF0F7C86),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),

                            // 4. SÜRE, GECİKME CEZASI & GARANTİ ŞARTLARI
                            Text(
                              '4. İş Süresi, Ceza & Garanti Hükümleri',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: _themeContrastIcon,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: TextField(
                                      controller: baslangicCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'İşe Başlama Tarihi',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: TextField(
                                      controller: sureCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'İş Süresi / Teslim',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: TextField(
                                      controller: gecikmeCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'Gecikme Cezası',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: PanelGlassWidgets.buildInset(
                                    context: context,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 2,
                                    ),
                                    child: TextField(
                                      controller: garantiCtrl,
                                      decoration: const InputDecoration(
                                        labelText: 'İşçilik Garantisi & Teminat',
                                        border: InputBorder.none,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // SAHA İMKANLARI CHIPS
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                FilterChip(
                                  label: const Text(
                                    'Koğuş / Konaklama İşverenden',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                  selected: konaklamaVarMi,
                                  onSelected:
                                      (v) => setModalState(
                                        () => konaklamaVarMi = v,
                                      ),
                                ),
                                FilterChip(
                                  label: const Text(
                                    'Yemek İşverenden',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                  selected: yemekVarMi,
                                  onSelected:
                                      (v) =>
                                          setModalState(() => yemekVarMi = v),
                                ),
                                FilterChip(
                                  label: const Text(
                                    'Ulaşım / Servis İşverenden',
                                    style: TextStyle(fontSize: 11),
                                  ),
                                  selected: ulasimVarMi,
                                  onSelected:
                                      (v) =>
                                          setModalState(() => ulasimVarMi = v),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),

                            PanelGlassWidgets.buildInset(
                              context: context,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              child: TextField(
                                controller: ozelSartlarCtrl,
                                maxLines: 2,
                                decoration: const InputDecoration(
                                  labelText:
                                      'Özel Sözleşme Maddeleri / Ek Protokol Notları (İsteğe Bağlı)',
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // ALT EYLEM BUTONLARI
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFFB45309),
                              side: const BorderSide(
                                color: Color(0xFFD97706),
                                width: 1.3,
                              ),
                              minimumSize: const Size(0, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(
                              Icons.picture_as_pdf_rounded,
                              size: 18,
                            ),
                            label: const Text(
                              'Sözleşme PDF İndir',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: () async {
                              final model = guncelModelOlustur();
                              await SahaPdfServisi.pazarAnlasmaSozlesmesiPdfOlustur(
                                anlasma: model,
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: _themePrimary,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(0, 46),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon:
                                kaydediliyor
                                    ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                    : const Icon(Icons.save_rounded, size: 18),
                            label: const Text(
                              'Şartları Kaydet & Gönder',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed:
                                kaydediliyor
                                    ? null
                                    : () async {
                                      setModalState(() => kaydediliyor = true);
                                      final model = guncelModelOlustur();
                                      final ozetMesaj =
                                          '📋 [SÖZLEŞME ŞARTLARI GÜNCELLENDİ]\n'
                                          '• Kapsam: ${model.ekipAdi} (${model.ekipKisiSayisi} Kişi)\n'
                                          '• Proje: ${model.santiyeAdi}\n'
                                          '• Birim Ücret: ${model.birimUcret.toStringAsFixed(0)} ₺/${model.birimMetni} (Miktar: ${model.tahminiIsMiktari.toStringAsFixed(0)})\n'
                                          '• Sözleşme Türü: ${SantiyePazarIlani.sozlesmeTipiBasligi(model.sozlesmeTipi)}';
                                      final yeniMesajlar = [
                                        ...model.mesajlar,
                                        {
                                          'gonderenUid': benimUid,
                                          'gonderenAd': benimAd,
                                          'mesaj': ozetMesaj,
                                          'tarih':
                                              DateTime.now().toIso8601String(),
                                        },
                                      ];
                                      final kaydedilecek = model.copyWith(
                                        mesajlar: yeniMesajlar,
                                      );
                                      await servisi
                                          .pazarAnlasmasiKaydetVeyaGuncelle(
                                            kaydedilecek,
                                          );
                                      kaydedilenAnlasma = kaydedilecek;
                                      if (mCtx.mounted) Navigator.pop(mCtx);
                                      if (parentContext.mounted) {
                                        ScaffoldMessenger.of(
                                          parentContext,
                                        ).showSnackBar(
                                          const SnackBar(
                                            content: Text(
                                              'Anlaşma ve sözleşme şartları kaydedilip karşı tarafa iletildi!',
                                            ),
                                            backgroundColor: Color(0xFF0F7C86),
                                          ),
                                        );
                                      }
                                    },
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
    return kaydedilenAnlasma;
  }

  Future<void> _anlasmaOnayVeEkibeAktarModal({
    required BuildContext parentContext,
    required FirestoreServisi servisi,
    required PazarAnlasmaTeklifi anlasma,
    required String benimUid,
    required String benimAd,
    required String karsiTarafUid,
    required String karsiTarafAd,
    required String karsiTarafTelefon,
    required VoidCallback onTamamlandi,
  }) async {
    final isDark = Theme.of(parentContext).brightness == Brightness.dark;
    bool ekipProjeyeModu =
        anlasma.anlasmaTuru == 'ekip_projeye' || anlasma.ekipKisiSayisi > 1;

    // İşverenin şantiyelerini ve mevcut özel ekiplerini (kalfa kadrolarını) yükle
    List<Santiye> mevcutSantiyeler = [];
    List<SantiyeOzelEkibi> mevcutOzelEkipler = [];
    try {
      mevcutSantiyeler = await servisi.getSantiyelerStream(widget.teamId).first;
    } catch (_) {}
    try {
      mevcutOzelEkipler =
          await servisi.getSantiyeOzelEkipleriStream(widget.teamId).first;
    } catch (_) {}

    String seciliSantiyeId = anlasma.santiyeId;
    String seciliSantiyeAdi =
        anlasma.santiyeAdi.isNotEmpty ? anlasma.santiyeAdi : 'Ana Şantiye';
    bool yeniSantiyeOlusturModu = mevcutSantiyeler.isEmpty;

    if (seciliSantiyeId.isEmpty && mevcutSantiyeler.isNotEmpty) {
      final eslesen = mevcutSantiyeler.firstWhere(
        (s) =>
            s.ad.trim().toLowerCase() ==
            seciliSantiyeAdi.trim().toLowerCase(),
        orElse: () => mevcutSantiyeler.first,
      );
      seciliSantiyeId = eslesen.id ?? '';
      seciliSantiyeAdi = eslesen.ad;
    }

    String seciliHedefEkipId = anlasma.hedefOzelEkipId;
    String seciliHedefEkipAdi = anlasma.hedefOzelEkipAdi;

    final santiyeAdiCtrl = TextEditingController(text: seciliSantiyeAdi);
    final ekipAdiCtrl = TextEditingController(
      text:
          anlasma.ekipAdi.isNotEmpty
              ? anlasma.ekipAdi
              : '${InsaatKategorileri.baslikBul(anlasma.brans)} Ekibi',
    );
    final kisiSayisiCtrl = TextEditingController(
      text: (anlasma.ekipKisiSayisi > 1 ? anlasma.ekipKisiSayisi : 4).toString(),
    );
    final birimUcretCtrl = TextEditingController(
      text:
          anlasma.birimUcret > 0
              ? anlasma.birimUcret.toStringAsFixed(0)
              : (ekipProjeyeModu ? '450' : '2200'),
    );
    final miktarCtrl = TextEditingController(
      text:
          anlasma.tahminiIsMiktari > 0
              ? anlasma.tahminiIsMiktari.toStringAsFixed(0)
              : '100',
    );
    final avansCtrl = TextEditingController(
      text:
          anlasma.avansTutari > 0
              ? anlasma.avansTutari.toStringAsFixed(0)
              : '0',
    );
    String seciliUcretTipi =
        anlasma.ucretTipi.isNotEmpty
            ? anlasma.ucretTipi
            : (ekipProjeyeModu ? 'metrekare' : 'gunluk');
    bool yukleniyor = false;

    if (!parentContext.mounted) return;

    await showModalBottomSheet(
      context: parentContext,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (bCtx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.90,
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.viewInsetsOf(context).bottom + 20,
              ),
              child: PanelGlassWidgets.buildModalSheet(
                context: context,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          PanelGlassWidgets.buildIconBadge(
                            context: context,
                            icon:
                                ekipProjeyeModu
                                    ? Icons.domain_add_rounded
                                    : Icons.person_add_alt_1_rounded,
                            accentColor: _themeContrastIcon,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ekipProjeyeModu
                                      ? 'Ekibi Projeye (Şantiyeye) Dahil Et'
                                      : 'İşçiyi Ekibe & Puantaja Ekle',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800,
                                    color:
                                        isDark
                                            ? Colors.white
                                            : const Color(0xFF102A43),
                                  ),
                                ),
                                Text(
                                  '$karsiTarafAd • ${InsaatKategorileri.baslikBul(anlasma.brans)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    color:
                                        isDark ? Colors.white70 : Colors.black54,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => Navigator.pop(bCtx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // MOD SEÇİCİ: EKİBİ PROJEYE DAHİL ET vs İŞÇİYİ EKİBE EKLE
                      Row(
                        children: [
                          Expanded(
                            child: ChoiceChip(
                              label: const Text(
                                'Ekibi Projeye Dahil Et',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              selected: ekipProjeyeModu,
                              onSelected: (_) {
                                setModalState(() => ekipProjeyeModu = true);
                              },
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ChoiceChip(
                              label: const Text(
                                'İşçiyi Ekibe / Kadroya Ekle',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              selected: !ekipProjeyeModu,
                              onSelected: (_) {
                                setModalState(() {
                                  ekipProjeyeModu = false;
                                  seciliUcretTipi = 'gunluk';
                                });
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Bilgilendirme Kutusu
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F7C86).withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFF0F7C86).withValues(alpha: 0.25),
                          ),
                        ),
                        child: Text(
                          ekipProjeyeModu
                              ? '• Taşeron ekip şantiyenize özel hakediş/metraj kartıyla dahil edilir ve puantaj listesine "[${ekipAdiCtrl.text}]" paranteziyle eklenir.'
                              : '• Usta/işçi günlük yevmiyesiyle doğrudan puantaj kadronuza (veya seçtiğiniz kalfa ekibinin içine) dahil edilir.',
                          style: TextStyle(
                            fontSize: 11.5,
                            height: 1.35,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),

                      // 1. HEDEF PROJE / ŞANTİYE SEÇİMİ VEYA YENİ PROJE OLUŞTURMA
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Hedef Proje / Şantiye:',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                          if (mevcutSantiyeler.isNotEmpty)
                            InkWell(
                              onTap: () {
                                setModalState(() {
                                  yeniSantiyeOlusturModu =
                                      !yeniSantiyeOlusturModu;
                                  if (yeniSantiyeOlusturModu) {
                                    seciliSantiyeId = '';
                                    santiyeAdiCtrl.clear();
                                  } else {
                                    seciliSantiyeId =
                                        mevcutSantiyeler.first.id ?? '';
                                    seciliSantiyeAdi =
                                        mevcutSantiyeler.first.ad;
                                    santiyeAdiCtrl.text = seciliSantiyeAdi;
                                  }
                                });
                              },
                              child: Text(
                                yeniSantiyeOlusturModu
                                    ? 'Mevcut Şantiyelerden Seç'
                                    : '+ Yeni Proje / Şantiye Oluştur',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: _themeContrastIcon,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      if (mevcutSantiyeler.isNotEmpty && !yeniSantiyeOlusturModu)
                        PanelGlassWidgets.buildInset(
                          context: context,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 2,
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value:
                                  mevcutSantiyeler.any(
                                        (s) => s.id == seciliSantiyeId,
                                      )
                                      ? seciliSantiyeId
                                      : mevcutSantiyeler.first.id,
                              isExpanded: true,
                              items:
                                  mevcutSantiyeler.map((s) {
                                    return DropdownMenuItem<String>(
                                      value: s.id,
                                      child: Text(
                                        s.ad,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    );
                                  }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  final secilen = mevcutSantiyeler.firstWhere(
                                    (s) => s.id == val,
                                  );
                                  setModalState(() {
                                    seciliSantiyeId = secilen.id ?? '';
                                    seciliSantiyeAdi = secilen.ad;
                                    santiyeAdiCtrl.text = secilen.ad;
                                  });
                                }
                              },
                            ),
                          ),
                        )
                      else
                        PanelGlassWidgets.buildInset(
                          context: context,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          child: TextField(
                            controller: santiyeAdiCtrl,
                            decoration: const InputDecoration(
                              hintText:
                                  'Yeni Proje / Şantiye Adı (Örn: Çankaya Konutları)',
                              border: InputBorder.none,
                            ),
                            onChanged: (v) => seciliSantiyeAdi = v.trim(),
                          ),
                        ),
                      const SizedBox(height: 10),

                      // 2. MODA ÖZEL ALANLAR
                      if (ekipProjeyeModu) ...[
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: ekipAdiCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Taşeron Ekip Adı',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: kisiSayisiCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: const [
                                    SayiFormatlayici(ondalikIzinli: false),
                                  ],
                                  decoration: const InputDecoration(
                                    labelText: 'Kişi Sayısı',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: seciliUcretTipi,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'metrekare',
                                        child: Text('m² Hesabı'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'ton',
                                        child: Text('Ton Hesabı'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'daire',
                                        child: Text('Daire Başı'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'oda',
                                        child: Text('Oda Başı'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'adet',
                                        child: Text('Adet Hesabı'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'gunluk',
                                        child: Text('Günlük Yevmiye'),
                                      ),
                                      DropdownMenuItem(
                                        value: 'goturu',
                                        child: Text('Götürü Paket'),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(
                                          () => seciliUcretTipi = v,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: birimUcretCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: const [SayiFormatlayici()],
                                  decoration: const InputDecoration(
                                    labelText: 'Birim Ücret (₺)',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: miktarCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: const [SayiFormatlayici()],
                                  decoration: const InputDecoration(
                                    labelText: 'Toplam İş Miktarı',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: avansCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: const [SayiFormatlayici()],
                                  decoration: const InputDecoration(
                                    labelText: 'Başlangıç Avansı (₺)',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        // İŞÇİYİ EKİBE / PUANTAJA EKLE MODU
                        if (mevcutOzelEkipler.isNotEmpty) ...[
                          Text(
                            'Dahil Edilecek Kalfa / Taşeron Ekibi (İsteğe Bağlı):',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                          const SizedBox(height: 6),
                          PanelGlassWidgets.buildInset(
                            context: context,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value:
                                    mevcutOzelEkipler.any(
                                          (e) => e.id == seciliHedefEkipId,
                                        )
                                        ? seciliHedefEkipId
                                        : '',
                                isExpanded: true,
                                items: [
                                  const DropdownMenuItem<String>(
                                    value: '',
                                    child: Text(
                                      'Doğrudan Şantiye İşçi Kadrosuna Ekle (Bağımsız Usta)',
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  ...mevcutOzelEkipler.map(
                                    (e) => DropdownMenuItem<String>(
                                      value: e.id,
                                      child: Text(
                                        '[${e.ekipAdi}] (${e.kisiSayisi} Kişi • ${e.santiyeAdi})',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (val) {
                                  setModalState(() {
                                    seciliHedefEkipId = val ?? '';
                                    if (seciliHedefEkipId.isNotEmpty) {
                                      final e = mevcutOzelEkipler.firstWhere(
                                        (x) => x.id == seciliHedefEkipId,
                                      );
                                      seciliHedefEkipAdi = e.ekipAdi;
                                    } else {
                                      seciliHedefEkipAdi = '';
                                    }
                                  });
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: birimUcretCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: const [SayiFormatlayici()],
                                  decoration: const InputDecoration(
                                    labelText: 'Anlaşılan Günlük Yevmiye (₺)',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: avansCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: const [SayiFormatlayici()],
                                  decoration: const InputDecoration(
                                    labelText: 'İşe Giriş Avansı (₺)',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),

                      // SÖZLEŞME PDF KISAYOL BUTONU
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: const Color(0xFFB45309),
                          side: const BorderSide(color: Color(0xFFD97706)),
                          minimumSize: const Size(double.infinity, 42),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(
                          Icons.picture_as_pdf_rounded,
                          size: 17,
                        ),
                        label: const Text(
                          'Anlaşma Şartlarını Düzenle & Noter Sözleşme PDF İndir',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        onPressed: () async {
                          final guncel =
                              await _sozlesmeVeAnlasmaSartlariModalAc(
                                parentContext: context,
                                servisi: servisi,
                                anlasma: anlasma.copyWith(
                                  anlasmaTuru:
                                      ekipProjeyeModu
                                          ? 'ekip_projeye'
                                          : 'isci_ekibe',
                                  santiyeId: seciliSantiyeId,
                                  santiyeAdi:
                                      santiyeAdiCtrl.text.trim().isNotEmpty
                                          ? santiyeAdiCtrl.text.trim()
                                          : seciliSantiyeAdi,
                                ),
                                benimUid: benimUid,
                                benimAd: benimAd,
                              );
                          if (guncel != null) {
                            anlasma = guncel;
                            setModalState(() {});
                          }
                        },
                      ),
                      const SizedBox(height: 10),

                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0F7C86),
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon:
                            yukleniyor
                                ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                                : const Icon(Icons.handshake_rounded),
                        label: Text(
                          yukleniyor
                              ? 'Aktarılıyor...'
                              : (ekipProjeyeModu
                                  ? 'Onayla & Ekibi Projeye Dahil Et'
                                  : 'Onayla & İşçiyi Ekibe Ekle'),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        onPressed:
                            yukleniyor
                                ? null
                                : () async {
                                  setModalState(() => yukleniyor = true);
                                  try {
                                    final double bUcret =
                                        Formatlayici.tryParse(
                                          birimUcretCtrl.text,
                                        ) ??
                                        anlasma.birimUcret;
                                    final double miktar =
                                        Formatlayici.tryParse(
                                          miktarCtrl.text,
                                        ) ??
                                        anlasma.tahminiIsMiktari;
                                    final double avans = Formatlayici.parse(
                                      avansCtrl.text,
                                    );
                                    final int kisi =
                                        ekipProjeyeModu
                                            ? (Formatlayici.intTryParse(
                                                  kisiSayisiCtrl.text,
                                                ) ??
                                                anlasma.ekipKisiSayisi)
                                            : 1;
                                    final String hedefProjeAdi =
                                        santiyeAdiCtrl.text.trim().isNotEmpty
                                            ? santiyeAdiCtrl.text.trim()
                                            : seciliSantiyeAdi;

                                    final guncelAnlasma = anlasma.copyWith(
                                      anlasmaTuru:
                                          ekipProjeyeModu
                                              ? 'ekip_projeye'
                                              : 'isci_ekibe',
                                      ekipAdi:
                                          ekipAdiCtrl.text.trim().isNotEmpty
                                              ? ekipAdiCtrl.text.trim()
                                              : anlasma.ekipAdi,
                                      ekipKisiSayisi: kisi < 1 ? 1 : kisi,
                                      ucretTipi: seciliUcretTipi,
                                      birimUcret: bUcret,
                                      tahminiIsMiktari: miktar,
                                      avansTutari: avans,
                                      hedefOzelEkipId: seciliHedefEkipId,
                                      hedefOzelEkipAdi: seciliHedefEkipAdi,
                                    );

                                    final ozelEkip =
                                        ekipProjeyeModu
                                            ? SantiyeOzelEkibi(
                                              id: '',
                                              ekipAdi: guncelAnlasma.ekipAdi,
                                              brans: guncelAnlasma.brans,
                                              ekipBasiAd: karsiTarafAd,
                                              ekipBasiTelefon:
                                                  karsiTarafTelefon,
                                              ekipBasiUid: karsiTarafUid,
                                              santiyeId: seciliSantiyeId,
                                              santiyeAdi: hedefProjeAdi,
                                              kisiSayisi:
                                                  guncelAnlasma.ekipKisiSayisi <
                                                          2
                                                      ? 2
                                                      : guncelAnlasma
                                                          .ekipKisiSayisi,
                                              anlasmaTipi:
                                                  guncelAnlasma.ucretTipi,
                                              isBirimi:
                                                  guncelAnlasma
                                                          .isBirimi
                                                          .isNotEmpty
                                                      ? guncelAnlasma.isBirimi
                                                      : guncelAnlasma
                                                          .birimMetni,
                                              birimUcret:
                                                  guncelAnlasma.birimUcret,
                                              toplamAnlasmaMiktari:
                                                  guncelAnlasma.ucretTipi ==
                                                          'goturu'
                                                      ? 100
                                                      : guncelAnlasma
                                                          .tahminiIsMiktari,
                                              olusturulmaTarihi: DateTime.now(),
                                            )
                                            : null;

                                    await servisi.pazarAnlasmasiniEkibeDahilEt(
                                      isverenTeamId: widget.teamId,
                                      uyeUid: karsiTarafUid,
                                      uyeAd: karsiTarafAd,
                                      uyeTelefon: karsiTarafTelefon,
                                      ozelEkip: ozelEkip,
                                      anlasma: guncelAnlasma,
                                      hedefSantiyeId: seciliSantiyeId,
                                      hedefSantiyeAdi: hedefProjeAdi,
                                    );

                                    if (bCtx.mounted) Navigator.pop(bCtx);
                                    onTamamlandi();
                                    if (parentContext.mounted) {
                                      ScaffoldMessenger.of(
                                        parentContext,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            ekipProjeyeModu
                                                ? '"${guncelAnlasma.ekipAdi}" ekibi "$hedefProjeAdi" projesine dahil edildi!'
                                                : '$karsiTarafAd ${seciliHedefEkipAdi.isNotEmpty ? "[$seciliHedefEkipAdi] ekibine ve " : ""}işçi kadronuza eklendi!',
                                          ),
                                          backgroundColor: const Color(
                                            0xFF0F7C86,
                                          ),
                                        ),
                                      );
                                    }
                                    widget.onEkibeAktarildi?.call();
                                  } catch (e) {
                                    setModalState(() => yukleniyor = false);
                                    if (parentContext.mounted) {
                                      ScaffoldMessenger.of(
                                        parentContext,
                                      ).showSnackBar(
                                        SnackBar(
                                          content: Text('Hata oluştu: $e'),
                                        ),
                                      );
                                    }
                                  }
                                },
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

  Future<void> _mesajGonderTrigger({
    required String text,
    required PazarAnlasmaTeklifi anlasma,
    required FirestoreServisi servisi,
    required String benimUid,
    required String benimAd,
    required TextEditingController msgCtrl,
    required StateSetter setModalState,
    required ScrollController scrollCtrl,
  }) async {
    final temiz = text.trim();
    if (temiz.isEmpty) return;
    msgCtrl.clear();

    // Küfür & Argo Sansürü ve Admin İhbarı
    final guvenliMesaj = await KufurFiltreServisi.sansurleVeBildir(
      metin: temiz,
      kaynak: 'Pazar Mesajlaşması',
      kullaniciUid: benimUid,
      kullaniciAd: benimAd,
    );

    final guncelMesajlar = [
      ...anlasma.mesajlar,
      {
        'gonderenUid': benimUid,
        'gonderenAd': benimAd,
        'mesaj': guvenliMesaj,
        'tarih': DateTime.now().toIso8601String(),
      },
    ];

    anlasma.mesajlar.add({
      'gonderenUid': benimUid,
      'gonderenAd': benimAd,
      'mesaj': guvenliMesaj,
      'tarih': DateTime.now().toIso8601String(),
    });
    setModalState(() {});

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scrollCtrl.hasClients) {
        scrollCtrl.animateTo(
          scrollCtrl.position.maxScrollExtent + 50,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });

    final guncel = anlasma.copyWith(
      mesajlar: guncelMesajlar,
      guncellenmeTarihi: DateTime.now(),
    );

    await servisi.pazarAnlasmasiKaydetVeyaGuncelle(guncel);
  }

  /// Yeni İletişim & Teklif Başlatma Modalı
  Future<void> _iletisimVeAnlasmaTeklifiModalAc({
    required BuildContext context,
    required FirestoreServisi servisi,
    required String benimUid,
    required String benimAd,
    required String benimTelefon,
    required SantiyePazarIlani ilan,
    KullaniciSahaProfili? benimProfil,
  }) async {

    final ekipAdiCtrl = TextEditingController(
      text: _bransdanEkipAdiUret(ilan.brans, ilan.arananSeviye),
    );
    final ucretCtrl = TextEditingController(
      text: ilan.ucretTutari > 0 ? ilan.ucretTutari.toStringAsFixed(0) : '400',
    );
    final miktarCtrl = TextEditingController(
      text:
          ilan.tahminiMetrajVeyaGun.isNotEmpty
              ? ilan.tahminiMetrajVeyaGun
              : '20',
    );
    final kisiSayisiCtrl = TextEditingController(
      text: ilan.ekipKisiSayisi.toString(),
    );
    final mesajCtrl = TextEditingController();
    String seciliUcretTipi =
        ilan.ucretTipi == 'teklife_acik' ? 'metrekare' : ilan.ucretTipi;
    String seciliSantiyeId = '';
    String seciliSantiyeAdi = 'Ana Şantiye';
    bool gonderiliyor = false;

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.88,
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.viewInsetsOf(context).bottom + 20,
              ),
              child: PanelGlassWidgets.buildModalSheet(
                context: context,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          PanelGlassWidgets.buildIconBadge(
                            context: context,
                            icon: Icons.chat_bubble_outline_rounded,
                            accentColor: _themeContrastIcon,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Mesaj & Teklif Gönder',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color:
                                    isDark
                                        ? Colors.white
                                        : const Color(0xFF102A43),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: Icon(Icons.close_rounded, size: 20),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.all(10),
                        child: Text(
                          '${ilan.olusturanAd} • ${ilan.baslik}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        child: TextField(
                          controller: ekipAdiCtrl,
                          decoration: InputDecoration(
                            labelText: 'Ekip / İş Başlığı',
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            child: PanelGlassWidgets.buildInset(
                              context: context,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 2,
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: seciliUcretTipi,
                                  isExpanded: true,
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'metrekare',
                                      child: Text('m² Metraj Hesabı'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'oda',
                                      child: Text('Oda Bazlı (Sıva/Boya)'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'gunluk',
                                      child: Text('Günlük Yevmiyeli'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'adet',
                                      child: Text('Adet / Parça Montaj'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'daire',
                                      child: Text('Daire / Bölüm'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'ton',
                                      child: Text('Ton Bazlı (Demir)'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'goturu',
                                      child: Text('Götürü Paket'),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setModalState(() => seciliUcretTipi = v);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: PanelGlassWidgets.buildInset(
                              context: context,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 2,
                              ),
                              child: TextField(
                                controller: ucretCtrl,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                inputFormatters: const [SayiFormatlayici()],
                                decoration: InputDecoration(
                                  labelText:
                                      seciliUcretTipi == 'metrekare'
                                          ? 'm² Ücreti (₺)'
                                          : (seciliUcretTipi == 'oda'
                                              ? 'Oda Başı (₺)'
                                              : (seciliUcretTipi == 'gunluk'
                                                  ? 'Günlük Yevmiye (₺)'
                                                  : (seciliUcretTipi == 'adet'
                                                      ? 'Adet Fiyatı (₺)'
                                                      : (seciliUcretTipi == 'daire'
                                                          ? 'Daire Başı (₺)'
                                                          : (seciliUcretTipi == 'ton'
                                                              ? 'Ton Fiyatı (₺)'
                                                              : 'Toplam Paket ₺'))))),
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // İkinci Satır: Miktar ve Kişi Sayısı
                      Row(
                        children: [
                          if (seciliUcretTipi != 'gunluk' && seciliUcretTipi != 'goturu') ...[
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: miktarCtrl,
                                  keyboardType: const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  inputFormatters: const [SayiFormatlayici()],
                                  decoration: InputDecoration(
                                    labelText: seciliUcretTipi == 'oda'
                                        ? 'Toplam Oda Sayısı (Örn: 20)'
                                        : (seciliUcretTipi == 'metrekare'
                                            ? 'Toplam Metraj (m²)'
                                            : (seciliUcretTipi == 'adet'
                                                ? 'Toplam Adet'
                                                : (seciliUcretTipi == 'daire'
                                                    ? 'Toplam Daire'
                                                    : 'Toplam Ton'))),
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                          ],
                          Expanded(
                            child: PanelGlassWidgets.buildInset(
                              context: context,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 2,
                              ),
                              child: TextField(
                                controller: kisiSayisiCtrl,
                                keyboardType: TextInputType.number,
                                inputFormatters: const [
                                  SayiFormatlayici(ondalikIzinli: false),
                                ],
                                decoration: const InputDecoration(
                                  labelText: 'Ekip Kişi Sayısı',
                                  border: InputBorder.none,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (seciliUcretTipi == 'gunluk') ...[
                        const SizedBox(height: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: const [
                              Icon(Icons.info_outline_rounded, size: 14, color: Color(0xFF10B981)),
                              SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Günlük anlaşmalarda metraj hesabı yapılmaz; çalışılan gün x günlük yevmiye şeklinde hakediş hesaplanır.',
                                  style: TextStyle(fontSize: 10.5, color: Color(0xFF065F46)),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),

                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: TextField(
                          controller: mesajCtrl,
                          maxLines: 3,
                          decoration: InputDecoration(
                            labelText: 'İlan Sahibine Mesajınız...',
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _themePrimary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon:
                            gonderiliyor
                                ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                                : Icon(Icons.send_rounded),
                        label: Text(
                          'Mesajı & Teklifi Gönder',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        onPressed:
                            gonderiliyor
                                ? null
                                : () async {
                                  if (mesajCtrl.text.trim().isEmpty) return;
                                  setModalState(() => gonderiliyor = true);

                                  final ucret = Formatlayici.parse(
                                    ucretCtrl.text,
                                  );
                                  final miktar =
                                      Formatlayici.tryParse(miktarCtrl.text) ??
                                      1.0;
                                  final kisi =
                                      Formatlayici.intTryParse(
                                        kisiSayisiCtrl.text,
                                      ) ??
                                      1;
                                  final anlasmaId =
                                      'anlasma_${DateTime.now().millisecondsSinceEpoch}';

                                  final guvenliIlkMesaj =
                                      await KufurFiltreServisi.sansurleVeBildir(
                                        metin: mesajCtrl.text.trim(),
                                        kaynak: 'Pazar İlk Teklif Mesajı',
                                        kullaniciUid: benimUid,
                                        kullaniciAd: benimAd,
                                      );

                                  String birim = 'm²';
                                  if (seciliUcretTipi == 'oda') {
                                    birim = 'Oda';
                                  } else if (seciliUcretTipi == 'adet') {
                                    birim = 'Adet';
                                  } else if (seciliUcretTipi == 'daire') {
                                    birim = 'Daire';
                                  } else if (seciliUcretTipi == 'ton') {
                                    birim = 'Ton';
                                  } else if (seciliUcretTipi == 'gunluk') {
                                    birim = 'Gün';
                                  } else if (seciliUcretTipi == 'goturu') {
                                    birim = '%';
                                  }

                                  final yeniAnlasma = PazarAnlasmaTeklifi(
                                    id: anlasmaId,
                                    ilanId: ilan.id,
                                    ilanBaslik: ilan.baslik,
                                    gonderenUid: benimUid,
                                    gonderenAd: benimAd,
                                    gonderenTelefon: benimTelefon,
                                    gonderenTeamId: widget.teamId,
                                    aliciUid: ilan.olusturanUid,
                                    aliciAd: ilan.olusturanAd,
                                    aliciTelefon: ilan.telefon,
                                    brans: ilan.brans,
                                    ekipAdi:
                                        ekipAdiCtrl.text.trim().isEmpty
                                            ? 'Özel Ekip'
                                            : ekipAdiCtrl.text.trim(),
                                    santiyeId: seciliSantiyeId,
                                    santiyeAdi: seciliSantiyeAdi,
                                    ucretTipi: seciliUcretTipi,
                                    isBirimi: birim,
                                    birimUcret: ucret,
                                    tahminiIsMiktari: seciliUcretTipi == 'gunluk' ? 1 : miktar,
                                    ekipKisiSayisi: kisi,
                                    durum: 'bekliyor',
                                    mesajlar: [
                                      {
                                        'gonderenUid': benimUid,
                                        'gonderenAd': benimAd,
                                        'mesaj': guvenliIlkMesaj,
                                        'tarih':
                                            DateTime.now().toIso8601String(),
                                      },
                                    ],
                                    guncellenmeTarihi: DateTime.now(),
                                  );

                                  await servisi
                                      .pazarAnlasmasiKaydetVeyaGuncelle(
                                        yeniAnlasma,
                                      );
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  setState(() {
                                    _seciliSekme = 1;
                                    _profilAltSekme =
                                        2; // Profilim -> Mesajlarım sekmesine geç
                                  });

                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          '${ilan.olusturanAd} kullanıcısına mesajınız iletildi!',
                                        ),
                                        backgroundColor: const Color(
                                          0xFF0F7C86,
                                        ),
                                      ),
                                    );
                                  }
                                },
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

  String _bransdanEkipAdiUret(String brans, String arananSeviye) {
    final b = brans.toLowerCase();
    if (arananSeviye == 'normal_isci') return 'Genel Saha İşçisi ($brans)';
    if (b.contains('kalıp') && b.contains('demir')) {
      return 'Kalıp & Demir Ekibi';
    }
    if (b.contains('kalıp')) return 'Kalıpçı Ekibi';
    if (b.contains('demir')) return 'Demirci Ekibi';
    if (b.contains('sıva') || b.contains('alçı')) return 'Sıvacı Ekibi';
    if (b.contains('boya')) return 'Boya Ekibi';
    if (b.contains('seramik') || b.contains('fayans')) return 'Seramik Ekibi';
    if (b.contains('elektrik')) return 'Elektrik Ekibi';
    return '$brans Ekibi';
  }

  /// Alarm Kurma Modalı (Overflow-free)
  Future<void> _ilanAlarmiModalAc({
    required BuildContext context,
    required FirestoreServisi servisi,
    required List<PazarIlanAlarmi> mevcutAlarmlar,
  }) async {
    final ilAdlari = [
      'Tüm Türkiye',
      ...TurkiyeIlIlce.iller.map((e) => e['il'] as String),
    ];
    String seciliSehir = _seciliSehir;
    String seciliSeviye = _seciliSeviyeFiltre;
    String seciliUcret = _seciliUcretTipiFiltre;
    final kelimeCtrl = TextEditingController(text: _aramaMetni);

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return Container(
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.viewInsetsOf(context).bottom + 20,
              ),
              child: PanelGlassWidgets.buildModalSheet(
                context: context,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        PanelGlassWidgets.buildIconBadge(
                          context: context,
                          icon: Icons.notifications_active_rounded,
                          accentColor: _themeContrastIcon,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Benzer İlan Bildirim Alarmı',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color:
                                  isDark
                                      ? Colors.white
                                      : const Color(0xFF102A43),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    PanelGlassWidgets.buildInset(
                      context: context,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      child: TextField(
                        controller: kelimeCtrl,
                        decoration: InputDecoration(
                          hintText:
                              'Aranacak kelime (Örn: Sadece Kalıp, Sıvacı)',
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    PanelGlassWidgets.buildInset(
                      context: context,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 2,
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: seciliSehir,
                          isExpanded: true,
                          items:
                              ilAdlari
                                  .map(
                                    (il) => DropdownMenuItem(
                                      value: il,
                                      child: Text(
                                        il,
                                        style: TextStyle(fontSize: 13),
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged: (v) {
                            if (v != null) setModalState(() => seciliSehir = v);
                          },
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _themePrimary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: () async {
                        final yeniAlarm = PazarIlanAlarmi(
                          id: 'alarm_${DateTime.now().millisecondsSinceEpoch}',
                          anahtarKelime: kelimeCtrl.text.trim(),
                          sehir: seciliSehir,
                          arananSeviye: seciliSeviye,
                          ucretTipi: seciliUcret,
                        );
                        await servisi.ilanAlarmlariniKaydet([
                          ...mevcutAlarmlar,
                          yeniAlarm,
                        ]);
                        if (ctx.mounted) Navigator.pop(ctx);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                'İlan bildirimi alarmı kaydedildi!',
                              ),
                            ),
                          );
                        }
                      },
                      child: Text(
                        'Alarmı Kur',
                        style: TextStyle(fontWeight: FontWeight.w800),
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

  /// YENİ İLAN YAYINLAMA MODALI (4 Persona Destekli & Küçük Ekran Overflow Korumalı)
  Future<void> _yeniIlanDialogAc(
    BuildContext context,
    FirestoreServisi servisi,
    KullaniciSahaProfili profil,
    String kullaniciAd, {
    List<SantiyePazarIlani> mevcutIlanlar = const [],
  }) async {
    final baslikCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController();
    final tahminiMiktarCtrl = TextEditingController(text: '3.000 m²');
    final ucretTutariCtrl = TextEditingController(text: '450');
    final telefonCtrl = TextEditingController(text: profil.telefon);
    final ekipKisiCtrl = TextEditingController(text: '6');
    final sirketAdiCtrl = TextEditingController(text: profil.sirketAdi);
    final makineKapasiteCtrl = TextEditingController();
    final webSitesiCtrl = TextEditingController(text: profil.webSitesi);
    final yapiDetayiCtrl = TextEditingController();
    final isSuresiCtrl = TextEditingController(text: '45 İş Günü');
    final ekipKadroCtrl = TextEditingController();
    final mesaiPolitikasiCtrl = TextEditingController(
      text: 'Mesai + Pazar Çift Yevmiye',
    );
    final kampanyaCtrl = TextEditingController();
    final fiyatListesiCtrl = TextEditingController();
    final List<String> fotograflar = List<String>.from(profil.fotograflar);

    // İşverenin şantiyelerini yükle (Müteahhit projeye ilan bağlayabilsin)
    List<Santiye> mevcutSantiyeler = [];
    if (widget.teamId.isNotEmpty) {
      try {
        mevcutSantiyeler =
            await servisi.getSantiyelerStream(widget.teamId).first;
      } catch (_) {}
    }
    String seciliBagliSantiyeId = '';
    String seciliBagliSantiyeAdi = '';

    int seciliIlanSuresiGun = 3;
    bool oneCikarildiMi = false;
    bool fotoYukleniyor = false;

    final limitDurumu = KullaniciIlanLimitServisi.limitHesapla(mevcutIlanlar);

    // 0: Müteahhit (Projeye Ekip/Usta Arıyorum)
    // 3: Kalfa / Ekip Başı (Ekibime İşçi/Usta Arıyorum)
    // 1: Usta / Ekip (İş Arıyorum)
    // 2: Firma / Tedarikçi (Reklam & Şirket Vitrini)
    int seciliMod =
        profil.kullaniciTipi == KullaniciRolu.muteahhit
            ? 0
            : (profil.kullaniciTipi == KullaniciRolu.taseronKalfa ? 3 : 1);

    String seciliInsaatKategorisi = 'kalip_demir';
    String seciliArananTur = seciliMod == 3 ? 'usta' : 'ekip';
    String seciliProjeTipi = 'konut';
    String seciliSgkDurumu = 'sgk_yapilacak';
    String seciliAletDurumu = 'santiyeden';
    String seciliOdemePeriyodu = 'haftalik';
    String seciliOdemeYontemi = 'nakit_havale';
    String seciliSozlesmeTipi = 'resmi_taseron';
    String seciliMusaitlik = 'hemen_bosta';
    String seciliFirmaTuru = 'taseron_firma';
    String seciliHizmetBolgesi = 'Bölgesel (Çevre İller)';
    String seciliBaslamaTarihi = 'hemen';
    String seciliDeneyim = '3-5 Yıl';
    String seciliSehir = profil.sehir.isNotEmpty ? profil.sehir : 'İstanbul';
    String seciliIlce = '';
    String ucretTipi = seciliMod == 3 ? 'gunluk' : 'metrekare';

    bool konaklamaVarMi = true;
    bool yemekVarMi = true;
    bool ulasimServisVarMi = true;
    bool isgKkdSaglanacakMi = true;
    bool fazlaMesaiVarMi = true;
    bool avansImkaniVarMi = true;
    bool belgeGerekliMi = false;
    bool faturaGerekliMi = false;
    bool teminatKesintisiVarMi = false;
    bool kurumsalFaturaVarMi = true;
    bool acilMi = false;
    bool sehirDisinaGiderMi = true;
    bool kaydediliyor = false;

    final Set<String> seciliEkipmanlar = {'Kendi El Aletleri Tam'};
    final Set<String> seciliSertifikalar = {'SGK Girişine Uygun'};

    final ilAdlari = TurkiyeIlIlce.iller.map((e) => e['il'] as String).toList();
    List<String> aktifIlceler() {
      final ilMap = TurkiyeIlIlce.iller.firstWhere(
        (e) => e['il'] == seciliSehir,
        orElse: () => {'ilceler': <String>[]},
      );
      return List<String>.from(ilMap['ilceler'] as List? ?? const []);
    }

    void baslikOnerisiUret(StateSetter setModalState) {
      final katBaslik = InsaatKategorileri.kategoriAdi(seciliInsaatKategorisi);
      final ilIlce =
          seciliIlce.isNotEmpty ? '$seciliSehir/$seciliIlce' : seciliSehir;
      if (seciliMod == 0) {
        if (seciliArananTur == 'normal_isci' ||
            seciliInsaatKategorisi == 'duz_isci') {
          baslikCtrl.text =
              '$ilIlce Projesine Günlük Yevmiyeli Saha İşçisi Aranıyor';
        } else if (seciliArananTur == 'ekip') {
          baslikCtrl.text =
              '$ilIlce Projesine Sözleşmeli $katBaslik Ekibi Aranıyor';
        } else {
          baslikCtrl.text =
              '$ilIlce Şantiyemize Deneyimli $katBaslik Ustası Aranıyor';
        }
      } else if (seciliMod == 3) {
        baslikCtrl.text =
            '$ilIlce Şantiyemizdeki $katBaslik Ekibimize Usta / İşçi Aranıyor';
      } else if (seciliMod == 1) {
        if (seciliArananTur == 'ekip') {
          baslikCtrl.text =
              '${ekipKisiCtrl.text} Kişilik Hazır $katBaslik Ekibi (Proje Arıyoruz)';
        } else if (seciliArananTur == 'normal_isci') {
          baslikCtrl.text =
              '$ilIlce Genelinde Şantiyede Çalışacak Düz İşçi (İş Arıyorum)';
        } else {
          baslikCtrl.text =
              '$seciliDeneyim Tecrübeli $katBaslik Ustası (İş Arıyorum)';
        }
      } else {
        final sirket =
            sirketAdiCtrl.text.trim().isNotEmpty
                ? sirketAdiCtrl.text.trim()
                : 'Kurumsal Firmamız';
        baslikCtrl.text = '$sirket • $katBaslik & Tedarik / Kiralama';
      }
      setModalState(() {});
    }

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final ilceListesi = aktifIlceler();

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.92,
              ),
              padding: EdgeInsets.fromLTRB(
                14,
                14,
                14,
                MediaQuery.viewInsetsOf(context).bottom + 18,
              ),
              child: PanelGlassWidgets.buildModalSheet(
                context: context,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ÜST BAR
                      Row(
                        children: [
                          PanelGlassWidgets.buildIconBadge(
                            context: context,
                            icon: Icons.add_business_rounded,
                            accentColor: _themeContrastIcon,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Yeni Pazar İlanı Oluştur',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color:
                                    isDark
                                        ? Colors.white
                                        : const Color(0xFF102A43),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // İlan Hakları & Limit Durumu Kartı
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: (limitDurumu.yayinlayabilirMi
                                  ? const Color(0xFF0F7C86)
                                  : Colors.red)
                              .withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: (limitDurumu.yayinlayabilirMi
                                    ? const Color(0xFF0F7C86)
                                    : Colors.red)
                                .withValues(alpha: 0.25),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              limitDurumu.yayinlayabilirMi
                                  ? Icons.assignment_turned_in_rounded
                                  : Icons.warning_amber_rounded,
                              size: 18,
                              color:
                                  limitDurumu.yayinlayabilirMi
                                      ? const Color(0xFF0F7C86)
                                      : Colors.red,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'İlan Haklarınız: Haftalık ${limitDurumu.kalanHaftalikHak}/1 • Aylık ${limitDurumu.kalanAylikHak}/4',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          limitDurumu.yayinlayabilirMi
                                              ? const Color(0xFF0F7C86)
                                              : Colors.red,
                                    ),
                                  ),
                                  Text(
                                    limitDurumu.yayinlayabilirMi
                                        ? 'İlan amacınızı seçerek müteahhit, kalfa, usta veya firma ilanı açabilirsiniz.'
                                        : (limitDurumu.engelMesaji ??
                                            'Kota doldu.'),
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      color:
                                          isDark
                                              ? Colors.white60
                                              : Colors.black54,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      // 4 PERSONA İLAN AMACI SEÇİCİ (2x2 Grid - Küçük ekranlarda asla taşmaz!)
                      Text(
                        'İlan Veren Rolü & İlan Amacı Seçin',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _themeContrastIcon,
                        ),
                      ),
                      const SizedBox(height: 6),
                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.all(6),
                        child: Column(
                          children: [
                            Row(
                              children: [
                                _buildModTabItem(
                                  label: 'Projeme Ekip Ara',
                                  subLabel: 'Müteahhit / İşveren',
                                  icon: Icons.apartment_rounded,
                                  selected: seciliMod == 0,
                                  onTap: () {
                                    setModalState(() {
                                      seciliMod = 0;
                                      seciliArananTur = 'ekip';
                                      ucretTipi = 'metrekare';
                                      baslikOnerisiUret(setModalState);
                                    });
                                  },
                                ),
                                const SizedBox(width: 6),
                                _buildModTabItem(
                                  label: 'Ekibime İşçi Ara',
                                  subLabel: 'Kalfa / Ekip Başı',
                                  icon: Icons.groups_rounded,
                                  selected: seciliMod == 3,
                                  onTap: () {
                                    setModalState(() {
                                      seciliMod = 3;
                                      seciliArananTur = 'usta';
                                      ucretTipi = 'gunluk';
                                      ucretTutariCtrl.text = '2500';
                                      ekipKisiCtrl.text = '2';
                                      baslikOnerisiUret(setModalState);
                                    });
                                  },
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                _buildModTabItem(
                                  label: 'İş / Proje Arıyorum',
                                  subLabel: 'Usta & Hazır Ekip',
                                  icon: Icons.handyman_rounded,
                                  selected: seciliMod == 1,
                                  onTap: () {
                                    setModalState(() {
                                      seciliMod = 1;
                                      baslikOnerisiUret(setModalState);
                                    });
                                  },
                                ),
                                const SizedBox(width: 6),
                                _buildModTabItem(
                                  label: 'Firma & Tedarik',
                                  subLabel: 'Reklam & Kiralama',
                                  icon: Icons.domain_rounded,
                                  selected: seciliMod == 2,
                                  onTap: () {
                                    setModalState(() {
                                      seciliMod = 2;
                                      baslikOnerisiUret(setModalState);
                                    });
                                  },
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // PERSONAYA GÖRE ALT SEÇİM
                      if (seciliMod == 0 || seciliMod == 3) ...[
                        Text(
                          seciliMod == 0
                              ? 'Projeniz İçin Kimi Arıyorsunuz?'
                              : 'Ekibinize Hangi Kadroyu Arıyorsunuz?',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _themeContrastIcon,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            if (seciliMod == 0)
                              _buildFilterChoiceChip(
                                icon: Icons.groups_rounded,
                                label: 'Taşeron / Usta Ekibi',
                                selected: seciliArananTur == 'ekip',
                                onTap:
                                    () => setModalState(() {
                                      seciliArananTur = 'ekip';
                                      ucretTipi = 'metrekare';
                                      baslikOnerisiUret(setModalState);
                                    }),
                              ),
                            _buildFilterChoiceChip(
                              icon: Icons.handyman_rounded,
                              label: 'Kıdemli Usta / Kalfa',
                              selected: seciliArananTur == 'usta',
                              onTap:
                                  () => setModalState(() {
                                    seciliArananTur = 'usta';
                                    ucretTipi = 'gunluk';
                                    baslikOnerisiUret(setModalState);
                                  }),
                            ),
                            _buildFilterChoiceChip(
                              icon: Icons.engineering_rounded,
                              label: 'Saha Düz İşçi / Yevmiyeci',
                              selected: seciliArananTur == 'normal_isci',
                              onTap:
                                  () => setModalState(() {
                                    seciliArananTur = 'normal_isci';
                                    seciliInsaatKategorisi = 'duz_isci';
                                    ucretTipi = 'gunluk';
                                    baslikOnerisiUret(setModalState);
                                  }),
                            ),
                            _buildFilterChoiceChip(
                              icon: Icons.agriculture_rounded,
                              label: 'Makine / Vinç Operatörü',
                              selected: seciliArananTur == 'operator',
                              onTap:
                                  () => setModalState(() {
                                    seciliArananTur = 'operator';
                                    seciliInsaatKategorisi = 'operator';
                                    baslikOnerisiUret(setModalState);
                                  }),
                            ),
                          ],
                        ),
                      ] else if (seciliMod == 1) ...[
                        Text(
                          'Çalışma Şekliniz / Statünüz',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _themeContrastIcon,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _buildFilterChoiceChip(
                              icon: Icons.handyman_rounded,
                              label: 'Bireysel Kıdemli Usta',
                              selected: seciliArananTur == 'usta',
                              onTap:
                                  () => setModalState(() {
                                    seciliArananTur = 'usta';
                                    ekipKisiCtrl.text = '1';
                                    ucretTipi = 'gunluk';
                                    baslikOnerisiUret(setModalState);
                                  }),
                            ),
                            _buildFilterChoiceChip(
                              icon: Icons.groups_rounded,
                              label: 'Hazır Taşeron Ekip (Ekip Başı)',
                              selected: seciliArananTur == 'ekip',
                              onTap:
                                  () => setModalState(() {
                                    seciliArananTur = 'ekip';
                                    if (ekipKisiCtrl.text == '1') {
                                      ekipKisiCtrl.text = '6';
                                    }
                                    ucretTipi = 'metrekare';
                                    baslikOnerisiUret(setModalState);
                                  }),
                            ),
                            _buildFilterChoiceChip(
                              icon: Icons.engineering_rounded,
                              label: 'Genel Şantiye Düz İşçisi',
                              selected: seciliArananTur == 'normal_isci',
                              onTap:
                                  () => setModalState(() {
                                    seciliArananTur = 'normal_isci';
                                    seciliInsaatKategorisi = 'duz_isci';
                                    ekipKisiCtrl.text = '1';
                                    ucretTipi = 'gunluk';
                                    baslikOnerisiUret(setModalState);
                                  }),
                            ),
                            _buildFilterChoiceChip(
                              icon: Icons.agriculture_rounded,
                              label: 'İş Makinesi / Vinç Operatörü',
                              selected: seciliArananTur == 'operator',
                              onTap:
                                  () => setModalState(() {
                                    seciliArananTur = 'operator';
                                    seciliInsaatKategorisi = 'operator';
                                    ekipKisiCtrl.text = '1';
                                    baslikOnerisiUret(setModalState);
                                  }),
                            ),
                          ],
                        ),
                      ] else if (seciliMod == 2) ...[
                        Text(
                          'Firma Faaliyet & Reklam Alanı',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _themeContrastIcon,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            _buildFilterChoiceChip(
                              icon: Icons.business_rounded,
                              label: 'Taşeron & Uygulama Firması',
                              selected: seciliFirmaTuru == 'taseron_firma',
                              onTap:
                                  () => setModalState(
                                    () => seciliFirmaTuru = 'taseron_firma',
                                  ),
                            ),
                            _buildFilterChoiceChip(
                              icon: Icons.local_shipping_rounded,
                              label: 'Beton / Demir / Yapı Market',
                              selected: seciliFirmaTuru == 'tedarikci_malzeme',
                              onTap:
                                  () => setModalState(() {
                                    seciliFirmaTuru = 'tedarikci_malzeme';
                                    seciliInsaatKategorisi =
                                        'hazir_beton_demir';
                                    baslikOnerisiUret(setModalState);
                                  }),
                            ),
                            _buildFilterChoiceChip(
                              icon: Icons.view_headline_rounded,
                              label: 'İskele & Kalıp Kiralama',
                              selected:
                                  seciliFirmaTuru == 'iskele_kalip_kiralama',
                              onTap:
                                  () => setModalState(() {
                                    seciliFirmaTuru = 'iskele_kalip_kiralama';
                                    seciliInsaatKategorisi = 'iskele';
                                    baslikOnerisiUret(setModalState);
                                  }),
                            ),
                            _buildFilterChoiceChip(
                              icon: Icons.agriculture_rounded,
                              label: 'Kiralık Vinç & İş Makinesi',
                              selected: seciliFirmaTuru == 'is_makinesi_vinc',
                              onTap:
                                  () => setModalState(() {
                                    seciliFirmaTuru = 'is_makinesi_vinc';
                                    seciliInsaatKategorisi =
                                        'kiralik_vinc_makine';
                                    baslikOnerisiUret(setModalState);
                                  }),
                            ),
                            _buildFilterChoiceChip(
                              icon: Icons.architecture_rounded,
                              label: 'Mühendislik & İSG / OSGB',
                              selected: seciliFirmaTuru == 'muhendislik_osgb',
                              onTap:
                                  () => setModalState(() {
                                    seciliFirmaTuru = 'muhendislik_osgb';
                                    seciliInsaatKategorisi =
                                        'muhendislik_mimari';
                                    baslikOnerisiUret(setModalState);
                                  }),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 12),

                      // İNŞAAT BRANŞI / KATEGORİSİ
                      Text(
                        'İnşaat İş Kolu / Branş Kategorisi',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: _themeContrastIcon,
                        ),
                      ),
                      const SizedBox(height: 6),
                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: seciliInsaatKategorisi,
                            isExpanded: true,
                            items:
                                InsaatKategorileri.tumu
                                    .map(
                                      (k) => DropdownMenuItem(
                                        value: k['id'] as String,
                                        child: Row(
                                          children: [
                                            Icon(
                                              k['ikon'] as IconData,
                                              size: 16,
                                              color: _themeContrastIcon,
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                k['baslik'] as String,
                                                overflow: TextOverflow.ellipsis,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    )
                                    .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setModalState(() {
                                  seciliInsaatKategorisi = v;
                                  baslikOnerisiUret(setModalState);
                                });
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // İL VE İLÇE SEÇİMİ (Tüm modlar için aktif!)
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Şehir / İl',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                PanelGlassWidgets.buildInset(
                                  context: context,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 2,
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: seciliSehir,
                                      isExpanded: true,
                                      items:
                                          ilAdlari
                                              .map(
                                                (il) => DropdownMenuItem(
                                                  value: il,
                                                  child: Text(
                                                    il,
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                    style: const TextStyle(
                                                      fontSize: 12.5,
                                                    ),
                                                  ),
                                                ),
                                              )
                                              .toList(),
                                      onChanged: (v) {
                                        if (v != null) {
                                          setModalState(() {
                                            seciliSehir = v;
                                            seciliIlce = '';
                                            baslikOnerisiUret(setModalState);
                                          });
                                        }
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'İlçe (Opsiyonel)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                PanelGlassWidgets.buildInset(
                                  context: context,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 2,
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value:
                                          ilceListesi.contains(seciliIlce)
                                              ? seciliIlce
                                              : '',
                                      isExpanded: true,
                                      items: [
                                        const DropdownMenuItem(
                                          value: '',
                                          child: Text(
                                            'Tüm İlçeler',
                                            style: TextStyle(fontSize: 12.5),
                                          ),
                                        ),
                                        ...ilceListesi.map(
                                          (ilce) => DropdownMenuItem(
                                            value: ilce,
                                            child: Text(
                                              ilce,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontSize: 12.5,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                      onChanged: (v) {
                                        setModalState(() {
                                          seciliIlce = v ?? '';
                                          baslikOnerisiUret(setModalState);
                                        });
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // MÜTEAHHİT (MOD 0) ÖZEL PROJE & SÖZLEŞME ALANLARI
                      if (seciliMod == 0) ...[
                        if (mevcutSantiyeler.isNotEmpty) ...[
                          const Text(
                            'İlanın Bağlı Olduğu Şantiye / Projeniz (Opsiyonel)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          PanelGlassWidgets.buildInset(
                            context: context,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 2,
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value:
                                    mevcutSantiyeler.any(
                                          (s) => s.id == seciliBagliSantiyeId,
                                        )
                                        ? seciliBagliSantiyeId
                                        : '',
                                isExpanded: true,
                                items: [
                                  const DropdownMenuItem(
                                    value: '',
                                    child: Text(
                                      'Bağlı Şantiye Seçilmedi (Genel Proje)',
                                      style: TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                                  ...mevcutSantiyeler.map(
                                    (s) => DropdownMenuItem(
                                      value: s.id,
                                      child: Text(
                                        s.ad,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(fontSize: 12.5),
                                      ),
                                    ),
                                  ),
                                ],
                                onChanged: (val) {
                                  setModalState(() {
                                    seciliBagliSantiyeId = val ?? '';
                                    if (seciliBagliSantiyeId.isNotEmpty) {
                                      seciliBagliSantiyeAdi =
                                          mevcutSantiyeler
                                              .firstWhere(
                                                (s) =>
                                                    s.id ==
                                                    seciliBagliSantiyeId,
                                              )
                                              .ad;
                                    } else {
                                      seciliBagliSantiyeAdi = '';
                                    }
                                  });
                                },
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: seciliProjeTipi,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'konut',
                                        child: Text(
                                          'Konut / Site Projesi',
                                          style: TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'villa',
                                        child: Text(
                                          'Villa / Müstakil',
                                          style: TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'ticari',
                                        child: Text(
                                          'Ticari / Plaza',
                                          style: TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'fabrika',
                                        child: Text(
                                          'Fabrika / Sanayi',
                                          style: TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'altyapi',
                                        child: Text(
                                          'Altyapı & Yol',
                                          style: TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'tadilat',
                                        child: Text(
                                          'Tadilat & Güçlendirme',
                                          style: TextStyle(fontSize: 12.5),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(
                                          () => seciliProjeTipi = v,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: isSuresiCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'İş Süresi (Örn: 45 Gün)',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        PanelGlassWidgets.buildInset(
                          context: context,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          child: TextField(
                            controller: yapiDetayiCtrl,
                            decoration: const InputDecoration(
                              labelText:
                                  'Yapı & Kat Detayı (Örn: 2 Blok 10 Kat, 40 Daire)',
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: seciliSozlesmeTipi,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'noter_onayli',
                                        child: Text(
                                          'Noter Onaylı Sözleşme',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'resmi_taseron',
                                        child: Text(
                                          'Resmi Taşeron Sözleşmesi',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'santiye_protokolu',
                                        child: Text(
                                          'Şantiye Birim Protokolü',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(
                                          () => seciliSozlesmeTipi = v,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: seciliOdemeYontemi,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'nakit_havale',
                                        child: Text(
                                          'Nakit / Banka EFT',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'hakedis_fatura',
                                        child: Text(
                                          'Hakediş + Fatura',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'cek_vadeli',
                                        child: Text(
                                          'Çek / Vadeli Ödeme',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'barter_daire',
                                        child: Text(
                                          'Barter / Daire Takası',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(
                                          () => seciliOdemeYontemi = v,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],

                      // KALFA / EKİP BAŞI (MOD 3) ÖZEL ALANLARI
                      if (seciliMod == 3) ...[
                        Row(
                          children: [
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: seciliDeneyim,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'Farketmez',
                                        child: Text(
                                          'Deneyim: Farketmez',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: '1-3 Yıl',
                                        child: Text(
                                          'Deneyim: 1-3 Yıl',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: '3-5 Yıl',
                                        child: Text(
                                          'Deneyim: 3-5 Yıl',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: '5-10 Yıl',
                                        child: Text(
                                          'Deneyim: 5-10 Yıl',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: '10+ Yıl Başusta',
                                        child: Text(
                                          '10+ Yıl Başusta',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(() => seciliDeneyim = v);
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: seciliBaslamaTarihi,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'hemen',
                                        child: Text(
                                          'Başlangıç: Hemen Yarın',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: '3_gun_icinde',
                                        child: Text(
                                          '3 Gün İçinde',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'pazartesi',
                                        child: Text(
                                          'Pazartesi İşbaşı',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(
                                          () => seciliBaslamaTarihi = v,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        PanelGlassWidgets.buildInset(
                          context: context,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          child: TextField(
                            controller: mesaiPolitikasiCtrl,
                            decoration: const InputDecoration(
                              labelText:
                                  'Fazla Mesai & Çalışma Saatleri (Örn: 08:00-17:30, Pazar Çift Yevmiye)',
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],

                      // USTA / HAZIR EKİP İŞ ARIYORUM (MOD 1) ÖZEL ALANLARI
                      if (seciliMod == 1) ...[
                        Row(
                          children: [
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: seciliMusaitlik,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'hemen_bosta',
                                        child: Text(
                                          'Hemen İşe Başlayabilir',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: '3_gun_icinde',
                                        child: Text(
                                          '3 Gün İçinde Müsait',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: '1_hafta_sonra',
                                        child: Text(
                                          '1 Hafta Sonra Boşta',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'randevulu',
                                        child: Text(
                                          'Yeni Proje İçin Randevulu',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(
                                          () => seciliMusaitlik = v,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: seciliDeneyim,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: '1-3 Yıl',
                                        child: Text(
                                          'Tecrübe: 1-3 Yıl',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: '3-5 Yıl',
                                        child: Text(
                                          'Tecrübe: 3-5 Yıl',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: '5-10 Yıl',
                                        child: Text(
                                          'Tecrübe: 5-10 Yıl',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: '10+ Yıl Başusta',
                                        child: Text(
                                          'Tecrübe: 10+ Yıl',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(() {
                                          seciliDeneyim = v;
                                          baslikOnerisiUret(setModalState);
                                        });
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        if (seciliArananTur == 'ekip') ...[
                          const SizedBox(height: 8),
                          PanelGlassWidgets.buildInset(
                            context: context,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 2,
                            ),
                            child: TextField(
                              controller: ekipKadroCtrl,
                              decoration: const InputDecoration(
                                labelText:
                                    'Ekip Kadro Dağılımı (Örn: 1 Kalfa, 5 Usta, 2 Yardımcı)',
                                border: InputBorder.none,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        Text(
                          'Sahip Olduğunuz Belgeler & Ekipmanlar',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: _themeContrastIcon,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final belge in [
                              'MYK Mesleki Yeterlilik Belgesi',
                              'İSG Yüksekte Çalışma Belgesi',
                              'Ustalık / Kalfalık Belgesi',
                              'G Sınıfı Operatör Ehliyeti',
                              'SGK Girişine Uygun',
                            ])
                              FilterChip(
                                label: Text(
                                  belge,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                selected: seciliSertifikalar.contains(belge),
                                onSelected: (v) {
                                  setModalState(() {
                                    if (v) {
                                      seciliSertifikalar.add(belge);
                                    } else {
                                      seciliSertifikalar.remove(belge);
                                    }
                                  });
                                },
                              ),
                            for (final ekipman in [
                              'Kendi El Aletleri Tam',
                              'Lazer Hizalama & Nivo',
                              'Hilti & Kırıcı Delici Seti',
                              'Alçı / Boya Makinesi',
                              'Kendi Aracı / Kamyoneti Var',
                            ])
                              FilterChip(
                                label: Text(
                                  ekipman,
                                  style: const TextStyle(fontSize: 11),
                                ),
                                selected: seciliEkipmanlar.contains(ekipman),
                                onSelected: (v) {
                                  setModalState(() {
                                    if (v) {
                                      seciliEkipmanlar.add(ekipman);
                                    } else {
                                      seciliEkipmanlar.remove(ekipman);
                                    }
                                  });
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],

                      // FİRMA / TEDARİKÇİ REKLAM & VİTRİN (MOD 2) ÖZEL ALANLARI
                      if (seciliMod == 2) ...[
                        PanelGlassWidgets.buildInset(
                          context: context,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          child: TextField(
                            controller: sirketAdiCtrl,
                            onChanged: (_) => baslikOnerisiUret(setModalState),
                            decoration: const InputDecoration(
                              labelText: 'Şirket / Firma Resmi Ünvanı',
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: seciliHizmetBolgesi,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'Sadece Seçili İl',
                                        child: Text(
                                          'Sadece Seçili İl',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'Bölgesel (Çevre İller)',
                                        child: Text(
                                          'Bölgesel (Çevre İller)',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'Tüm Türkiye',
                                        child: Text(
                                          'Tüm Türkiye Sevkiyat',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(
                                          () => seciliHizmetBolgesi = v,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilterChip(
                                label: const Text(
                                  'Kurumsal Faturalı',
                                  style: TextStyle(fontSize: 11.5),
                                ),
                                selected: kurumsalFaturaVarMi,
                                onSelected:
                                    (v) => setModalState(
                                      () => kurumsalFaturaVarMi = v,
                                    ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        PanelGlassWidgets.buildInset(
                          context: context,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          child: TextField(
                            controller: makineKapasiteCtrl,
                            decoration: const InputDecoration(
                              labelText:
                                  'Makine Parkı / İskele / Stok Kapasitesi',
                              hintText:
                                  'Örn: 15.000 m² Flanşlı İskele, 4 Mobil Vinç, Günlük 1000 m³ Beton',
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        PanelGlassWidgets.buildInset(
                          context: context,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          child: TextField(
                            controller: fiyatListesiCtrl,
                            decoration: const InputDecoration(
                              labelText:
                                  'Birim Fiyat / Kiralama Özeti (Opsiyonel)',
                              hintText:
                                  'Örn: İskele Kiralama 45 ₺/m²/Ay • Vinç Günlük 14.000 ₺',
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        PanelGlassWidgets.buildInset(
                          context: context,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 2,
                          ),
                          child: TextField(
                            controller: kampanyaCtrl,
                            decoration: const InputDecoration(
                              labelText:
                                  'Kampanya / İskonto Duyurusu (Opsiyonel)',
                              hintText:
                                  'Örn: 5.000 m² üzeri projelerde nakliye ücretsiz + %10 iskonto',
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],

                      // ÜCRET TİPİ VE TUTAR (Tüm modlar için genişletilmiş seçenekler)
                      Row(
                        children: [
                          Expanded(
                            child: PanelGlassWidgets.buildInset(
                              context: context,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 2,
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: ucretTipi,
                                  isExpanded: true,
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'metrekare',
                                      child: Text(
                                        'm² Birim Fiyat (₺/m²)',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'gunluk',
                                      child: Text(
                                        'Günlük Yevmiye (₺/Gün)',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'ton',
                                      child: Text(
                                        'Ton Hesabı (₺/Ton)',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'daire',
                                      child: Text(
                                        'Daire Başı (₺/Daire)',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'oda',
                                      child: Text(
                                        'Oda Başı (₺/Oda)',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'adet',
                                      child: Text(
                                        'Adet / Montaj (₺/Adet)',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'aylik',
                                      child: Text(
                                        'Aylık Kira / Maaş (₺/Ay)',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'goturu',
                                      child: Text(
                                        'Götürü Toplam (₺)',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                    DropdownMenuItem(
                                      value: 'teklife_acik',
                                      child: Text(
                                        'Teklife Açık / Keşifle',
                                        style: TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setModalState(() => ucretTipi = v);
                                    }
                                  },
                                ),
                              ),
                            ),
                          ),
                          if (ucretTipi != 'teklife_acik') ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: ucretTutariCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                  inputFormatters: const [SayiFormatlayici()],
                                  decoration: InputDecoration(
                                    labelText:
                                        'Birim Tutar (${SantiyePazarIlani.ucretTipiBasligi(ucretTipi)})',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 10),

                      // Miktar ve Kişi Sayısı (Firma vitrini hariç kişi sayısı gösterilir)
                      if (seciliMod != 2) ...[
                        Row(
                          children: [
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: tahminiMiktarCtrl,
                                  decoration: const InputDecoration(
                                    labelText:
                                        'İş Miktarı / Süre (Örn: 3.500 m² / 30 Gün)',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 2,
                                ),
                                child: TextField(
                                  controller: ekipKisiCtrl,
                                  keyboardType: TextInputType.number,
                                  inputFormatters: const [
                                    SayiFormatlayici(ondalikIzinli: false),
                                  ],
                                  decoration: InputDecoration(
                                    labelText:
                                        seciliMod == 3
                                            ? 'Aranan İşçi Sayısı'
                                            : 'Ekip / Kadro Kişi Sayısı',
                                    border: InputBorder.none,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // Şantiye Şartları & Yan Haklar
                        Text(
                          'Şantiye Şartları, Alet & Yan Haklar',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: _themeContrastIcon,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            FilterChip(
                              avatar: const Icon(Icons.hotel_rounded, size: 15),
                              label: const Text(
                                'Koğuş / Kalacak Yer',
                                style: TextStyle(fontSize: 11),
                              ),
                              selected: konaklamaVarMi,
                              onSelected:
                                  (v) =>
                                      setModalState(() => konaklamaVarMi = v),
                            ),
                            FilterChip(
                              avatar: const Icon(
                                Icons.restaurant_rounded,
                                size: 15,
                              ),
                              label: const Text(
                                'Yemek Dahil',
                                style: TextStyle(fontSize: 11),
                              ),
                              selected: yemekVarMi,
                              onSelected:
                                  (v) => setModalState(() => yemekVarMi = v),
                            ),
                            FilterChip(
                              avatar: const Icon(
                                Icons.directions_bus_rounded,
                                size: 15,
                              ),
                              label: const Text(
                                'Servis / Ulaşım',
                                style: TextStyle(fontSize: 11),
                              ),
                              selected: ulasimServisVarMi,
                              onSelected:
                                  (v) => setModalState(
                                    () => ulasimServisVarMi = v,
                                  ),
                            ),
                            FilterChip(
                              avatar: const Icon(
                                Icons.security_rounded,
                                size: 15,
                              ),
                              label: const Text(
                                'İSG & KKD Şantiyeden',
                                style: TextStyle(fontSize: 11),
                              ),
                              selected: isgKkdSaglanacakMi,
                              onSelected:
                                  (v) => setModalState(
                                    () => isgKkdSaglanacakMi = v,
                                  ),
                            ),
                            FilterChip(
                              avatar: const Icon(
                                Icons.more_time_rounded,
                                size: 15,
                              ),
                              label: const Text(
                                'Fazla Mesai Ücreti',
                                style: TextStyle(fontSize: 11),
                              ),
                              selected: fazlaMesaiVarMi,
                              onSelected:
                                  (v) =>
                                      setModalState(() => fazlaMesaiVarMi = v),
                            ),
                            FilterChip(
                              avatar: const Icon(
                                Icons.payments_rounded,
                                size: 15,
                              ),
                              label: const Text(
                                'Haftalık Avans İmkanı',
                                style: TextStyle(fontSize: 11),
                              ),
                              selected: avansImkaniVarMi,
                              onSelected:
                                  (v) =>
                                      setModalState(() => avansImkaniVarMi = v),
                            ),
                            if (seciliMod == 0) ...[
                              FilterChip(
                                avatar: const Icon(
                                  Icons.receipt_long_rounded,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Fatura Kesilmeli',
                                  style: TextStyle(fontSize: 11),
                                ),
                                selected: faturaGerekliMi,
                                onSelected:
                                    (v) => setModalState(
                                      () => faturaGerekliMi = v,
                                    ),
                              ),
                              FilterChip(
                                avatar: const Icon(
                                  Icons.shield_outlined,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Geçici Kabul Teminatı',
                                  style: TextStyle(fontSize: 11),
                                ),
                                selected: teminatKesintisiVarMi,
                                onSelected:
                                    (v) => setModalState(
                                      () => teminatKesintisiVarMi = v,
                                    ),
                              ),
                              FilterChip(
                                avatar: const Icon(
                                  Icons.verified_rounded,
                                  size: 15,
                                ),
                                label: const Text(
                                  'MYK Belgesi Şart',
                                  style: TextStyle(fontSize: 11),
                                ),
                                selected: belgeGerekliMi,
                                onSelected:
                                    (v) =>
                                        setModalState(() => belgeGerekliMi = v),
                              ),
                            ],
                            if (seciliMod == 1)
                              FilterChip(
                                avatar: const Icon(
                                  Icons.flight_takeoff_rounded,
                                  size: 15,
                                ),
                                label: const Text(
                                  'Şehir Dışına Gidebilirim',
                                  style: TextStyle(fontSize: 11),
                                ),
                                selected: sehirDisinaGiderMi,
                                onSelected:
                                    (v) => setModalState(
                                      () => sehirDisinaGiderMi = v,
                                    ),
                              ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        Row(
                          children: [
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: seciliSgkDurumu,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'sgk_yapilacak',
                                        child: Text(
                                          'SGK Girişi Yapılacak',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'taseron_sozlesmesi',
                                        child: Text(
                                          'Taşeron Sözleşmeli',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'yevmiyeli',
                                        child: Text(
                                          'Günlük / Puantaj Usulü',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(
                                          () => seciliSgkDurumu = v,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: PanelGlassWidgets.buildInset(
                                context: context,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 2,
                                ),
                                child: DropdownButtonHideUnderline(
                                  child: DropdownButton<String>(
                                    value: seciliOdemePeriyodu,
                                    isExpanded: true,
                                    items: const [
                                      DropdownMenuItem(
                                        value: 'haftalik',
                                        child: Text(
                                          'Haftalık Hakediş',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'onbes_gunluk',
                                        child: Text(
                                          '15 Günlük Hakediş',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'aylik',
                                        child: Text(
                                          'Aylık Hakediş',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: 'etap_bazli',
                                        child: Text(
                                          'Kat / Etap Teslimi',
                                          style: TextStyle(fontSize: 12),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      if (v != null) {
                                        setModalState(
                                          () => seciliOdemePeriyodu = v,
                                        );
                                      }
                                    },
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                      ],

                      // İlan Başlığı ve Açıklaması
                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        child: TextField(
                          controller: baslikCtrl,
                          decoration: InputDecoration(
                            labelText: 'İlan Başlığı',
                            border: InputBorder.none,
                            suffixIcon: IconButton(
                              icon: Icon(
                                Icons.auto_awesome_rounded,
                                size: 18,
                                color: _themeContrastIcon,
                              ),
                              tooltip: 'Otomatik Başlık Öner',
                              onPressed: () => baslikOnerisiUret(setModalState),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        child: TextField(
                          controller: telefonCtrl,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'İletişim Telefon Numarası',
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        child: TextField(
                          controller: aciklamaCtrl,
                          maxLines: 3,
                          decoration: InputDecoration(
                            labelText:
                                seciliMod == 0
                                    ? 'Proje Detayları, Metraj, Hakediş Planı ve Sözleşme Şartları...'
                                    : (seciliMod == 3
                                        ? 'Ekibinizin Çalıştığı Şantiye, Günlük Yevmiye ve Aradığınız Usta Özellikleri...'
                                        : (seciliMod == 1
                                            ? 'Ustalık Geçmişiniz, Bitirdiğiniz Projeler ve Ekip Kadronuz...'
                                            : 'Şirket Hizmetleri, Tedarik Kapasitesi ve Referans Projeler...')),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Web Sitesi (İsteğe Bağlı)
                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 2,
                        ),
                        child: TextField(
                          controller: webSitesiCtrl,
                          keyboardType: TextInputType.url,
                          decoration: InputDecoration(
                            labelText: 'Web Sitesi (Opsiyonel)',
                            hintText: 'Örn: https://kuzeyyapi.com',
                            prefixIcon: Icon(
                              Icons.language_rounded,
                              size: 18,
                              color: _themeContrastIcon,
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // Fotoğraflar / Proje Görselleri (Gerçek Fotoğraf Seçme & NSFW Koruması)
                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.add_photo_alternate_rounded,
                                  size: 18,
                                  color: _themeContrastIcon,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'İlan & Referans Fotoğrafları',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          isDark
                                              ? Colors.white
                                              : const Color(0xFF102A43),
                                    ),
                                  ),
                                ),
                                if (fotograflar.isEmpty)
                                  TextButton.icon(
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                    ),
                                    icon: const Icon(
                                      Icons.auto_awesome_rounded,
                                      size: 14,
                                    ),
                                    label: const Text(
                                      'Örnek Ekle',
                                      style: TextStyle(fontSize: 11),
                                    ),
                                    onPressed: () {
                                      setModalState(() {
                                        fotograflar.addAll([
                                          'https://images.unsplash.com/photo-1541888946425-d0fbb18615f8?w=800',
                                          'https://images.unsplash.com/photo-1504307651254-35680f356dfd?w=800',
                                        ]);
                                      });
                                    },
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    style: ElevatedButton.styleFrom(
                                      backgroundColor: _themePrimary.withValues(
                                        alpha: 0.12,
                                      ),
                                      foregroundColor: _themeContrastIcon,
                                      elevation: 0,
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 12,
                                        horizontal: 12,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        side: BorderSide(
                                          color: _themePrimary.withValues(
                                            alpha: 0.3,
                                          ),
                                        ),
                                      ),
                                    ),
                                    icon:
                                        fotoYukleniyor
                                            ? const SizedBox(
                                              width: 16,
                                              height: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                            : const Icon(
                                              Icons.add_photo_alternate_rounded,
                                              size: 18,
                                            ),
                                    label: Text(
                                      fotoYukleniyor
                                          ? 'Taranıyor & Yükleniyor...'
                                          : 'Cihazdan Fotoğraf Seç & Yükle',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    onPressed:
                                        fotoYukleniyor
                                            ? null
                                            : () async {
                                              final myUid =
                                                  FirebaseAuth
                                                      .instance
                                                      .currentUser
                                                      ?.uid ??
                                                  '';
                                              setModalState(
                                                () => fotoYukleniyor = true,
                                              );
                                              final analiz =
                                                  await PazarFotoServisi
                                                      .fotoSecVeYukle(
                                                        kullaniciUid: myUid,
                                                        kullaniciAd:
                                                            kullaniciAd,
                                                      );
                                              setModalState(
                                                () => fotoYukleniyor = false,
                                              );

                                              if (!analiz.guvenliMi) {
                                                if (context.mounted) {
                                                  showDialog(
                                                    context: context,
                                                    builder:
                                                        (dCtx) => AlertDialog(
                                                          title: const Row(
                                                            children: [
                                                              Icon(
                                                                Icons
                                                                    .security_rounded,
                                                                color:
                                                                    Colors.red,
                                                              ),
                                                              SizedBox(
                                                                width: 8,
                                                              ),
                                                              Text(
                                                                'Güvenlik Uyarısı',
                                                              ),
                                                            ],
                                                          ),
                                                          content: Text(
                                                            analiz.redNedeni ??
                                                                'Fotoğraf yüklenemedi.',
                                                          ),
                                                          actions: [
                                                            TextButton(
                                                              onPressed:
                                                                  () =>
                                                                      Navigator.pop(
                                                                        dCtx,
                                                                      ),
                                                              child: const Text(
                                                                'Anladım',
                                                              ),
                                                            ),
                                                          ],
                                                        ),
                                                  );
                                                }
                                              } else if (analiz.url != null) {
                                                setModalState(() {
                                                  fotograflar.add(analiz.url!);
                                                });
                                              }
                                            },
                                  ),
                                ),
                              ],
                            ),
                            if (fotograflar.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              SizedBox(
                                height: 75,
                                child: ListView.separated(
                                  scrollDirection: Axis.horizontal,
                                  itemCount: fotograflar.length,
                                  separatorBuilder:
                                      (_, __) => const SizedBox(width: 8),
                                  itemBuilder: (ctx, i) {
                                    return Stack(
                                      children: [
                                        PazarGorselYardimcisi.buildGorsel(
                                          fotograflar[i],
                                          width: 75,
                                          height: 75,
                                          fit: BoxFit.cover,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        Positioned(
                                          top: 2,
                                          right: 2,
                                          child: GestureDetector(
                                            onTap: () {
                                              setModalState(() {
                                                fotograflar.removeAt(i);
                                              });
                                            },
                                            child: Container(
                                              padding: const EdgeInsets.all(2),
                                              decoration: const BoxDecoration(
                                                color: Colors.black54,
                                                shape: BoxShape.circle,
                                              ),
                                              child: const Icon(
                                                Icons.close_rounded,
                                                size: 14,
                                                color: Colors.white,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    );
                                  },
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // İlan Süresi & Paket Seçimi
                      PanelGlassWidgets.buildInset(
                        context: context,
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.timer_outlined,
                                  size: 17,
                                  color: _themeContrastIcon,
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  'İlan Süresi',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color:
                                        isDark
                                            ? Colors.white
                                            : const Color(0xFF102A43),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Kalan süreyi sadece siz görürsünüz',
                                    textAlign: TextAlign.end,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 10,
                                      color:
                                          isDark
                                              ? Colors.white54
                                              : Colors.grey[600],
                                      fontStyle: FontStyle.italic,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _buildSurePaketChip(
                                  baslik: '3 Gün',
                                  altBaslik: 'Hızlı',
                                  secili: seciliIlanSuresiGun == 3,
                                  onTap:
                                      () => setModalState(
                                        () => seciliIlanSuresiGun = 3,
                                      ),
                                  isDark: isDark,
                                ),
                                const SizedBox(width: 6),
                                _buildSurePaketChip(
                                  baslik: '1 Hafta',
                                  altBaslik: 'Standart',
                                  secili: seciliIlanSuresiGun == 7,
                                  onTap:
                                      () => setModalState(
                                        () => seciliIlanSuresiGun = 7,
                                      ),
                                  isDark: isDark,
                                ),
                                const SizedBox(width: 6),
                                _buildSurePaketChip(
                                  baslik: '2 Hafta',
                                  altBaslik: 'Geniş',
                                  secili: seciliIlanSuresiGun == 14,
                                  onTap:
                                      () => setModalState(
                                        () => seciliIlanSuresiGun = 14,
                                      ),
                                  isDark: isDark,
                                ),
                                const SizedBox(width: 6),
                                _buildSurePaketChip(
                                  baslik: '1 Ay',
                                  altBaslik: 'Tam Süre',
                                  secili: seciliIlanSuresiGun == 30,
                                  onTap:
                                      () => setModalState(
                                        () => seciliIlanSuresiGun = 30,
                                      ),
                                  isDark: isDark,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: Row(
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    size: 18,
                                    color: Color(0xFFD97706),
                                  ),
                                  const SizedBox(width: 6),
                                  const Expanded(
                                    child: Text(
                                      'İlanı Vitrinde Öne Çıkar',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                      overflow: TextOverflow.ellipsis,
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
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'Öne Çıkan',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFFD97706),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: const Text(
                                'İlanınız pazarın en başında altın çerçeveyle gösterilir.',
                                style: TextStyle(fontSize: 10.5),
                              ),
                              value: oneCikarildiMi,
                              onChanged:
                                  (v) => setModalState(() => oneCikarildiMi = v),
                            ),

                            SwitchListTile.adaptive(
                              contentPadding: EdgeInsets.zero,
                              title: Row(
                                children: [
                                  const Icon(
                                    Icons.bolt_rounded,
                                    size: 18,
                                    color: Colors.red,
                                  ),
                                  const SizedBox(width: 6),
                                  const Expanded(
                                    child: Text(
                                      'Acil İlan Etiketi Ekle',
                                      style: TextStyle(
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 1.5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.red.withValues(alpha: 0.15),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'Acil',
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.red,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              subtitle: const Text(
                                'Kırmızı acil rozetiyle ustaların ve ekiplerin dikkatini hemen çeker.',
                                style: TextStyle(fontSize: 10.5),
                              ),
                              value: acilMi,
                              onChanged: (v) => setModalState(() => acilMi = v),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // EULA Bildirimi
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color:
                              isDark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : const Color(0xFFF1F5F9),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color:
                                isDark
                                    ? Colors.white12
                                    : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.gavel_rounded,
                              size: 18,
                              color: _themePrimary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'İlan yayınlayarak Şantiye Pazarı Topluluk Şartlarını (EULA) kabul etmiş olursunuz. Müstehcen, yanıltıcı veya kural dışı içeriklere sıfır tolerans uygulanır.',
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.35,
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
                      const SizedBox(height: 14),

                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _themePrimary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(double.infinity, 50),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed:
                            kaydediliyor
                                ? null
                                : () async {
                                  if (!limitDurumu.yayinlayabilirMi) {
                                    if (context.mounted) {
                                      showDialog(
                                        context: context,
                                        builder:
                                            (dCtx) => AlertDialog(
                                              title: const Row(
                                                children: [
                                                  Icon(
                                                    Icons.warning_amber_rounded,
                                                    color: Colors.orange,
                                                  ),
                                                  SizedBox(width: 8),
                                                  Text('İlan Limiti'),
                                                ],
                                              ),
                                              content: Text(
                                                limitDurumu.engelMesaji ??
                                                    'Haftalık 1 veya aylık 4 ilan kotanızı doldurdunuz.',
                                              ),
                                              actions: [
                                                TextButton(
                                                  onPressed:
                                                      () => Navigator.pop(dCtx),
                                                  child: const Text('Anladım'),
                                                ),
                                              ],
                                            ),
                                      );
                                    }
                                    return;
                                  }

                                  if (baslikCtrl.text.trim().isEmpty) {
                                    baslikOnerisiUret(setModalState);
                                  }
                                  setModalState(() => kaydediliyor = true);

                                  final ucret =
                                      ucretTipi == 'teklife_acik'
                                          ? 0.0
                                          : Formatlayici.parse(
                                            ucretTutariCtrl.text,
                                          );
                                  final kisi =
                                      Formatlayici.intTryParse(
                                        ekipKisiCtrl.text,
                                      ) ??
                                      1;
                                  final katBaslik =
                                      InsaatKategorileri.kategoriAdi(
                                        seciliInsaatKategorisi,
                                      );

                                  final kategoriStr =
                                      (seciliMod == 0 || seciliMod == 3)
                                          ? 'is_ilani'
                                          : (seciliMod == 1
                                              ? (seciliArananTur ==
                                                      'normal_isci'
                                                  ? 'normal_isci'
                                                  : 'usta_ekip')
                                              : 'sirket_vitrini');

                                  final ilanVerenHarfRolu =
                                      seciliMod == 0
                                          ? 'muteahhit_proje'
                                          : (seciliMod == 3
                                              ? 'kalfa_ekip'
                                              : (seciliMod == 2
                                                  ? 'reklam_firma'
                                                  : 'bireysel_usta'));

                                  final myUid =
                                      FirebaseAuth.instance.currentUser?.uid ??
                                      '';

                                  final sansurluBaslik =
                                      await KufurFiltreServisi.sansurleVeBildir(
                                        metin: baslikCtrl.text.trim(),
                                        kaynak: 'İlan Başlığı',
                                        kullaniciUid: myUid,
                                        kullaniciAd: kullaniciAd,
                                      );

                                  final hamAciklama =
                                      aciklamaCtrl.text.trim().isEmpty
                                          ? '$seciliSehir ${seciliIlce.isNotEmpty ? "/ $seciliIlce " : ""}projesinde $katBaslik alanında detaylı bilgi ve anlaşma şartları için iletişime geçebilirsiniz.'
                                          : aciklamaCtrl.text.trim();

                                  final sansurluAciklama =
                                      await KufurFiltreServisi.sansurleVeBildir(
                                        metin: hamAciklama,
                                        kaynak: 'İlan Açıklaması',
                                        kullaniciUid: myUid,
                                        kullaniciAd: kullaniciAd,
                                      );

                                  final bitisTarihi = DateTime.now().add(
                                    Duration(days: seciliIlanSuresiGun),
                                  );

                                  final yeniIlan = SantiyePazarIlani(
                                    id:
                                        'pazar_${DateTime.now().millisecondsSinceEpoch}',
                                    olusturanUid: myUid,
                                    olusturanAd: kullaniciAd,
                                    kullaniciTipi:
                                        seciliMod == 0
                                            ? KullaniciRolu.muteahhit
                                            : (seciliMod == 2
                                                ? KullaniciRolu.muteahhit
                                                : (seciliMod == 3
                                                    ? KullaniciRolu.taseronKalfa
                                                    : (seciliArananTur == 'ekip'
                                                        ? KullaniciRolu
                                                            .taseronKalfa
                                                        : KullaniciRolu
                                                            .isciUsta))),
                                    ilanKategorisi: kategoriStr,
                                    kategoriKodu: seciliInsaatKategorisi,
                                    projeTipi: seciliProjeTipi,
                                    sgkDurumu: seciliSgkDurumu,
                                    arananSeviye: seciliArananTur,
                                    ucretTipi: ucretTipi,
                                    ucretTutari: ucret,
                                    tahminiMetrajVeyaGun:
                                        seciliMod == 2
                                            ? makineKapasiteCtrl.text.trim()
                                            : tahminiMiktarCtrl.text.trim(),
                                    ekipKisiSayisi: kisi,
                                    konaklamaVarMi: konaklamaVarMi,
                                    yemekVarMi: yemekVarMi,
                                    ulasimServisVarMi: ulasimServisVarMi,
                                    isgKkdSaglanacakMi: isgKkdSaglanacakMi,
                                    fazlaMesaiVarMi: fazlaMesaiVarMi,
                                    aletEkipmanDurumu: seciliAletDurumu,
                                    odemePeriyodu: seciliOdemePeriyodu,
                                    avansImkaniVarMi: avansImkaniVarMi,
                                    deneyimYili: seciliDeneyim,
                                    belgeGerekliMi: belgeGerekliMi,
                                    baslamaTarihiTipi: seciliBaslamaTarihi,
                                    baslik: sansurluBaslik,
                                    brans: katBaslik,
                                    seviye:
                                        SantiyePazarIlani.arananSeviyeBasligi(
                                          seciliArananTur,
                                        ),
                                    sehir: seciliSehir,
                                    ilce: seciliIlce,
                                    sirketAdi: sirketAdiCtrl.text.trim(),
                                    kapasiteVeyaUcret:
                                        makineKapasiteCtrl.text
                                                .trim()
                                                .isNotEmpty
                                            ? makineKapasiteCtrl.text.trim()
                                            : (ucret > 0
                                                ? '$ucret ₺'
                                                : 'Teklife Açık'),
                                    aciklama: sansurluAciklama,
                                    telefon: telefonCtrl.text.trim(),
                                    webSitesi: webSitesiCtrl.text.trim(),
                                    fotograflar: fotograflar,
                                    tarih: DateTime.now(),
                                    acilMi: acilMi,
                                    goruntulenmeSayisi: 1,
                                    favoriSayisi: 0,
                                    ilanSuresiGun: seciliIlanSuresiGun,
                                    bitisTarihi: bitisTarihi,
                                    oneCikarildiMi: oneCikarildiMi,
                                    ilanVerenHarfRolu: ilanVerenHarfRolu,
                                    bagliSantiyeId: seciliBagliSantiyeId,
                                    bagliSantiyeAdi: seciliBagliSantiyeAdi,
                                    isSuresi: isSuresiCtrl.text.trim(),
                                    yapiDetayi: yapiDetayiCtrl.text.trim(),
                                    odemeYontemi: seciliOdemeYontemi,
                                    sozlesmeTipi: seciliSozlesmeTipi,
                                    faturaGerekliMi: faturaGerekliMi,
                                    teminatKesintisiVarMi:
                                        teminatKesintisiVarMi,
                                    ekipKadroDetayi: ekipKadroCtrl.text.trim(),
                                    musaitlikDurumu: seciliMusaitlik,
                                    sehirDisinaGiderMi: sehirDisinaGiderMi,
                                    ekipmanListesi: seciliEkipmanlar.toList(),
                                    sertifikalar: seciliSertifikalar.toList(),
                                    mesaiPolitikasi:
                                        mesaiPolitikasiCtrl.text.trim(),
                                    firmaTuru: seciliFirmaTuru,
                                    hizmetBolgesi: seciliHizmetBolgesi,
                                    kurumsalFaturaVarMi: kurumsalFaturaVarMi,
                                    kampanyaBilgisi: kampanyaCtrl.text.trim(),
                                    fiyatListesiOzeti:
                                        fiyatListesiCtrl.text.trim(),
                                  );

                                  await servisi.pazarIlaniEkle(
                                    yeniIlan.toMap(),
                                  );
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  setState(() {
                                    _seciliSekme = 1;
                                    _profilAltSekme = 0;
                                  });

                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: const Text(
                                          'İlanınız başarıyla yayınlandı!',
                                        ),
                                        backgroundColor: _themePrimary,
                                      ),
                                    );
                                  }
                                },
                        child:
                            kaydediliyor
                                ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                                : const Text(
                                  'İlanı Yayınla',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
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

  Widget _buildModTabItem({
    required String label,
    required String subLabel,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
          decoration: BoxDecoration(
            color:
                selected
                    ? _themeContrastIcon
                    : (isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.black.withValues(alpha: 0.03)),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? Colors.white : _themeContrastIcon,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color:
                      selected
                          ? Colors.white
                          : (isDark ? Colors.white70 : Colors.black87),
                ),
              ),
              Text(
                subLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 9.5,
                  color: selected ? Colors.white70 : Colors.grey,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSurePaketChip({
    required String baslik,
    required String altBaslik,
    required bool secili,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    Color seciliRenk = const Color(0xFF10B981);
    if (altBaslik.contains('Tam Süre')) {
      seciliRenk = const Color(0xFFD97706);
    } else if (altBaslik.contains('Geniş') || altBaslik.contains('Standart')) {
      seciliRenk = const Color(0xFF0F7C86);
    }

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
          decoration: BoxDecoration(
            color:
                secili
                    ? seciliRenk
                    : (isDark
                        ? Colors.white.withValues(alpha: 0.05)
                        : Colors.black.withValues(alpha: 0.04)),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color:
                  secili
                      ? Colors.transparent
                      : (isDark ? Colors.white12 : Colors.black12),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                baslik,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  color:
                      secili
                          ? Colors.white
                          : (isDark ? Colors.white70 : Colors.black87),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                altBaslik,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w700,
                  color:
                      secili
                          ? Colors.white70
                          : (isDark ? Colors.white38 : Colors.black45),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final servisi = FirestoreServisi(kullaniciId: uid);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Stack(
      children: [
        Scaffold(
      extendBodyBehindAppBar: true,
      appBar: FloatingLiquidAppBar(
        title: 'Şantiye Pazarı & İlanlar',
        showHamburger: widget.gomuluMod,
        showPrivacyButton: false,
        showTourButton: _pazarDogrulandiMi,
        onTourPressed: () => _turBaslat(manuel: true),
      ),
      body: GlassPageSurface(
        preferSoftLightBackground: true,
        child: StreamBuilder<DocumentSnapshot>(
          stream: servisi.getKullaniciVeriStream(),
          builder: (context, userSnap) {
            final myUserData =
                userSnap.hasData && userSnap.data!.exists
                    ? (userSnap.data!.data() as Map<String, dynamic>?)
                    : null;

            final bool dogrulanmisMi =
                myUserData?['telefonDogrulandi'] == true ||
                myUserData?['meslekiKimlikDogrulandi'] == true ||
                myUserData?['isAdmin'] == true;

            final bool pazarAcik = myUserData != null && dogrulanmisMi;
            if (_pazarDogrulandiMi != pazarAcik) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  setState(() {
                    _pazarDogrulandiMi = pazarAcik;
                    if (!pazarAcik) _turAktif = false;
                  });
                }
              });
            }
            if (pazarAcik && !_turKontrolEdildi) {
              _turKontrolEdildi = true;
              WidgetsBinding.instance.addPostFrameCallback((_) => _turKontrol());
            }

            // Mesleki kimlik ve telefon doğrulaması yapılmadıysa Pazar ekranı açılmaz
            if (myUserData != null && !dogrulanmisMi) {
              return MeslekiKimlikKalkani(
                uid: uid,
                onDogrulandi: () {
                  setState(() {
                    _pazarDogrulandiMi = true;
                  });
                  if (!_turKontrolEdildi) {
                    _turKontrolEdildi = true;
                    WidgetsBinding.instance.addPostFrameCallback((_) => _turKontrol());
                  }
                },
              );
            }

            return StreamBuilder<List<PazarAnlasmaTeklifi>>(
              stream: servisi.getPazarAnlasmalariStream(),
              builder: (context, anlasmalarSnap) {
                final paylasilanAnlasmalar = anlasmalarSnap.data ?? const [];

                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: servisi.getSantiyePazariKullanicilariStream(),
                  builder: (context, snapshot) {
                    final docs = snapshot.data?.docs ?? const [];
                    KullaniciSahaProfili benimProfil =
                        myUserData != null
                            ? KullaniciSahaProfili.fromUserDoc(myUserData)
                            : const KullaniciSahaProfili();
                    String benimAd =
                        myUserData != null
                            ? (myUserData['adSoyad'] ?? myUserData['username'] ?? 'Şantiye Üyesi').toString()
                            : 'Şantiye Üyesi';
                    final rawAlarmlar = myUserData?['ilanAlarmlari'] as List? ?? const [];
                    List<PazarIlanAlarmi> benimAlarmlar =
                        rawAlarmlar
                            .whereType<Map>()
                            .map(
                              (m) => PazarIlanAlarmi.fromMap(
                                Map<String, dynamic>.from(m),
                              ),
                            )
                            .toList();

                    final Set<String> benimFavoriIlanIdleri = Set<String>.from(
                      _yerelFavoriler,
                    );
                    final rawFavs = myUserData?['pazarFavoriIlanlari'] as List? ?? const [];
                    for (final f in rawFavs) {
                      benimFavoriIlanIdleri.add(f.toString());
                    }

                    // Engellenen kullanıcıların içeriklerini filtreleme (Apple Guideline 1.2)
                    final rawEngellenen = myUserData?['engellenenKullanicilar'] as List? ?? const [];
                    final Set<String> engellenenUids = rawEngellenen.map((e) => e.toString()).toSet();

                    final tumIlanlar = <SantiyePazarIlani>[];
                    final anlasmaMap = <String, PazarAnlasmaTeklifi>{};

                    // 1. Önce kullanıcının kendi açtığı ilanları KESİN olarak ekle:
                    final myRawIlanlar = myUserData?['pazarIlanlari'] as List? ?? const [];
                    for (final item in myRawIlanlar) {
                      if (item is Map) {
                        tumIlanlar.add(
                          SantiyePazarIlani.fromMap(Map<String, dynamic>.from(item)),
                        );
                      }
                    }

                    // Kullanıcının kendi vitrin profili (tamamlandıysa):
                    if (benimProfil.tamamlandiMi && benimProfil.vitrindeGoster) {
                      final kategori =
                          benimProfil.kullaniciTipi == KullaniciRolu.muteahhit
                              ? 'sirket_vitrini'
                              : (benimProfil.isciVeyaUstaMi ? 'normal_isci' : 'usta_ekip');
                      final seviyeKod =
                          benimProfil.isciVeyaUstaMi
                              ? (benimProfil.seviye.toLowerCase().contains('işçi')
                                  ? 'normal_isci'
                                  : 'usta')
                              : 'ekip';
                      tumIlanlar.add(
                        SantiyePazarIlani(
                          id: 'profil_$uid',
                          olusturanUid: uid,
                          olusturanAd: benimAd,
                          kullaniciTipi: benimProfil.kullaniciTipi,
                          ilanKategorisi: kategori,
                          kategoriKodu:
                              benimProfil.brans.toLowerCase().contains('kalıp')
                                  ? 'kalip'
                                  : 'kaba_iscilik',
                          arananSeviye: seviyeKod,
                          ucretTipi: benimProfil.isciVeyaUstaMi ? 'gunluk' : 'metrekare',
                          ucretTutari: benimProfil.gunlukYevmiyeBeklentisi,
                          tahminiMetrajVeyaGun: benimProfil.calismaKapasitesi,
                          ekipKisiSayisi: benimProfil.isciVeyaUstaMi ? 1 : 6,
                          baslik:
                              benimProfil.sirketAdi.isNotEmpty
                                  ? '${benimProfil.sirketAdi} • ${benimProfil.brans}'
                                  : '$benimAd • ${benimProfil.brans} (${benimProfil.seviye})',
                          brans: benimProfil.brans,
                          seviye: benimProfil.seviye,
                          sehir: benimProfil.sehir,
                          sirketAdi: benimProfil.sirketAdi,
                          kapasiteVeyaUcret: benimProfil.calismaKapasitesi,
                          aciklama:
                              benimProfil.hakkinda.isNotEmpty
                                  ? benimProfil.hakkinda
                                  : '${benimProfil.sehir} genelinde ${benimProfil.brans} alanında proje ve şantiye işleri için iletişime geçebilirsiniz.',
                          telefon: benimProfil.telefon,
                          tarih: DateTime.now().subtract(const Duration(hours: 3)),
                          acilMi: benimProfil.isAriyorum || benimProfil.ustaAriyorum,
                          goruntulenmeSayisi: 85,
                          favoriSayisi: 12,
                        ),
                      );
                    }

                    // Kullanıcının kendi dokümanındaki anlaşmalar:
                    final myRawAnlasmalar = myUserData?['pazarAnlasmalari'] as List? ?? const [];
                    for (final aItem in myRawAnlasmalar) {
                      if (aItem is Map) {
                        final teklif = PazarAnlasmaTeklifi.fromMap(
                          Map<String, dynamic>.from(aItem),
                        );
                        if (teklif.gonderenUid == uid || teklif.aliciUid == uid) {
                          anlasmaMap[teklif.id] = teklif;
                        }
                      }
                    }

                    // 2. Paylaşımlı 'pazar_anlasmalari' koleksiyonundan gelen anlaşmaları / mesajları birleştir:
                    for (final teklif in paylasilanAnlasmalar) {
                      final mevcut = anlasmaMap[teklif.id];
                      if (mevcut == null ||
                          teklif.guncellenmeTarihi.isAfter(mevcut.guncellenmeTarihi) ||
                          teklif.mesajlar.length >= mevcut.mesajlar.length) {
                        anlasmaMap[teklif.id] = teklif;
                      }
                    }

                    // 3. Diğer kullanıcıların ilanlarını, vitrinlerini ve anlaşmalarını ekle:
                    for (final doc in docs) {
                      final data = doc.data();
                      final docUid = doc.id;
                      if (docUid == uid) continue; // Kullanıcının kendi verisi yukarıda eklendi
                      if (engellenenUids.contains(docUid)) continue; // Engellenen kullanıcıyı atla

                      final ad =
                          (data['adSoyad'] ?? data['username'] ?? 'Şantiye Üyesi')
                              .toString();
                      final profil = KullaniciSahaProfili.fromUserDoc(data);

                      final rawIlanlar = data['pazarIlanlari'] as List? ?? const [];
                      for (final item in rawIlanlar) {
                        if (item is Map) {
                          final ilan = SantiyePazarIlani.fromMap(Map<String, dynamic>.from(item));
                          if (engellenenUids.contains(ilan.olusturanUid)) continue;
                          if (!tumIlanlar.any((i) => i.id == ilan.id)) {
                            tumIlanlar.add(ilan);
                          }
                        }
                      }

                      if (profil.tamamlandiMi && profil.vitrindeGoster) {
                        final profIlanId = 'profil_$docUid';
                        if (!tumIlanlar.any((i) => i.id == profIlanId)) {
                          final kategori =
                              profil.kullaniciTipi == KullaniciRolu.muteahhit
                                  ? 'sirket_vitrini'
                                  : (profil.isciVeyaUstaMi ? 'normal_isci' : 'usta_ekip');
                          final seviyeKod =
                              profil.isciVeyaUstaMi
                                  ? (profil.seviye.toLowerCase().contains('işçi')
                                      ? 'normal_isci'
                                      : 'usta')
                                  : 'ekip';
                          tumIlanlar.add(
                            SantiyePazarIlani(
                              id: profIlanId,
                              olusturanUid: docUid,
                              olusturanAd: ad,
                              kullaniciTipi: profil.kullaniciTipi,
                              ilanKategorisi: kategori,
                              kategoriKodu:
                                  profil.brans.toLowerCase().contains('kalıp')
                                      ? 'kalip'
                                      : 'kaba_iscilik',
                              arananSeviye: seviyeKod,
                              ucretTipi: profil.isciVeyaUstaMi ? 'gunluk' : 'metrekare',
                              ucretTutari: profil.gunlukYevmiyeBeklentisi,
                              tahminiMetrajVeyaGun: profil.calismaKapasitesi,
                              ekipKisiSayisi: profil.isciVeyaUstaMi ? 1 : 6,
                              baslik:
                                  profil.sirketAdi.isNotEmpty
                                      ? '${profil.sirketAdi} • ${profil.brans}'
                                      : '$ad • ${profil.brans} (${profil.seviye})',
                              brans: profil.brans,
                              seviye: profil.seviye,
                              sehir: profil.sehir,
                              sirketAdi: profil.sirketAdi,
                              kapasiteVeyaUcret: profil.calismaKapasitesi,
                              aciklama:
                                  profil.hakkinda.isNotEmpty
                                      ? profil.hakkinda
                                      : '${profil.sehir} genelinde ${profil.brans} alanında proje ve şantiye işleri için iletişime geçebilirsiniz.',
                              telefon: profil.telefon,
                              tarih: DateTime.now().subtract(const Duration(hours: 3)),
                              acilMi: profil.isAriyorum || profil.ustaAriyorum,
                              goruntulenmeSayisi: 85,
                              favoriSayisi: 12,
                            ),
                          );
                        }
                      }

                      final rawAnlasmalar =
                          data['pazarAnlasmalari'] as List? ?? const [];
                      for (final aItem in rawAnlasmalar) {
                        if (aItem is Map) {
                          final teklif = PazarAnlasmaTeklifi.fromMap(
                            Map<String, dynamic>.from(aItem),
                          );
                          if (teklif.gonderenUid == uid || teklif.aliciUid == uid) {
                            final mevcut = anlasmaMap[teklif.id];
                            if (mevcut == null ||
                                teklif.guncellenmeTarihi.isAfter(
                                  mevcut.guncellenmeTarihi,
                                ) ||
                                teklif.mesajlar.length > mevcut.mesajlar.length) {
                              anlasmaMap[teklif.id] = teklif;
                            }
                          }
                        }
                      }
                    }

                    for (final ornek in _ornekBaslangicIlanlari()) {
                      if (!tumIlanlar.any((i) => i.id == ornek.id)) {
                        tumIlanlar.add(ornek);
                      }
                    }

            if (benimAlarmlar.isNotEmpty) {
              for (final ilan in tumIlanlar) {
                if (ilan.olusturanUid == uid) continue;
                final eslesiyor = benimAlarmlar.any(
                  (alarm) => alarm.ilanaUyuyorMu(ilan),
                );
                if (eslesiyor && !_bildirilenIlanIdleri.contains(ilan.id)) {
                  _bildirilenIlanIdleri.add(ilan.id);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    BildirimServisi().pazarEslesenIlanBildirimiGonder(
                      ilanId: ilan.id,
                      baslik: ilan.baslik,
                      detay:
                          '${ilan.sehir} • ${ilan.brans} • ${ilan.ucretEtiketi}',
                    );
                  });
                }
              }
            }

            final benimAnlasmalarim =
                anlasmaMap.values.toList()..sort(
                  (a, b) => b.guncellenmeTarihi.compareTo(a.guncellenmeTarihi),
                );

            for (final anlasma in benimAnlasmalarim) {
              final bKey =
                  '${anlasma.id}_${anlasma.durum}_${anlasma.mesajlar.length}';
              if (!_bildirilenAnlasmaKeyleri.contains(bKey) &&
                  anlasma.mesajlar.isNotEmpty &&
                  anlasma.mesajlar.last['gonderenUid'] != uid) {
                _bildirilenAnlasmaKeyleri.add(bKey);
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  BildirimServisi().pazarAnlasmaBildirimiGonder(
                    bildirimKey: bKey,
                    baslik: 'Şantiye Pazarı: ${anlasma.ekipAdi}',
                    detay:
                        '${anlasma.mesajlar.last['gonderenAd']}: ${anlasma.mesajlar.last['mesaj']}',
                  );
                });
              }
            }

            // Listeler
            final benimIlanlarim =
                tumIlanlar.where((ilan) => ilan.olusturanUid == uid).toList();
            final benimFavoriIlanlarim =
                tumIlanlar
                    .where((ilan) => benimFavoriIlanIdleri.contains(ilan.id))
                    .toList();

            // Pazar İlanları Filtreleme
            final filtreliIlanlar =
                tumIlanlar.where((ilan) {
                  // Süresi dolmuş ilanlar pazarda listelenmez (otomatik yayından kalkar)
                  if (ilan.suresiDolduMu) {
                    return false;
                  }

                  if (_seciliKategori == 'is_ilani' &&
                      ilan.ilanKategorisi != 'is_ilani') {
                    return false;
                  }
                  if (_seciliKategori == 'usta_ekip' &&
                      ilan.ilanKategorisi != 'usta_ekip' &&
                      ilan.ilanKategorisi != 'normal_isci') {
                    return false;
                  }
                  if (_seciliKategori == 'sirket_vitrini' &&
                      ilan.ilanKategorisi != 'sirket_vitrini') {
                    return false;
                  }

                  if (_seciliInsaatKategorisi != 'tumu' &&
                      ilan.kategoriKodu.isNotEmpty) {
                    if (ilan.kategoriKodu != _seciliInsaatKategorisi) {
                      return false;
                    }
                  }

                  if (_seciliProjeTipi != 'tumu' && ilan.projeTipi.isNotEmpty) {
                    if (ilan.projeTipi != _seciliProjeTipi) {
                      return false;
                    }
                  }

                  if (_seciliSehir != 'Tüm Türkiye' &&
                      ilan.sehir != _seciliSehir) {
                    return false;
                  }

                  if (_seciliSeviyeFiltre != 'tumu' &&
                      ilan.arananSeviye != _seciliSeviyeFiltre) {
                    return false;
                  }

                  if (_seciliUcretTipiFiltre != 'tumu' &&
                      ilan.ucretTipi != _seciliUcretTipiFiltre) {
                    return false;
                  }

                  if (_aramaMetni.trim().isNotEmpty) {
                    final k = _aramaMetni.trim().toLowerCase();
                    final araMetin =
                        '${ilan.baslik} ${ilan.brans} ${ilan.seviye} ${ilan.sehir} ${ilan.ilce} ${ilan.aciklama} ${ilan.kategoriKodu}'
                            .toLowerCase();
                    if (!araMetin.contains(k)) return false;
                  }

                  return true;
                }).toList();

            filtreliIlanlar.sort((a, b) {
              // Öne çıkarılan ilanlar her zaman listenin en başında gösterilir
              if (a.oneCikarildiMi && !b.oneCikarildiMi) return -1;
              if (!a.oneCikarildiMi && b.oneCikarildiMi) return 1;

              return _siralaTarihYeniMi
                  ? b.tarih.compareTo(a.tarih)
                  : a.tarih.compareTo(b.tarih);
            });

            void favoriDegistir(SantiyePazarIlani ilan, bool yeniDurum) {
              HapticFeedback.selectionClick();
              setState(() {
                if (yeniDurum) {
                  _yerelFavoriler.add(ilan.id);
                  benimFavoriIlanIdleri.add(ilan.id);
                } else {
                  _yerelFavoriler.remove(ilan.id);
                  benimFavoriIlanIdleri.remove(ilan.id);
                }
              });
              servisi.pazarIlaniFavoriDegistir(
                ilan.id,
                yeniDurum,
                ilan.olusturanUid,
              );
            }

            return Stack(
              children: [
                ListView(
                  padding: EdgeInsets.fromLTRB(
                    14,
                    FloatingLiquidAppBar.topPadding(context, extra: 8),
                    14,
                    widget.gomuluMod ? 110 : 32,
                  ),
                  children: [
                    // 1. ÜST SEKME SEÇİCİ: İlanlar • Profilim (Yönetim Merkezi)
                    KeyedSubtree(
                      key: _pazarSekmeKey,
                      child: PanelGlassWidgets.buildCard(
                        context: context,
                        padding: const EdgeInsets.all(6),
                      child: Row(
                        children: [
                          _buildPazarTabChip(
                            index: 0,
                            label: 'Pazar İlanları',
                            icon: Icons.storefront_rounded,
                            isDark: isDark,
                          ),
                          const SizedBox(width: 6),
                          _buildPazarTabChip(
                            index: 1,
                            label: 'Profilim & İlanlarım',
                            icon: Icons.person_rounded,
                            isDark: isDark,
                          ),
                        ],
                      ),
                    ),
                    ),
                    const SizedBox(height: 10),

                    // SEKME 0: İLANLAR (Arama & Filtre Kontrol Çubuğu)
                    if (_seciliSekme == 0) ...[
                      // 1. ARAMA VE BİLDİRİM / ALARM ÇUBUĞU
                      KeyedSubtree(
                        key: _pazarAramaKey,
                        child: PanelGlassWidgets.buildCard(
                          context: context,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 3,
                        ),
                        child: Row(
                          children: [
                            SahaAnimasyonluIkon(
                              icon: LucideIcons.search,
                              size: 20,
                              color: _themeContrastIcon,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextField(
                                controller: _aramaCtrl,
                                onChanged: (val) {
                                  setState(() {
                                    _aramaMetni = val;
                                  });
                                },
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF102A43),
                                ),
                                decoration: InputDecoration(
                                  hintText:
                                      'İlan ara (iş, usta, şehir, kalıp, sıva...)',
                                  hintStyle: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.normal,
                                    color:
                                        isDark
                                            ? Colors.white38
                                            : Colors.black38,
                                  ),
                                  border: InputBorder.none,
                                  isDense: true,
                                  contentPadding: const EdgeInsets.symmetric(
                                    vertical: 9,
                                  ),
                                ),
                              ),
                            ),
                            if (_aramaMetni.isNotEmpty)
                              GestureDetector(
                                onTap: () {
                                  setState(() {
                                    _aramaCtrl.clear();
                                    _aramaMetni = '';
                                  });
                                },
                                child: const Padding(
                                  padding: EdgeInsets.symmetric(horizontal: 4),
                                  child: Icon(
                                    Icons.cancel_rounded,
                                    size: 18,
                                    color: Colors.grey,
                                  ),
                                ),
                              ),
                            const SizedBox(width: 4),
                            Container(
                              height: 18,
                              width: 1,
                              color: isDark ? Colors.white12 : Colors.black12,
                            ),
                            const SizedBox(width: 4),
                            // Alarm / Bildirim Butonu
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap:
                                  () => _ilanAlarmiModalAc(
                                    context: context,
                                    servisi: servisi,
                                    mevcutAlarmlar: benimAlarmlar,
                                  ),
                              child: Padding(
                                padding: const EdgeInsets.all(6),
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    SahaAnimasyonluIkon(
                                      icon: Icons.notifications_active_rounded,
                                      size: 20,
                                      color:
                                          benimAlarmlar.isNotEmpty
                                              ? const Color(0xFF0F7C86)
                                              : (isDark
                                                  ? Colors.white70
                                                  : Colors.black54),
                                    ),
                                    if (benimAlarmlar.isNotEmpty)
                                      Positioned(
                                        right: -2,
                                        top: -2,
                                        child: Container(
                                          padding: const EdgeInsets.all(3),
                                          decoration: const BoxDecoration(
                                            color: Color(0xFF0F7C86),
                                            shape: BoxShape.circle,
                                          ),
                                          constraints: const BoxConstraints(
                                            minWidth: 8,
                                            minHeight: 8,
                                          ),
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
                      const SizedBox(height: 8),
                      if (_turAktif) _buildDemoIlanKarti(context, isDark),

                      // 2. KATEGORİ SEÇİM ŞERİDİ (Yatay Kaydırılabilir)
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: Row(
                          children: [
                            _buildPazarKategoriFiltreChip(
                              label: 'Tüm İlanlar',
                              secili: _seciliKategori == 'tumu',
                              icon: Icons.grid_view_rounded,
                              isDark: isDark,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _seciliKategori = 'tumu');
                              },
                            ),
                            const SizedBox(width: 8),
                            _buildPazarKategoriFiltreChip(
                              label: 'İş İlanları',
                              secili: _seciliKategori == 'is_ilani',
                              icon: Icons.business_center_rounded,
                              isDark: isDark,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _seciliKategori = 'is_ilani');
                              },
                            ),
                            const SizedBox(width: 8),
                            _buildPazarKategoriFiltreChip(
                              label: 'Usta & Ekipler',
                              secili: _seciliKategori == 'usta_ekip',
                              icon: Icons.handyman_rounded,
                              isDark: isDark,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(() => _seciliKategori = 'usta_ekip');
                              },
                            ),
                            const SizedBox(width: 8),
                            _buildPazarKategoriFiltreChip(
                              label: 'Şirketler & Tedarik',
                              secili: _seciliKategori == 'sirket_vitrini',
                              icon: Icons.apartment_rounded,
                              isDark: isDark,
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(
                                  () => _seciliKategori = 'sirket_vitrini',
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // 3. ALT BİLGİ VE FİLTRE/SIRALAMA KONTROL ŞERİDİ
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 2),
                        child: Row(
                          children: [
                            // Sonuç Sayısı ve Temizle Butonu
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: SahaCanliRadarRozeti(
                                      etiket: '${filtreliIlanlar.length} Canlı İlan',
                                      kompakt: true,
                                    ),
                                  ),
                                  if (_aktifFiltreSayisi > 0 ||
                                      _aramaMetni.isNotEmpty) ...[
                                    const SizedBox(width: 6),
                                    GestureDetector(
                                      onTap: () {
                                        HapticFeedback.selectionClick();
                                        setState(() {
                                          _seciliKategori = 'tumu';
                                          _seciliInsaatKategorisi = 'tumu';
                                          _seciliSehir = 'Tüm Türkiye';
                                          _seciliSeviyeFiltre = 'tumu';
                                          _seciliUcretTipiFiltre = 'tumu';
                                          _seciliProjeTipi = 'tumu';
                                          _aramaCtrl.clear();
                                          _aramaMetni = '';
                                        });
                                      },
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.redAccent.withValues(
                                            alpha: 0.12,
                                          ),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: const [
                                            Icon(
                                              Icons.close_rounded,
                                              size: 11,
                                              color: Colors.redAccent,
                                            ),
                                            SizedBox(width: 2),
                                            Text(
                                              'Temizle',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: Colors.redAccent,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            // Detaylı Filtre Butonu
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () => _filtreModalAc(context),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      _aktifFiltreSayisi > 0
                                          ? _themePrimary.withValues(
                                            alpha: 0.15,
                                          )
                                          : (isDark
                                              ? Colors.white.withValues(
                                                alpha: 0.06,
                                              )
                                              : Colors.black.withValues(
                                                alpha: 0.04,
                                              )),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color:
                                        _aktifFiltreSayisi > 0
                                            ? _themePrimary.withValues(
                                              alpha: 0.5,
                                            )
                                            : (isDark
                                                ? Colors.white12
                                                : Colors.black12),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    SahaAnimasyonluIkon(
                                      icon: Icons.tune_rounded,
                                      size: 14,
                                      color:
                                          _aktifFiltreSayisi > 0
                                              ? _themePrimary
                                              : (isDark
                                                  ? Colors.white70
                                                  : Colors.black87),
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      _aktifFiltreSayisi > 0
                                          ? 'Filtre ($_aktifFiltreSayisi)'
                                          : 'Filtrele',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w700,
                                        color:
                                            _aktifFiltreSayisi > 0
                                                ? _themePrimary
                                                : (isDark
                                                    ? Colors.white70
                                                    : Colors.black87),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            // Sıralama Butonu
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: () {
                                HapticFeedback.selectionClick();
                                setState(
                                  () =>
                                      _siralaTarihYeniMi = !_siralaTarihYeniMi,
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      isDark
                                          ? Colors.white.withValues(alpha: 0.06)
                                          : Colors.black.withValues(
                                            alpha: 0.04,
                                          ),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color:
                                        isDark
                                            ? Colors.white12
                                            : Colors.black12,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.swap_vert_rounded,
                                      size: 14,
                                      color:
                                          isDark
                                              ? Colors.white70
                                              : Colors.black87,
                                    ),
                                    const SizedBox(width: 3),
                                    Text(
                                      _siralaTarihYeniMi ? 'En Yeni' : 'En Eski',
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
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),

                      // İLANLAR LİSTESİ
                      if (filtreliIlanlar.isEmpty)
                        PanelGlassWidgets.buildCard(
                          context: context,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: 24,
                              horizontal: 16,
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  Icons.search_off_rounded,
                                  size: 40,
                                  color: _themeContrastIcon,
                                ),
                                const SizedBox(height: 10),
                                Text(
                                  'Aramanıza uygun ilan bulunamadı.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color:
                                        isDark
                                            ? Colors.white70
                                            : Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...filtreliIlanlar.asMap().entries.map((entry) {
                          final index = entry.key;
                          final ilan = entry.value;
                          final fav = benimFavoriIlanIdleri.contains(ilan.id);
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: SahaKartGirisAnimasyonu(
                              index: index,
                              child: _buildKompaktIlanKarti(
                                context: context,
                                servisi: servisi,
                                ilan: ilan,
                                benimUid: uid,
                                benimAd: benimAd,
                                benimTelefon: benimProfil.telefon,
                                alarmEslesiyor: benimAlarmlar.any(
                                  (a) => a.ilanaUyuyorMu(ilan),
                                ),
                                anlasmalar: benimAnlasmalarim,
                                favorideMi: fav,
                                onFavoriToggle:
                                    (yeni) => favoriDegistir(ilan, yeni),
                                isDark: isDark,
                                benimProfil: benimProfil,
                              ),
                            ),
                          );
                        }),
                    ] else ...[
                      // SEKME 1: PROFİLİM & YÖNETİM MERKEZİ (İlanlarım, Favorilerim, Mesajlarım)
                      _buildProfilimMerkezi(
                        context: context,
                        servisi: servisi,
                        benimUid: uid,
                        benimAd: benimAd,
                        benimProfil: benimProfil,
                        ilanlarim: benimIlanlarim,
                        favorilerim: benimFavoriIlanlarim,
                        anlasmalarim: benimAnlasmalarim,
                        favoriIlanIdleri: benimFavoriIlanIdleri,
                        onFavoriToggle: favoriDegistir,
                        isDark: isDark,
                      ),
                    ],
                  ],
                ),

                Positioned(
                  right: 16,
                  bottom: widget.gomuluMod ? 100 : 24,
                  child: FloatingActionButton.extended(
                    key: _ilanVerFabKey,
                    heroTag: 'santiye_pazari_ilan_ac_fab',
                    backgroundColor: _themePrimary,
                    foregroundColor: Colors.white,
                    icon: const SahaAnimasyonluIkon(
                      icon: Icons.add_business_rounded,
                      size: 20,
                      color: Colors.white,
                    ),
                    label: const Text(
                      'İlan Aç',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    onPressed:
                        () => _yeniIlanDialogAc(
                          context,
                          servisi,
                          benimProfil,
                          benimAd,
                          mevcutIlanlar: benimIlanlarim,
                        ),
                  ),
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
        ),
        if (_turAktif && _pazarDogrulandiMi)
          InteractiveTourOverlay(
            steps: _buildTourSteps(),
            onFinish: _turBitir,
            onSkip: _turBitir,
          ),
      ],
    );
  }

  Widget _buildPazarTabChip({
    required int index,
    required String label,
    required IconData icon,
    required bool isDark,
  }) {
    final secili = _seciliSekme == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () {
          HapticFeedback.selectionClick();
          setState(() => _seciliSekme = index);
        },
        child: PanelGlassWidgets.buildInset(
          context: context,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          borderColor: secili ? _themeContrastIcon : null,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SahaAnimasyonluIkon(
                icon: icon,
                size: 16,
                color:
                    secili
                        ? _themeContrastIcon
                        : (isDark ? Colors.white60 : Colors.black54),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: secili ? FontWeight.w800 : FontWeight.w600,
                    color:
                        secili
                            ? _themeContrastIcon
                            : (isDark
                                ? Colors.white70
                                : const Color(0xFF102A43)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPazarKategoriFiltreChip({
    required String label,
    required bool secili,
    required IconData icon,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6.5),
        decoration: BoxDecoration(
          color:
              secili
                  ? _themePrimary
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : Colors.black.withValues(alpha: 0.04)),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color:
                secili
                    ? _themePrimary
                    : (isDark ? Colors.white12 : Colors.black12),
            width: secili ? 1.4 : 1,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SahaAnimasyonluIkon(
              icon: icon,
              size: 14,
              color:
                  secili
                      ? Colors.white
                      : (isDark ? Colors.white70 : const Color(0xFF102A43)),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: secili ? FontWeight.w800 : FontWeight.w600,
                color:
                    secili
                        ? Colors.white
                        : (isDark ? Colors.white70 : const Color(0xFF102A43)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// PROFİLİM MERKEZİ (İlanlarım, Favorilerim, Mesajlarım tek yerde)
  Widget _buildProfilimMerkezi({
    required BuildContext context,
    required FirestoreServisi servisi,
    required String benimUid,
    required String benimAd,
    required KullaniciSahaProfili benimProfil,
    required List<SantiyePazarIlani> ilanlarim,
    required List<SantiyePazarIlani> favorilerim,
    required List<PazarAnlasmaTeklifi> anlasmalarim,
    required Set<String> favoriIlanIdleri,
    required Function(SantiyePazarIlani ilan, bool yeni) onFavoriToggle,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Profil Kartı
        PanelGlassWidgets.buildCard(
          context: context,
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              PanelGlassWidgets.buildIconBadge(
                context: context,
                icon: KullaniciRolu.rolIkonu(benimProfil.kullaniciTipi),
                accentColor: _themeContrastIcon,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      benimAd,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: isDark ? Colors.white : const Color(0xFF102A43),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${KullaniciRolu.rolBasligi(benimProfil.kullaniciTipi)} • ${benimProfil.sehir.isNotEmpty ? benimProfil.sehir : "Türkiye"}',
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // 2. Alt Sekmeler: İlanlarım • Favorilerim • Mesajlarım • İş Geçmişim • Referanslarım • Referans Verdiklerim
        PanelGlassWidgets.buildCard(
          context: context,
          padding: const EdgeInsets.all(6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildSubTabItem(
                  label: 'İlanlarım (${ilanlarim.length})',
                  icon: Icons.list_alt_rounded,
                  selected: _profilAltSekme == 0,
                  onTap: () => setState(() => _profilAltSekme = 0),
                  isDark: isDark,
                ),
                const SizedBox(width: 4),
                _buildSubTabItem(
                  label: 'Favorilerim (${favorilerim.length})',
                  icon: Icons.favorite_rounded,
                  selected: _profilAltSekme == 1,
                  onTap: () => setState(() => _profilAltSekme = 1),
                  isDark: isDark,
                ),
                const SizedBox(width: 4),
                _buildSubTabItem(
                  label: 'Mesajlarım (${anlasmalarim.length})',
                  icon: Icons.chat_bubble_outline_rounded,
                  selected: _profilAltSekme == 2,
                  onTap: () => setState(() => _profilAltSekme = 2),
                  isDark: isDark,
                ),
                const SizedBox(width: 4),
                _buildSubTabItem(
                  label: 'İş Geçmişim',
                  icon: Icons.work_history_rounded,
                  selected: _profilAltSekme == 3,
                  onTap: () => setState(() => _profilAltSekme = 3),
                  isDark: isDark,
                ),
                const SizedBox(width: 4),
                _buildSubTabItem(
                  label: 'Referanslarım',
                  icon: Icons.verified_user_rounded,
                  selected: _profilAltSekme == 4,
                  onTap: () => setState(() => _profilAltSekme = 4),
                  isDark: isDark,
                ),
                const SizedBox(width: 4),
                _buildSubTabItem(
                  label: 'Referans Verdiklerim',
                  icon: Icons.rate_review_rounded,
                  selected: _profilAltSekme == 5,
                  onTap: () => setState(() => _profilAltSekme = 5),
                  isDark: isDark,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),

        // 3. Alt Sekme İçeriği
        if (_profilAltSekme == 0) ...[
          // İLAN YAYINLAMA HAKLARI KARTI
          Builder(
            builder: (ctx) {
              final limit = KullaniciIlanLimitServisi.limitHesapla(ilanlarim);
              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFF0F7C86).withValues(alpha: 0.15),
                      const Color(0xFF0E7490).withValues(alpha: 0.08),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFF0F7C86).withValues(alpha: 0.3),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.verified_user_rounded,
                          size: 18,
                          color: Color(0xFF0F7C86),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'İlan Yayınlama Haklarınız',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color:
                                isDark
                                    ? Colors.white
                                    : const Color(0xFF102A43),
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: (limit.yayinlayabilirMi
                                    ? const Color(0xFF10B981)
                                    : Colors.red)
                                .withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            limit.yayinlayabilirMi
                                ? 'Aktif Kota'
                                : 'Kota Doldu',
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w800,
                              color:
                                  limit.yayinlayabilirMi
                                      ? const Color(0xFF10B981)
                                      : Colors.red,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 10,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  isDark
                                      ? Colors.white.withValues(alpha: 0.05)
                                      : Colors.white.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Bu Haftaki Kalan',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${limit.kalanHaftalikHak} / ${IlanLimitDurumu.haftalikLimit} İlan',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F7C86),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              vertical: 8,
                              horizontal: 10,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  isDark
                                      ? Colors.white.withValues(alpha: 0.05)
                                      : Colors.white.withValues(alpha: 0.7),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Bu Ayki Kalan',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: Colors.grey,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${limit.kalanAylikHak} / ${IlanLimitDurumu.aylikLimit} İlan',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0E7490),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Haftada en fazla 1, ayda ise en fazla 4 ilan yayınlayabilirsiniz.',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: isDark ? Colors.white60 : Colors.black54,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          // İLANLARIM
          if (ilanlarim.isEmpty)
            PanelGlassWidgets.buildCard(
              context: context,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 24,
                  horizontal: 16,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.post_add_rounded,
                      size: 40,
                      color: _themeContrastIcon,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Henüz yayınlanmış bir ilanınız bulunmuyor.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _themePrimary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      icon: Icon(Icons.add_rounded, size: 18),
                      label: Text('Yeni İlan Yayınla'),
                      onPressed:
                          () => _yeniIlanDialogAc(
                            context,
                            servisi,
                            benimProfil,
                            benimAd,
                            mevcutIlanlar: ilanlarim,
                          ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...ilanlarim.map(
              (ilan) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildKompaktIlanKarti(
                  context: context,
                  servisi: servisi,
                  ilan: ilan,
                  benimUid: benimUid,
                  benimAd: benimAd,
                  benimTelefon: benimProfil.telefon,
                  alarmEslesiyor: false,
                  anlasmalar: anlasmalarim,
                  favorideMi: favoriIlanIdleri.contains(ilan.id),
                  onFavoriToggle: (yeni) => onFavoriToggle(ilan, yeni),
                  isDark: isDark,
                  benimProfil: benimProfil,
                ),
              ),
            ),
        ] else if (_profilAltSekme == 1) ...[
          // FAVORİLERİM
          if (favorilerim.isEmpty)
            PanelGlassWidgets.buildCard(
              context: context,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: 28,
                  horizontal: 16,
                ),
                child: Column(
                  children: [
                    Icon(
                      Icons.favorite_border_rounded,
                      size: 40,
                      color: Colors.redAccent,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Henüz favorilere eklediğiniz bir ilan yok.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pazardaki ilanların üzerindeki kalp ikonuna dokunarak favorilerinize ekleyebilirsiniz.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white54 : Colors.black45,
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ...favorilerim.map(
              (ilan) => Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildKompaktIlanKarti(
                  context: context,
                  servisi: servisi,
                  ilan: ilan,
                  benimUid: benimUid,
                  benimAd: benimAd,
                  benimTelefon: benimProfil.telefon,
                  alarmEslesiyor: false,
                  anlasmalar: anlasmalarim,
                  favorideMi: true,
                  onFavoriToggle: (yeni) => onFavoriToggle(ilan, yeni),
                  isDark: isDark,
                  benimProfil: benimProfil,
                ),
              ),
            ),
        ] else if (_profilAltSekme == 2) ...[
          // MESAJLARIM & ANLAŞMALAR
          _buildMesajlarVeAnlasmalarListesi(
            context: context,
            servisi: servisi,
            benimUid: benimUid,
            benimAd: benimAd,
            anlasmalar: anlasmalarim,
            isDark: isDark,
          ),
        ] else if (_profilAltSekme == 3) ...[
          // İŞ GEÇMİŞİM (PORTFÖY)
          _buildIsGecmisiListesi(
            context: context,
            servisi: servisi,
            benimUid: benimUid,
            isDark: isDark,
          ),
        ] else if (_profilAltSekme == 4) ...[
          // REFERANSLARIM (BANA GELEN)
          _buildReferanslarimListesi(
            context: context,
            servisi: servisi,
            benimUid: benimUid,
            benimAd: benimAd,
            isDark: isDark,
          ),
        ] else ...[
          // REFERANS VERDİKLERİM
          _buildVerilenReferanslarListesi(
            context: context,
            servisi: servisi,
            benimUid: benimUid,
            isDark: isDark,
          ),
        ],
      ],
    );
  }

  Widget _buildSubTabItem({
    required String label,
    required IconData icon,
    required bool selected,
    required VoidCallback onTap,
    required bool isDark,
  }) {
    final activeBg = _themePrimary;
    final activeText =
        ThemeData.estimateBrightnessForColor(activeBg) == Brightness.light
            ? const Color(0xFF0F172A)
            : Colors.white;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
        decoration: BoxDecoration(
          color:
              selected
                  ? activeBg
                  : (isDark
                      ? Colors.white.withValues(alpha: 0.05)
                      : Colors.black.withValues(alpha: 0.03)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SahaAnimasyonluIkon(
              icon: icon,
              size: 14,
              color:
                  selected
                      ? activeText
                      : (isDark ? Colors.white60 : Colors.black54),
            ),
            const SizedBox(width: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color:
                    selected
                        ? activeText
                        : (isDark ? Colors.white70 : Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 5 Yıldızlı Puan Gösterici
  Widget _buildYildizPuani(
    double puan, {
    double size = 15,
    Color color = const Color(0xFFF59E0B),
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final double diff = puan - index;
        IconData icon;
        if (diff >= 1.0) {
          icon = Icons.star_rounded;
        } else if (diff >= 0.5) {
          icon = Icons.star_half_rounded;
        } else {
          icon = Icons.star_border_rounded;
        }
        return Icon(icon, size: size, color: color);
      }),
    );
  }

  /// Form Girdi Alanı Yardımcısı
  Widget _buildFormInput({
    required TextEditingController controller,
    required String label,
    String? hint,
    IconData? icon,
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    required bool isDark,
  }) {
    return Builder(
      builder: (context) {
        return PanelGlassWidgets.buildInset(
          context: context,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: TextField(
            controller: controller,
            maxLines: maxLines,
            keyboardType: keyboardType,
            style: TextStyle(
              fontSize: 13,
              color: isDark ? Colors.white : const Color(0xFF102A43),
            ),
            decoration: InputDecoration(
              labelText: label,
              labelStyle: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
              hintText: hint,
              hintStyle: TextStyle(
                fontSize: 11.5,
                color: isDark ? Colors.white30 : Colors.black38,
              ),
              prefixIcon:
                  icon != null
                      ? Icon(icon, size: 18, color: _themeContrastIcon)
                      : null,
              border: InputBorder.none,
            ),
          ),
        );
      },
    );
  }

  /// İlan Yayınlayan Kişinin / Şirketin Geçmiş İşleri, Yorumları ve Referansları Modalı
  Future<void> _yayinlayanProfiliVeReferanslariModalAc({
    required BuildContext context,
    required FirestoreServisi servisi,
    required String hedefUid,
    required String hedefAd,
    required String hedefBrans,
    required String hedefSeviye,
    required String hedefSirket,
    required String hedefSehir,
    required String hedefTelefon,
    required String benimUid,
    required String benimAd,
    String? hedefHakkinda,
    String? hedefWebSitesi,
    List<String>? hedefFotograflar,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    int profilModalSekme =
        0; // 0: Geçmiş İşler & Portföy, 1: Referanslar & Yorumlar

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final activeBg = _themePrimary;
            final activeFg =
                ThemeData.estimateBrightnessForColor(activeBg) ==
                        Brightness.light
                    ? const Color(0xFF0F172A)
                    : Colors.white;

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
              ),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
              child: PanelGlassWidgets.buildModalSheet(
                context: ctx,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Header & Kapat Butonu
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        PanelGlassWidgets.buildIconBadge(
                          context: ctx,
                          icon: Icons.business_center_rounded,
                          accentColor: _themeContrastIcon,
                          compact: false,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                hedefAd,
                                style: TextStyle(
                                  fontSize: 16.5,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF102A43),
                                ),
                              ),
                              if (hedefSirket.isNotEmpty)
                                Text(
                                  hedefSirket,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: _themeContrastIcon,
                                  ),
                                ),
                              Text(
                                '$hedefBrans • $hedefSeviye • ${hedefSehir.isNotEmpty ? hedefSehir : "Türkiye"}',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color:
                                      isDark ? Colors.white60 : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (hedefUid != benimUid)
                          PopupMenuButton<String>(
                            icon: const Icon(Icons.more_vert_rounded, size: 20),
                            tooltip: 'Kullanıcı İşlemleri',
                            onSelected: (val) {
                              if (val == 'engelle') {
                                Navigator.pop(ctx);
                                _kullaniciEngelleOnayDialog(
                                  context: context,
                                  servisi: servisi,
                                  hedefUid: hedefUid,
                                  hedefAd: hedefAd,
                                );
                              }
                            },
                            itemBuilder: (pCtx) => [
                              const PopupMenuItem(
                                value: 'engelle',
                                child: Row(
                                  children: [
                                    Icon(Icons.block_rounded, color: Colors.orangeAccent, size: 20),
                                    SizedBox(width: 8),
                                    Text('Kullanıcıyı Engelle', style: TextStyle(fontSize: 13)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded, size: 20),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),

                    // Web Sitesi Butonu (Varsa)
                    if (hedefWebSitesi != null &&
                        hedefWebSitesi.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      InkWell(
                        onTap: () => _webSitesiAc(hedefWebSitesi),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _themePrimary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: _themePrimary.withValues(alpha: 0.3),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.language_rounded,
                                size: 15,
                                color: _themeContrastIcon,
                              ),
                              const SizedBox(width: 6),
                              Flexible(
                                child: Text(
                                  hedefWebSitesi,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: _themeContrastIcon,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                Icons.open_in_new_rounded,
                                size: 13,
                                color: _themeContrastIcon,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // Tanıtım & Hakkında (Varsa)
                    if (hedefHakkinda != null &&
                        hedefHakkinda.trim().isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color:
                              isDark
                                  ? Colors.white.withValues(alpha: 0.05)
                                  : Colors.black.withValues(alpha: 0.03),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: (isDark
                                    ? Colors.white
                                    : Colors.black)
                                .withValues(alpha: 0.06),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Icon(
                                  Icons.info_outline_rounded,
                                  size: 13,
                                  color: _themeContrastIcon,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'Tanıtım & Açıklama',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: _themeContrastIcon,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              hedefHakkinda,
                              style: TextStyle(
                                fontSize: 12,
                                height: 1.35,
                                color:
                                    isDark
                                        ? Colors.white70
                                        : const Color(0xFF334E68),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Çalışma & Referans Fotoğrafları Galerisi (Varsa)
                    if (hedefFotograflar != null &&
                        hedefFotograflar.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.photo_library_outlined,
                                size: 13,
                                color: _themeContrastIcon,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Çalışma & Proje Fotoğrafları (${hedefFotograflar.length})',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: _themeContrastIcon,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          SizedBox(
                            height: 80,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: hedefFotograflar.length,
                              separatorBuilder:
                                  (_, __) => const SizedBox(width: 8),
                              itemBuilder: (ctx, idx) {
                                final imgUrl = hedefFotograflar[idx];
                                return InkWell(
                                  borderRadius: BorderRadius.circular(10),
                                  onTap:
                                      () => _fotografBuyutDialog(
                                        context,
                                        imgUrl,
                                      ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: PazarGorselYardimcisi.buildGorsel(
                                      imgUrl,
                                      width: 110,
                                      height: 80,
                                      fit: BoxFit.cover,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 12),

                    // Sekme Seçici: [Geçmiş İşler & Portföy] • [Referanslar & Yorumlar]
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color:
                            isDark
                                ? Colors.white10
                                : Colors.black.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap:
                                  () =>
                                      setModalState(() => profilModalSekme = 0),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      profilModalSekme == 0
                                          ? activeBg
                                          : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    'Geçmiş İşler & Portföy',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          profilModalSekme == 0
                                              ? activeFg
                                              : (isDark
                                                  ? Colors.white70
                                                  : Colors.black87),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap:
                                  () =>
                                      setModalState(() => profilModalSekme = 1),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color:
                                      profilModalSekme == 1
                                          ? activeBg
                                          : Colors.transparent,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Center(
                                  child: Text(
                                    'Referanslar & Yorumlar',
                                    style: TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          profilModalSekme == 1
                                              ? activeFg
                                              : (isDark
                                                  ? Colors.white70
                                                  : Colors.black87),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Sekme İçerikleri
                    Expanded(
                      child: SingleChildScrollView(
                        child:
                            profilModalSekme == 0
                                ? _buildGecmisIslerView(
                                  ctx: ctx,
                                  servisi: servisi,
                                  uid: hedefUid,
                                  isDark: isDark,
                                )
                                : _buildReferanslarView(
                                  ctx: ctx,
                                  servisi: servisi,
                                  hedefUid: hedefUid,
                                  isDark: isDark,
                                ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Alt Aksiyon Butonu: Referans / Yorum Ekle (Kendi profili değilse)
                    if (hedefUid != benimUid)
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD97706),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        icon: const Icon(Icons.rate_review_rounded, size: 18),
                        label: const Text(
                          'Bu Firmaya / Ustaya Referans & Yorum Yaz',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        onPressed: () {
                          _referansEkleModalAc(
                            context: context,
                            servisi: servisi,
                            hedefUid: hedefUid,
                            hedefAd: hedefAd,
                            benimUid: benimUid,
                            benimAd: benimAd,
                          );
                        },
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

  /// Kullanıcının Geçmiş İşleri & Portföy Görünümü
  Widget _buildGecmisIslerView({
    required BuildContext ctx,
    required FirestoreServisi servisi,
    required String uid,
    required bool isDark,
  }) {
    return FutureBuilder<List<KullaniciIsGecmisi>>(
      future: servisi.getKullaniciIsGecmisi(uid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final raw = snapshot.data ?? const [];
        final list =
            raw.isNotEmpty
                ? raw
                : (uid.startsWith('seed_')
                    ? _ornekKullaniciIsGecmisi(uid)
                    : const <KullaniciIsGecmisi>[]);
        if (list.isEmpty) {
          return PanelGlassWidgets.buildInset(
            context: ctx,
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
            child: Column(
              children: [
                Icon(
                  Icons.folder_open_rounded,
                  size: 42,
                  color: _themeContrastIcon,
                ),
                const SizedBox(height: 10),
                Text(
                  'Henüz kayıtlı geçmiş iş / proje bulunmuyor.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Kullanıcı henüz tamamladığı projeleri portföyüne eklememiş.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ),
              ],
            ),
          );
        }

        return Column(
          children:
              list.map((item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: PanelGlassWidgets.buildInset(
                    context: ctx,
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.projeAdi,
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF102A43),
                                ),
                              ),
                            ),
                            if (item.tamamlanmaYili.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF0F7C86,
                                  ).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item.tamamlanmaYili,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: _themeContrastIcon,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        if (item.isVerenVeyaSirket.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'İşveren / Ana Yüklenici: ${item.isVerenVeyaSirket}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (item.rolVeyaKapsam.isNotEmpty)
                              _buildMiniBadge(
                                icon: Icons.handyman_rounded,
                                text: item.rolVeyaKapsam,
                                color: _themeContrastIcon,
                              ),
                            if (item.metrajVeyaBuyukluk.isNotEmpty)
                              _buildMiniBadge(
                                icon: Icons.straighten_rounded,
                                text: item.metrajVeyaBuyukluk,
                                color: const Color(0xFFD97706),
                              ),
                            if (item.sehir.isNotEmpty)
                              _buildMiniBadge(
                                icon: Icons.location_on_rounded,
                                text: item.sehir,
                                color: const Color(0xFF0E7490),
                              ),
                          ],
                        ),
                        if (item.aciklama.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            item.aciklama,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }).toList(),
        );
      },
    );
  }

  /// Kullanıcının Referansları & Yorumları Görünümü
  Widget _buildReferanslarView({
    required BuildContext ctx,
    required FirestoreServisi servisi,
    required String hedefUid,
    required bool isDark,
  }) {
    return StreamBuilder<List<KullaniciReferansi>>(
      stream: servisi.getKullaniciReferanslariStream(hedefUid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final raw = snapshot.data ?? const [];
        final list =
            raw.isNotEmpty
                ? raw
                : (hedefUid.startsWith('seed_')
                    ? _ornekKullaniciReferanslari(hedefUid)
                    : const <KullaniciReferansi>[]);
        if (list.isEmpty) {
          return PanelGlassWidgets.buildInset(
            context: ctx,
            padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
            child: Column(
              children: [
                const Icon(
                  Icons.star_outline_rounded,
                  size: 42,
                  color: Color(0xFFD97706),
                ),
                const SizedBox(height: 10),
                Text(
                  'Henüz referans veya değerlendirme bulunmuyor.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white70 : Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Birlikte çalıştığınız müteahhit veya ustalar yorum bıraktığında burada gözükecektir.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ),
              ],
            ),
          );
        }

        final double toplamPuan =
            list.fold(0.0, (total, r) => total + r.puan);
        final double ortalama =
            list.isNotEmpty ? toplamPuan / list.length : 5.0;

        return Column(
          children: [
            // Özet Puan Kartı
            PanelGlassWidgets.buildInset(
              context: ctx,
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            ortalama.toStringAsFixed(1),
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color:
                                  isDark
                                      ? Colors.white
                                      : const Color(0xFF102A43),
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildYildizPuani(ortalama, size: 16),
                        ],
                      ),
                      Text(
                        '${list.length} Doğrulanmış Referans & Yorum',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            // Referans Kartları
            ...list.map((ref) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PanelGlassWidgets.buildInset(
                  context: ctx,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  ref.referansVerenSirket.isNotEmpty
                                      ? ref.referansVerenSirket
                                      : ref.referansVerenAd,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w800,
                                    color:
                                        isDark
                                            ? Colors.white
                                            : const Color(0xFF102A43),
                                  ),
                                ),
                                if (ref.referansVerenSirket.isNotEmpty &&
                                    ref.referansVerenAd.isNotEmpty)
                                  Text(
                                    '${ref.referansVerenAd}${ref.referansVerenUnvan.isNotEmpty ? " • ${ref.referansVerenUnvan}" : ""}',
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w600,
                                      color: _themeContrastIcon,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          _buildYildizPuani(ref.puan, size: 14),
                        ],
                      ),
                      if (ref.projeAdi.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Proje: ${ref.projeAdi}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFFD97706),
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        '“${ref.yorum}”',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontStyle: FontStyle.italic,
                          height: 1.35,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                      if (ref.referansVerenTelefon.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.phone_in_talk_rounded,
                              size: 12,
                              color: _themeContrastIcon,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Teyit: ${ref.referansVerenTelefon}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: _themeContrastIcon,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          ],
        );
      },
    );
  }

  /// Yeni Referans & Yorum Ekleme Modalı
  Future<void> _referansEkleModalAc({
    required BuildContext context,
    required FirestoreServisi servisi,
    required String hedefUid,
    required String hedefAd,
    required String benimUid,
    required String benimAd,
    bool hariciReferansMi = false,
  }) async {
    final sirketCtrl = TextEditingController();
    final yetkiliCtrl = TextEditingController(
      text: hariciReferansMi ? '' : benimAd,
    );
    final unvanCtrl = TextEditingController();
    final telefonCtrl = TextEditingController();
    final projeCtrl = TextEditingController();
    final yorumCtrl = TextEditingController();
    double secilenPuan = 5.0;
    bool kaydediliyor = false;

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: PanelGlassWidgets.buildModalSheet(
                context: ctx,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              hariciReferansMi
                                  ? 'Dış Referans & Tavsiye Ekle'
                                  : '$hedefAd İçin Referans & Yorum Yaz',
                              style: TextStyle(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w800,
                                color:
                                    isDark
                                        ? Colors.white
                                        : const Color(0xFF102A43),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Yıldız Puan Seçici
                      Center(
                        child: Column(
                          children: [
                            Text(
                              'Puanınız: ${secilenPuan.toInt()} / 5',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(5, (index) {
                                final starVal = index + 1.0;
                                return IconButton(
                                  icon: Icon(
                                    starVal <= secilenPuan
                                        ? Icons.star_rounded
                                        : Icons.star_border_rounded,
                                    size: 32,
                                    color: const Color(0xFFF59E0B),
                                  ),
                                  onPressed: () {
                                    setModalState(() => secilenPuan = starVal);
                                  },
                                );
                              }),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),

                      _buildFormInput(
                        controller: sirketCtrl,
                        label: 'Referans Olan Firma / Şirket Adı',
                        hint: 'Örn: Sinpaş GYO, Kalyon Yapı, Demir İnşaat',
                        icon: Icons.apartment_rounded,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            child: _buildFormInput(
                              controller: yetkiliCtrl,
                              label: 'Yetkili Adı',
                              hint: 'Örn: Ahmet Yılmaz',
                              icon: Icons.person_outline_rounded,
                              isDark: isDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildFormInput(
                              controller: unvanCtrl,
                              label: 'Görevi / Unvanı',
                              hint: 'Örn: Proje Müdürü',
                              icon: Icons.badge_outlined,
                              isDark: isDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            child: _buildFormInput(
                              controller: projeCtrl,
                              label: 'Birlikte Çalışılan Proje',
                              hint: 'Örn: Ataşehir Konakları',
                              icon: Icons.construction_rounded,
                              isDark: isDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildFormInput(
                              controller: telefonCtrl,
                              label: 'Teyit Telefonu (Opsiyonel)',
                              hint: '0532 ...',
                              icon: Icons.phone_outlined,
                              keyboardType: TextInputType.phone,
                              isDark: isDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      _buildFormInput(
                        controller: yorumCtrl,
                        label: 'Referans Yorumu & Değerlendirme *',
                        hint:
                            'İşçilik kalitesi, teslim süresi ve iş ahlakı hakkında detaylı yorumunuz...',
                        icon: Icons.comment_outlined,
                        maxLines: 4,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 16),

                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD97706),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed:
                            kaydediliyor
                                ? null
                                : () async {
                                  if (yorumCtrl.text.trim().isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Lütfen referans yorumu yazınız.',
                                        ),
                                        backgroundColor: Colors.redAccent,
                                      ),
                                    );
                                    return;
                                  }
                                  setModalState(() => kaydediliyor = true);
                                  final ref = KullaniciReferansi(
                                    id:
                                        'ref_${DateTime.now().millisecondsSinceEpoch}',
                                    hedefUid: hedefUid,
                                    hedefAd: hedefAd,
                                    referansVerenUid:
                                        hariciReferansMi ? hedefUid : benimUid,
                                    referansVerenAd:
                                        yetkiliCtrl.text.trim().isNotEmpty
                                            ? yetkiliCtrl.text.trim()
                                            : benimAd,
                                    referansVerenSirket: sirketCtrl.text.trim(),
                                    referansVerenUnvan: unvanCtrl.text.trim(),
                                    referansVerenTelefon:
                                        telefonCtrl.text.trim(),
                                    projeAdi: projeCtrl.text.trim(),
                                    yorum: yorumCtrl.text.trim(),
                                    puan: secilenPuan,
                                    tarih: DateTime.now(),
                                  );
                                  await servisi.referansKaydet(ref);
                                  if (!context.mounted) return;
                                  Navigator.pop(ctx);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Referans ve değerlendirme başarıyla kaydedildi.',
                                      ),
                                      backgroundColor: Color(0xFF10B981),
                                    ),
                                  );
                                },
                        child: Text(
                          kaydediliyor
                              ? 'Kaydediliyor...'
                              : 'Referansı Kaydet & Yayınla',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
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

  /// Yeni Geçmiş İş / Proje Ekleme Modalı
  Future<void> _yeniIsGecmisiModalAc({
    required BuildContext context,
    required FirestoreServisi servisi,
    required String benimUid,
  }) async {
    final projeCtrl = TextEditingController();
    final isVerenCtrl = TextEditingController();
    final rolCtrl = TextEditingController();
    final sehirCtrl = TextEditingController();
    final yilCtrl = TextEditingController();
    final metrajCtrl = TextEditingController();
    final aciklamaCtrl = TextEditingController();
    bool kaydediliyor = false;

    await showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.90,
              ),
              padding: EdgeInsets.fromLTRB(
                16,
                16,
                16,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: PanelGlassWidgets.buildModalSheet(
                context: ctx,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              'Tamamlanan Yeni Proje / İş Ekle',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color:
                                    isDark
                                        ? Colors.white
                                        : const Color(0xFF102A43),
                              ),
                            ),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close_rounded, size: 20),
                            onPressed: () => Navigator.pop(ctx),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      _buildFormInput(
                        controller: projeCtrl,
                        label: 'Proje / Şantiye Adı *',
                        hint: 'Örn: Kartal Kentsel Dönüşüm Projesi',
                        icon: Icons.apartment_rounded,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 10),

                      _buildFormInput(
                        controller: isVerenCtrl,
                        label: 'İşveren / Ana Yüklenici Firma',
                        hint: 'Örn: Sinpaş GYO, Taşyapı, Ahmet Bey',
                        icon: Icons.domain_rounded,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            child: _buildFormInput(
                              controller: rolCtrl,
                              label: 'Yapılan İş & Kapsam',
                              hint: 'Örn: Kalıp & Demir (8 Kişi)',
                              icon: Icons.handyman_rounded,
                              isDark: isDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildFormInput(
                              controller: sehirCtrl,
                              label: 'Şehir / Konum',
                              hint: 'Örn: İstanbul / Kartal',
                              icon: Icons.location_on_outlined,
                              isDark: isDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      Row(
                        children: [
                          Expanded(
                            child: _buildFormInput(
                              controller: yilCtrl,
                              label: 'Tamamlanma Yılı / Dönem',
                              hint: 'Örn: 2024',
                              icon: Icons.calendar_today_rounded,
                              isDark: isDark,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _buildFormInput(
                              controller: metrajCtrl,
                              label: 'Büyüklük / Metraj',
                              hint: 'Örn: 18.000 m², 4 Katlı',
                              icon: Icons.straighten_rounded,
                              isDark: isDark,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      _buildFormInput(
                        controller: aciklamaCtrl,
                        label: 'Proje Notu & Detayları',
                        hint:
                            'Kullanılan teknikler, süre, ekip performansı hakkında detaylar...',
                        icon: Icons.notes_rounded,
                        maxLines: 3,
                        isDark: isDark,
                      ),
                      const SizedBox(height: 16),

                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _themePrimary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed:
                            kaydediliyor
                                ? null
                                : () async {
                                  if (projeCtrl.text.trim().isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Lütfen proje adını giriniz.',
                                        ),
                                        backgroundColor: Colors.redAccent,
                                      ),
                                    );
                                    return;
                                  }
                                  setModalState(() => kaydediliyor = true);
                                  final isGecmisi = KullaniciIsGecmisi(
                                    id:
                                        'is_${DateTime.now().millisecondsSinceEpoch}',
                                    kullaniciUid: benimUid,
                                    projeAdi: projeCtrl.text.trim(),
                                    isVerenVeyaSirket: isVerenCtrl.text.trim(),
                                    rolVeyaKapsam: rolCtrl.text.trim(),
                                    sehir: sehirCtrl.text.trim(),
                                    tamamlanmaYili: yilCtrl.text.trim(),
                                    metrajVeyaBuyukluk: metrajCtrl.text.trim(),
                                    aciklama: aciklamaCtrl.text.trim(),
                                    tarih: DateTime.now(),
                                  );
                                  await servisi.isGecmisiEkle(
                                    isGecmisi.toMap(),
                                  );
                                  if (!context.mounted) return;
                                  Navigator.pop(ctx);
                                  setState(() {});
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Geçmiş iş / proje başarıyla eklendi.',
                                      ),
                                      backgroundColor: Color(0xFF10B981),
                                    ),
                                  );
                                },
                        child: Text(
                          kaydediliyor
                              ? 'Kaydediliyor...'
                              : 'Projeyi Portföye Ekle',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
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

  /// Profilim: İş Geçmişim Sekmesi
  Widget _buildIsGecmisiListesi({
    required BuildContext context,
    required FirestoreServisi servisi,
    required String benimUid,
    required bool isDark,
  }) {
    return FutureBuilder<List<KullaniciIsGecmisi>>(
      future: servisi.getKullaniciIsGecmisi(benimUid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final list = snapshot.data ?? const [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Üst Başlık & Ekle Butonu
            PanelGlassWidgets.buildCard(
              context: context,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.work_history_rounded,
                    size: 20,
                    color: _themeContrastIcon,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tamamlanan Projeler & Portföy (${list.length})',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color:
                                isDark ? Colors.white : const Color(0xFF102A43),
                          ),
                        ),
                        Text(
                          'Müteahhit ve müşterilerin görmesi için geçmiş işlerinizi vitrine koyun',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _themePrimary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text(
                      'İş Ekle',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onPressed:
                        () => _yeniIsGecmisiModalAc(
                          context: context,
                          servisi: servisi,
                          benimUid: benimUid,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            if (list.isEmpty)
              PanelGlassWidgets.buildCard(
                context: context,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 28,
                    horizontal: 16,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.folder_special_outlined,
                        size: 42,
                        color: _themeContrastIcon,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Henüz iş geçmişi eklemediniz.',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Tamamladığınız konut, villa, tadilat veya kaba yapı işlerini ekleyerek ilanlarınızın güvenilirliğini artırın.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white54 : Colors.black45,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _themePrimary,
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('İlk Projeyi Ekle'),
                        onPressed:
                            () => _yeniIsGecmisiModalAc(
                              context: context,
                              servisi: servisi,
                              benimUid: benimUid,
                            ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...list.map((item) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PanelGlassWidgets.buildCard(
                    context: context,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                item.projeAdi,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF102A43),
                                ),
                              ),
                            ),
                            if (item.tamamlanmaYili.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(
                                    0xFF0F7C86,
                                  ).withValues(alpha: 0.15),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item.tamamlanmaYili,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                    color: _themeContrastIcon,
                                  ),
                                ),
                              ),
                            const SizedBox(width: 4),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: Colors.redAccent,
                              ),
                              tooltip: 'Sil',
                              onPressed: () async {
                                final onay = await showDialog<bool>(
                                  context: context,
                                  builder:
                                      (dCtx) => AlertDialog(
                                        title: const Text('Projeyi Sil'),
                                        content: Text(
                                          '“${item.projeAdi}” iş geçmişinizden kaldırılsın mı?',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed:
                                                () =>
                                                    Navigator.pop(dCtx, false),
                                            child: const Text('Vazgeç'),
                                          ),
                                          TextButton(
                                            onPressed:
                                                () => Navigator.pop(dCtx, true),
                                            child: const Text(
                                              'Sil',
                                              style: TextStyle(
                                                color: Colors.redAccent,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                );
                                if (onay == true) {
                                  await servisi.isGecmisiSil(item.id);
                                  setState(() {});
                                }
                              },
                            ),
                          ],
                        ),
                        if (item.isVerenVeyaSirket.isNotEmpty) ...[
                          const SizedBox(height: 2),
                          Text(
                            'İşveren / Yüklenici: ${item.isVerenVeyaSirket}',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            if (item.rolVeyaKapsam.isNotEmpty)
                              _buildMiniBadge(
                                icon: Icons.handyman_rounded,
                                text: item.rolVeyaKapsam,
                                color: _themeContrastIcon,
                              ),
                            if (item.metrajVeyaBuyukluk.isNotEmpty)
                              _buildMiniBadge(
                                icon: Icons.straighten_rounded,
                                text: item.metrajVeyaBuyukluk,
                                color: const Color(0xFFD97706),
                              ),
                            if (item.sehir.isNotEmpty)
                              _buildMiniBadge(
                                icon: Icons.location_on_rounded,
                                text: item.sehir,
                                color: const Color(0xFF0E7490),
                              ),
                          ],
                        ),
                        if (item.aciklama.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            item.aciklama,
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.35,
                              color: isDark ? Colors.white70 : Colors.black87,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  /// Profilim: Referanslarım (Bana Gelen) Sekmesi
  Widget _buildReferanslarimListesi({
    required BuildContext context,
    required FirestoreServisi servisi,
    required String benimUid,
    required String benimAd,
    required bool isDark,
  }) {
    return StreamBuilder<List<KullaniciReferansi>>(
      stream: servisi.getKullaniciReferanslariStream(benimUid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final list = snapshot.data ?? const [];
        final double toplamPuan = list.fold(0.0, (s, r) => s + r.puan);
        final double ort = list.isNotEmpty ? toplamPuan / list.length : 5.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Üst Başlık & Puan & Dış Referans Ekle Butonu
            PanelGlassWidgets.buildCard(
              context: context,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.verified_user_rounded,
                    size: 22,
                    color: Color(0xFF10B981),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              'Referanslarım (${list.length})',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color:
                                    isDark
                                        ? Colors.white
                                        : const Color(0xFF102A43),
                              ),
                            ),
                            if (list.isNotEmpty) ...[
                              const SizedBox(width: 6),
                              _buildYildizPuani(ort, size: 13),
                              const SizedBox(width: 4),
                              Text(
                                ort.toStringAsFixed(1),
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ],
                        ),
                        Text(
                          'Müşterilerinizden ve çalıştığınız şirketlerden gelen onaylı referanslar',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      elevation: 0,
                    ),
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text(
                      'Referans Ekle',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    onPressed:
                        () => _referansEkleModalAc(
                          context: context,
                          servisi: servisi,
                          hedefUid: benimUid,
                          hedefAd: benimAd,
                          benimUid: benimUid,
                          benimAd: benimAd,
                          hariciReferansMi: true,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            if (list.isEmpty)
              PanelGlassWidgets.buildCard(
                context: context,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 28,
                    horizontal: 16,
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.star_outline_rounded,
                        size: 42,
                        color: Color(0xFFD97706),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Henüz bir referansınız veya değerlendirmeniz yok.',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Pazarda birlikte çalıştığınız müteahhit veya ustalar ilan detayınızdan size referans yazabilir. Ayrıca geçmişte çalıştığınız şirketleri "Referans Ekle" ile kendiniz de portföyünüze kaydedebilirsiniz.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white54 : Colors.black45,
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD97706),
                          foregroundColor: Colors.white,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Dış Referans Ekle'),
                        onPressed:
                            () => _referansEkleModalAc(
                              context: context,
                              servisi: servisi,
                              hedefUid: benimUid,
                              hedefAd: benimAd,
                              benimUid: benimUid,
                              benimAd: benimAd,
                              hariciReferansMi: true,
                            ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...list.map((ref) {
                final benimYazdigim = ref.referansVerenUid == benimUid;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PanelGlassWidgets.buildCard(
                    context: context,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ref.referansVerenSirket.isNotEmpty
                                        ? ref.referansVerenSirket
                                        : ref.referansVerenAd,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          isDark
                                              ? Colors.white
                                              : const Color(0xFF102A43),
                                    ),
                                  ),
                                  if (ref.referansVerenSirket.isNotEmpty &&
                                      ref.referansVerenAd.isNotEmpty)
                                    Text(
                                      '${ref.referansVerenAd}${ref.referansVerenUnvan.isNotEmpty ? " • ${ref.referansVerenUnvan}" : ""}',
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: _themeContrastIcon,
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            _buildYildizPuani(ref.puan, size: 14),
                            if (benimYazdigim) ...[
                              const SizedBox(width: 4),
                              IconButton(
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  size: 18,
                                  color: Colors.redAccent,
                                ),
                                tooltip: 'Referansı Sil',
                                onPressed: () async {
                                  final onay = await showDialog<bool>(
                                    context: context,
                                    builder:
                                        (dCtx) => AlertDialog(
                                          title: const Text('Referansı Sil'),
                                          content: const Text(
                                            'Bu referans kaydı kaldırılsın mı?',
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed:
                                                  () => Navigator.pop(
                                                    dCtx,
                                                    false,
                                                  ),
                                              child: const Text('Vazgeç'),
                                            ),
                                            TextButton(
                                              onPressed:
                                                  () =>
                                                      Navigator.pop(dCtx, true),
                                              child: const Text(
                                                'Sil',
                                                style: TextStyle(
                                                  color: Colors.redAccent,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                  );
                                  if (onay == true) {
                                    await servisi.referansSil(ref.id);
                                  }
                                },
                              ),
                            ],
                          ],
                        ),
                        if (ref.projeAdi.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Çalışılan Proje: ${ref.projeAdi}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFD97706),
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          '“${ref.yorum}”',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontStyle: FontStyle.italic,
                            height: 1.35,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                        if (ref.referansVerenTelefon.isNotEmpty) ...[
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Icon(
                                Icons.phone_in_talk_rounded,
                                size: 12,
                                color: _themeContrastIcon,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'Teyit: ${ref.referansVerenTelefon}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: _themeContrastIcon,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  /// Profilim: Referans Verdiklerim Sekmesi
  Widget _buildVerilenReferanslarListesi({
    required BuildContext context,
    required FirestoreServisi servisi,
    required String benimUid,
    required bool isDark,
  }) {
    return StreamBuilder<List<KullaniciReferansi>>(
      stream: servisi.getVerilenReferanslarStream(benimUid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 32),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final list = snapshot.data ?? const [];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PanelGlassWidgets.buildCard(
              context: context,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Icon(
                    Icons.rate_review_rounded,
                    size: 22,
                    color: _themeContrastIcon,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Referans Verdiklerim (${list.length})',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color:
                                isDark ? Colors.white : const Color(0xFF102A43),
                          ),
                        ),
                        Text(
                          'Pazardaki ustalara ve şirketlere yazdığınız referans ve değerlendirmeler',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: isDark ? Colors.white60 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),

            if (list.isEmpty)
              PanelGlassWidgets.buildCard(
                context: context,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 28,
                    horizontal: 16,
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.edit_note_rounded,
                        size: 42,
                        color: _themeContrastIcon,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        'Henüz kimseye referans vermediniz.',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w800,
                          color: isDark ? Colors.white70 : Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Şantiye Pazarındaki ilan detaylarına giderek iş yaptığınız güvenilir usta ve şirketlere referans mektubu yazabilirsiniz.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          color: isDark ? Colors.white54 : Colors.black45,
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              ...list.map((ref) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PanelGlassWidgets.buildCard(
                    context: context,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    ref.hedefAd.isNotEmpty
                                        ? ref.hedefAd
                                        : 'İlan Sahibi',
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          isDark
                                              ? Colors.white
                                              : const Color(0xFF102A43),
                                    ),
                                  ),
                                  if (ref.projeAdi.isNotEmpty)
                                    Text(
                                      'Proje: ${ref.projeAdi}',
                                      style: const TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFFD97706),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                            _buildYildizPuani(ref.puan, size: 14),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: Colors.redAccent,
                              ),
                              tooltip: 'Referansı Sil',
                              onPressed: () async {
                                final onay = await showDialog<bool>(
                                  context: context,
                                  builder:
                                      (dCtx) => AlertDialog(
                                        title: const Text('Referansı Kaldır'),
                                        content: const Text(
                                          'Bu kullanıcıya yazdığınız referans silinsin mi?',
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed:
                                                () =>
                                                    Navigator.pop(dCtx, false),
                                            child: const Text('Vazgeç'),
                                          ),
                                          TextButton(
                                            onPressed:
                                                () => Navigator.pop(dCtx, true),
                                            child: const Text(
                                              'Sil',
                                              style: TextStyle(
                                                color: Colors.redAccent,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                );
                                if (onay == true) {
                                  await servisi.referansSil(ref.id);
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '“${ref.yorum}”',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontStyle: FontStyle.italic,
                            height: 1.35,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  /// Yeni Nesil Düzenli, Modern & Anlaşılabilir İlan Kartı
  Widget _buildKompaktIlanKarti({
    required BuildContext context,
    required FirestoreServisi servisi,
    required SantiyePazarIlani ilan,
    required String benimUid,
    required String benimAd,
    required String benimTelefon,
    required bool alarmEslesiyor,
    required List<PazarAnlasmaTeklifi> anlasmalar,
    required bool favorideMi,
    required Function(bool yeniDurum) onFavoriToggle,
    required bool isDark,
    KullaniciSahaProfili? benimProfil,
  }) {
    final katAdi = InsaatKategorileri.kategoriAdi(ilan.kategoriKodu);
    final katIkon = InsaatKategorileri.kategoriIkonu(ilan.kategoriKodu);

    // İlan Türü Etiketi (İş İlanı, Usta/Ekip, Şirket Vitrini)
    String turEtiketi = 'İş İlanı';
    Color turRengi = const Color(0xFF0284C7); // Sky blue
    IconData turIkon = Icons.business_center_rounded;

    if (ilan.ilanKategorisi == 'usta_ekip' ||
        ilan.ilanKategorisi == 'normal_isci') {
      turEtiketi = ilan.arananSeviye == 'ekip' ? 'Ekip İlanı' : 'Usta İlanı';
      turRengi = const Color(0xFF059669); // Emerald green
      turIkon = Icons.handyman_rounded;
    } else if (ilan.ilanKategorisi == 'sirket_vitrini') {
      turEtiketi = 'Şirket / Tedarik';
      turRengi = const Color(0xFF7C3AED); // Purple
      turIkon = Icons.apartment_rounded;
    }

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap:
          () => _ilanDetayModalAc(
            context: context,
            servisi: servisi,
            ilan: ilan,
            benimUid: benimUid,
            benimAd: benimAd,
            benimTelefon: benimTelefon,
            anlasmalar: anlasmalar,
            favorideMi: favorideMi,
            onFavoriToggle: onFavoriToggle,
            benimProfil: benimProfil,
          ),
      child: PanelGlassWidgets.buildCard(
        context: context,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        borderAccent:
            ilan.oneCikarildiMi
                ? Colors.amber.shade600
                : (alarmEslesiyor
                    ? _themePrimary.withValues(alpha: 0.6)
                    : null),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. ÜST ROZET VE AKSİYON ŞERİDİ
            Row(
              children: [
                // İlan Türü Rozeti
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 7,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: turRengi.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: turRengi.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(turIkon, size: 12, color: turRengi),
                      const SizedBox(width: 4),
                      Text(
                        turEtiketi,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          color: turRengi,
                        ),
                      ),
                    ],
                  ),
                ),
                if (ilan.oneCikarildiMi) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.amber.withValues(alpha: 0.18),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: Colors.amber.shade700.withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.star_rounded,
                          size: 12,
                          color: Colors.amber.shade700,
                        ),
                        const SizedBox(width: 2),
                        Text(
                          'ÖNE ÇIKAN',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.amber.shade800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (ilan.acilMi) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: Colors.redAccent.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: const [
                        Icon(
                          Icons.bolt_rounded,
                          size: 12,
                          color: Colors.redAccent,
                        ),
                        SizedBox(width: 2),
                        Text(
                          'ACİL',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const Spacer(),
                // Favori İkonu
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => onFavoriToggle(!favorideMi),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8, bottom: 2),
                    child: Icon(
                      favorideMi
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                      size: 21,
                      color:
                          favorideMi
                              ? Colors.redAccent
                              : (isDark ? Colors.white38 : Colors.grey.shade400),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),

            // 2. ORTA GÖVDE: FOTOĞRAF / İKON + BAŞLIK + LOKASYON & BRANŞ
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Sol Görsel Kutusu (66x66 standart ölçü)
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      color:
                          isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color:
                            isDark
                                ? Colors.white12
                                : Colors.black.withValues(alpha: 0.06),
                      ),
                    ),
                    child:
                        ilan.fotograflar.isNotEmpty
                            ? Stack(
                              fit: StackFit.expand,
                              children: [
                                PazarGorselYardimcisi.buildGorsel(
                                  ilan.fotograflar.first,
                                  fit: BoxFit.cover,
                                ),
                                if (ilan.fotograflar.length > 1)
                                  Positioned(
                                    bottom: 2,
                                    right: 2,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 4,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.75,
                                        ),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        '+${ilan.fotograflar.length}',
                                        style: const TextStyle(
                                          fontSize: 9,
                                          fontWeight: FontWeight.w800,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            )
                            : Center(
                              child: Icon(
                                katIkon,
                                size: 30,
                                color: _themeContrastIcon.withValues(
                                  alpha: 0.75,
                                ),
                              ),
                            ),
                  ),
                ),
                const SizedBox(width: 12),

                // Sağ Detay Bilgileri
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Başlık
                      Text(
                        ilan.baslik,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          height: 1.25,
                          color:
                              isDark ? Colors.white : const Color(0xFF102A43),
                        ),
                      ),
                      const SizedBox(height: 5),

                      // Branş & Kapasite Bilgisi
                      Row(
                        children: [
                          Icon(
                            Icons.construction_rounded,
                            size: 13,
                            color: isDark ? Colors.white54 : Colors.black45,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              katAdi,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color:
                                    isDark
                                        ? Colors.white70
                                        : const Color(0xFF334E68),
                              ),
                            ),
                          ),
                          if (ilan.ekipKisiSayisi > 0) ...[
                            Text(
                              ' • ${ilan.ekipKisiSayisi} Kişi',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white54 : Colors.black45,
                              ),
                            ),
                          ] else if (ilan.seviye.isNotEmpty) ...[
                            Flexible(
                              child: Text(
                                ' • ${ilan.seviye}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color:
                                      isDark ? Colors.white54 : Colors.black45,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),

                      // Lokasyon
                      Row(
                        children: [
                          const Icon(
                            Icons.location_on_outlined,
                            size: 13,
                            color: Color(0xFF0E7490),
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              '${ilan.sehir}${ilan.ilce.isNotEmpty ? " / ${ilan.ilce}" : ""}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0E7490),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // 3. AYRAÇ ÇİZGİSİ
            Container(
              margin: const EdgeInsets.only(top: 10, bottom: 8),
              height: 0.8,
              color:
                  isDark
                      ? Colors.white10
                      : Colors.black.withValues(alpha: 0.05),
            ),

            // 4. ALT ŞERİT: FİNANSAL ÜCRET + METRAJ & KALAN SÜRE / İSTATİSTİKLER
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                // Sol Bölüm: Fiyat / Ücret Bilgisi (ve Varsa Metraj)
                Flexible(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0F766E).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFF0F766E).withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.payments_outlined,
                                size: 13.5,
                                color: Color(0xFF0F766E),
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  ilan.ucretEtiketi,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w900,
                                    color: Color(0xFF0F766E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (ilan.tahminiMetrajVeyaGun.isNotEmpty) ...[
                        const SizedBox(width: 5),
                        Flexible(
                          child: Text(
                            '(${ilan.tahminiMetrajVeyaGun})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white54 : Colors.black45,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Sağ Taraf: İlan Sahibi ise Kalan Süre, Değilse Görüntülenme / Beğeni
                if (ilan.olusturanUid == benimUid)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color:
                          ilan.suresiDolduMu
                              ? Colors.red.withValues(alpha: 0.12)
                              : const Color(0xFF10B981).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(7),
                      border: Border.all(
                        color:
                            ilan.suresiDolduMu
                                ? Colors.red.withValues(alpha: 0.28)
                                : const Color(0xFF10B981).withValues(
                                  alpha: 0.28,
                                ),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          ilan.suresiDolduMu
                              ? Icons.timer_off_rounded
                              : Icons.hourglass_top_rounded,
                          size: 12,
                          color:
                              ilan.suresiDolduMu
                                  ? Colors.red
                                  : const Color(0xFF10B981),
                        ),
                        const SizedBox(width: 3),
                        Text(
                          ilan.suresiDolduMu
                              ? 'Süresi Doldu'
                              : 'Kalan: ${ilan.kalanSureMetni}',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                            color:
                                ilan.suresiDolduMu
                                    ? Colors.red
                                    : const Color(0xFF10B981),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.visibility_outlined,
                        size: 12,
                        color: isDark ? Colors.white38 : Colors.grey.shade600,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${ilan.goruntulenmeSayisi}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white38 : Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        Icons.favorite_rounded,
                        size: 12,
                        color: Colors.redAccent.withValues(alpha: 0.8),
                      ),
                      const SizedBox(width: 3),
                      Text(
                        '${ilan.favoriSayisi + (favorideMi ? 1 : 0)}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Colors.redAccent.withValues(alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMiniBadge({
    required IconData icon,
    required String text,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(7),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// Mesajlar Listesi
  Widget _buildMesajlarVeAnlasmalarListesi({
    required BuildContext context,
    required FirestoreServisi servisi,
    required String benimUid,
    required String benimAd,
    required List<PazarAnlasmaTeklifi> anlasmalar,
    required bool isDark,
  }) {
    if (anlasmalar.isEmpty) {
      return PanelGlassWidgets.buildCard(
        context: context,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
          child: Column(
            children: [
              Icon(
                Icons.chat_bubble_outline_rounded,
                size: 44,
                color: _themeContrastIcon,
              ),
              const SizedBox(height: 10),
              Text(
                'Henüz Mesajlaşmanız Yok',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: isDark ? Colors.white : const Color(0xFF102A43),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'İlan detayından "Mesaj Gönder & Teklif Ver" butonuna dokunarak ilan sahipleriyle sohbet başlatabilirsiniz.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: isDark ? Colors.white60 : Colors.black54,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children:
          anlasmalar.map((anlasma) {
            final karsiTarafAd =
                anlasma.gonderenUid == benimUid
                    ? anlasma.aliciAd
                    : anlasma.gonderenAd;
            final sonMsg =
                anlasma.mesajlar.isNotEmpty ? anlasma.mesajlar.last : null;
            final sonMesajMetin =
                sonMsg?['mesaj']?.toString() ?? 'Görüşme başlatıldı';
            final aktarildiMi = anlasma.durum == 'ekibe_aktarildi';

            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(16),
                onTap:
                    () => _mesajlasmaSohbetModalAc(
                      context: context,
                      servisi: servisi,
                      anlasma: anlasma,
                      benimUid: benimUid,
                      benimAd: benimAd,
                    ),
                child: PanelGlassWidgets.buildCard(
                  context: context,
                  padding: const EdgeInsets.all(12),
                  borderAccent:
                      aktarildiMi ? _themePrimary.withValues(alpha: 0.6) : null,
                  child: Row(
                    children: [
                      PanelGlassWidgets.buildIconBadge(
                        context: context,
                        icon:
                            aktarildiMi
                                ? Icons.verified_rounded
                                : Icons.forum_rounded,
                        accentColor:
                            aktarildiMi
                                ? _themeContrastIcon
                                : const Color(0xFF0E7490),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    karsiTarafAd,
                                    style: TextStyle(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          isDark
                                              ? Colors.white
                                              : const Color(0xFF102A43),
                                    ),
                                  ),
                                ),
                                Text(
                                  FormatYardimcisi.paraFormatla(
                                    anlasma.birimUcret,
                                  ),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800,
                                    color: _themeContrastIcon,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${anlasma.ekipAdi} • ${anlasma.ilanBaslik}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                color: isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              sonMesajMetin,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                                color: isDark ? Colors.white70 : Colors.black87,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: Colors.grey,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }).toList(),
    );
  }
}

import 'dart:convert';
import 'dart:ui';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/turkiye_il_ilce.dart';
import '../data_models.dart';
import '../firestore_servisi.dart';
import '../format_yardimcisi.dart';
import '../kufur_filtre_servisi.dart';
import '../kullanici_ilan_limit_servisi.dart';
import '../models/kullanici_saha_profili.dart';
import '../pazar_foto_servisi.dart';
import '../tema_ayarlari.dart';
import 'floating_liquid_app_bar.dart';
import 'glass_confirm_dialog.dart';
import 'glass_surface.dart';
import 'pazar_ilan_detay_sayfasi.dart';

/// Tam ekran, 4 adımlı, tema uyumlu, Liquid Glass liste seçicili,
/// geri çıkış korumalı (taslak kaydetme destekli) ve canlı önizlemeli
/// yeni Şantiye Pazarı ilan oluşturma sayfası.
class PazarIlanOlusturSayfasi extends StatefulWidget {
  final FirestoreServisi servisi;
  final KullaniciSahaProfili profil;
  final String kullaniciAd;
  final String teamId;
  final List<SantiyePazarIlani> mevcutIlanlar;

  const PazarIlanOlusturSayfasi({
    super.key,
    required this.servisi,
    required this.profil,
    required this.kullaniciAd,
    required this.teamId,
    this.mevcutIlanlar = const [],
  });

  @override
  State<PazarIlanOlusturSayfasi> createState() =>
      _PazarIlanOlusturSayfasiState();
}

class _PazarIlanOlusturSayfasiState extends State<PazarIlanOlusturSayfasi> {
  static const List<String> _adimBasliklari = [
    'Tür & Branş',
    'Ücret & Konum',
    'Haklar & Foto',
    'Önizleme',
  ];

  static const List<Map<String, String>> _hazirKapakGorselleri = [
    {'ad': 'Kalıp & Demir', 'yol': 'assets/pazar/kalip_demir.jpg'},
    {'ad': 'Sıva & Alçı', 'yol': 'assets/pazar/siva_alci.jpg'},
    {'ad': 'Seramik & Fayans', 'yol': 'assets/pazar/seramik_fayans.jpg'},
    {
      'ad': 'Dış Cephe & Mantolama',
      'yol': 'assets/pazar/dis_cephe_mantolama.jpg',
    },
    {'ad': 'Elektrik & Mekanik', 'yol': 'assets/pazar/elektrik_mekanik.jpg'},
    {'ad': 'Kaba İnşaat & Vinç', 'yol': 'assets/pazar/kaba_insaat_vinc.jpg'},
  ];

  int _aktifAdim = 0;
  bool _kaydediliyor = false;
  bool _fotoYukleniyor = false;
  bool _cikisaIzinVerildi = false;
  bool _cikisDialogAcik = false;
  bool _taslakYuklendi = false;

  // 0: Müteahhit (Projeye Ekip/Usta Arıyorum)
  // 3: Kalfa / Ekip Başı (Ekibime İşçi/Usta Arıyorum)
  // 1: Usta / Ekip (İş Arıyorum)
  // 2: Firma / Tedarikçi (Reklam & Şirket Vitrini)
  late int _seciliMod;

  // Adım 1: Tür & Kategori
  String _seciliInsaatKategorisi = 'kalip_demir';
  late String _seciliArananTur;
  String _seciliProjeTipi = 'konut';
  final String _seciliDeneyim = '3-5 Yıl';
  String _seciliFirmaTuru = 'taseron_uygulama';
  String _seciliHizmetBolgesi = 'Bölgesel (Çevre İller)';
  List<Santiye> _mevcutSantiyeler = [];
  String _seciliBagliSantiyeId = '';
  String _seciliBagliSantiyeAdi = '';

  // Adım 2: Ücret, Konum & Detaylar
  late final TextEditingController _baslikCtrl;
  late final TextEditingController _aciklamaCtrl;
  late final TextEditingController _ucretTutariCtrl;
  late final TextEditingController _tahminiMiktarCtrl;
  late final TextEditingController _ekipKisiCtrl;
  late final TextEditingController _sirketAdiCtrl;
  late final TextEditingController _telefonCtrl;
  late final TextEditingController _isSuresiCtrl;
  late String _ucretTipi;
  late String _seciliSehir;
  String _seciliIlce = '';

  // Adım 3: Şantiye Hakları, Şartlar & Fotoğraflar
  bool _konaklamaVarMi = true;
  bool _yemekVarMi = true;
  bool _ulasimServisVarMi = true;
  bool _isgKkdSaglanacakMi = true;
  bool _avansImkaniVarMi = true;
  bool _fazlaMesaiVarMi = true;
  bool _acilMi = false;
  bool _sehirDisinaGiderMi = true;
  bool _belgeGerekliMi = false;
  final bool _kurumsalFaturaVarMi = true;

  String _seciliOdemePeriyodu = 'haftalik';
  String _seciliOdemeYontemi = 'nakit_havale';
  String _seciliSgkDurumu = 'sgk_yapilacak';
  String _seciliSozlesmeTipi = 'resmi_taseron';
  final String _seciliBaslamaTarihi = 'hemen';
  final String _seciliMusaitlik = 'hemen_bosta';
  int _seciliIlanSuresiGun = 7;

  late final List<String> _fotograflar;
  late final IlanLimitDurumu _limitDurumu;
  final ScrollController _scrollController = ScrollController();

  String get _taslakAnahtari {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'anon';
    return 'pazar_ilan_taslak_$uid';
  }

  @override
  void initState() {
    super.initState();
    _limitDurumu = KullaniciIlanLimitServisi.limitHesapla(widget.mevcutIlanlar);
    _varsayilanDegerleriKur(ilkKurulum: true);
    _santiyeleriYukle();
    _taslagiYukle();
  }

  void _varsayilanDegerleriKur({bool ilkKurulum = false}) {
    _aktifAdim = 0;
    _seciliMod =
        widget.profil.kullaniciTipi == KullaniciRolu.muteahhit
            ? 0
            : (widget.profil.kullaniciTipi == KullaniciRolu.taseronKalfa
                ? 3
                : 1);
    _seciliInsaatKategorisi = 'kalip_demir';
    _seciliArananTur = _seciliMod == 3 ? 'usta' : 'ekip';
    _seciliProjeTipi = 'konut';
    _seciliFirmaTuru = 'taseron_uygulama';
    _seciliHizmetBolgesi = 'Bölgesel (Çevre İller)';
    _seciliBagliSantiyeId = '';
    _seciliBagliSantiyeAdi = '';
    _ucretTipi = _seciliMod == 3 ? 'gunluk' : 'metrekare';
    _seciliSehir =
        widget.profil.sehir.isNotEmpty ? widget.profil.sehir : 'İstanbul';
    _seciliIlce = '';

    _konaklamaVarMi = true;
    _yemekVarMi = true;
    _ulasimServisVarMi = true;
    _isgKkdSaglanacakMi = true;
    _avansImkaniVarMi = true;
    _fazlaMesaiVarMi = true;
    _acilMi = false;
    _sehirDisinaGiderMi = true;
    _belgeGerekliMi = false;
    _seciliOdemePeriyodu = 'haftalik';
    _seciliOdemeYontemi = 'nakit_havale';
    _seciliSgkDurumu = 'sgk_yapilacak';
    _seciliSozlesmeTipi = 'resmi_taseron';
    _seciliIlanSuresiGun = 7;

    if (ilkKurulum) {
      _baslikCtrl = TextEditingController();
      _aciklamaCtrl = TextEditingController();
      _ucretTutariCtrl = TextEditingController(
        text: _ucretTipi == 'gunluk' ? '2500' : '450',
      );
      _tahminiMiktarCtrl = TextEditingController(text: '3.000 m²');
      _ekipKisiCtrl = TextEditingController(text: '6');
      _sirketAdiCtrl = TextEditingController(text: widget.profil.sirketAdi);
      _telefonCtrl = TextEditingController(text: widget.profil.telefon);
      _isSuresiCtrl = TextEditingController(text: '45 İş Günü');
      _fotograflar = List<String>.from(widget.profil.fotograflar);
    } else {
      _baslikCtrl.text = '';
      _aciklamaCtrl.text = '';
      _ucretTutariCtrl.text = _ucretTipi == 'gunluk' ? '2500' : '450';
      _tahminiMiktarCtrl.text = '3.000 m²';
      _ekipKisiCtrl.text = '6';
      _sirketAdiCtrl.text = widget.profil.sirketAdi;
      _telefonCtrl.text = widget.profil.telefon;
      _isSuresiCtrl.text = '45 İş Günü';
      _fotograflar
        ..clear()
        ..addAll(widget.profil.fotograflar);
    }
  }

  Future<void> _taslagiYukle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final ham = prefs.getString(_taslakAnahtari);
      if (ham == null || ham.isEmpty) return;
      final data = jsonDecode(ham) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _aktifAdim = ((data['aktifAdim'] as int?) ?? 0).clamp(
          0,
          _adimBasliklari.length - 1,
        );
        _seciliMod = (data['seciliMod'] as int?) ?? _seciliMod;
        _seciliInsaatKategorisi =
            (data['seciliInsaatKategorisi'] as String?) ??
            _seciliInsaatKategorisi;
        _seciliArananTur =
            (data['seciliArananTur'] as String?) ?? _seciliArananTur;
        _seciliProjeTipi =
            (data['seciliProjeTipi'] as String?) ?? _seciliProjeTipi;
        _seciliFirmaTuru =
            (data['seciliFirmaTuru'] as String?) ?? _seciliFirmaTuru;
        _seciliHizmetBolgesi =
            (data['seciliHizmetBolgesi'] as String?) ?? _seciliHizmetBolgesi;
        _seciliBagliSantiyeId =
            (data['seciliBagliSantiyeId'] as String?) ?? '';
        _seciliBagliSantiyeAdi =
            (data['seciliBagliSantiyeAdi'] as String?) ?? '';
        _ucretTipi = (data['ucretTipi'] as String?) ?? _ucretTipi;
        _seciliSehir = (data['seciliSehir'] as String?) ?? _seciliSehir;
        _seciliIlce = (data['seciliIlce'] as String?) ?? '';

        _baslikCtrl.text = (data['baslik'] as String?) ?? '';
        _aciklamaCtrl.text = (data['aciklama'] as String?) ?? '';
        _ucretTutariCtrl.text =
            (data['ucretTutari'] as String?) ?? _ucretTutariCtrl.text;
        _tahminiMiktarCtrl.text =
            (data['tahminiMiktar'] as String?) ?? _tahminiMiktarCtrl.text;
        _ekipKisiCtrl.text =
            (data['ekipKisi'] as String?) ?? _ekipKisiCtrl.text;
        _sirketAdiCtrl.text =
            (data['sirketAdi'] as String?) ?? _sirketAdiCtrl.text;
        _telefonCtrl.text = (data['telefon'] as String?) ?? _telefonCtrl.text;
        _isSuresiCtrl.text =
            (data['isSuresi'] as String?) ?? _isSuresiCtrl.text;

        _konaklamaVarMi = (data['konaklamaVarMi'] as bool?) ?? _konaklamaVarMi;
        _yemekVarMi = (data['yemekVarMi'] as bool?) ?? _yemekVarMi;
        _ulasimServisVarMi =
            (data['ulasimServisVarMi'] as bool?) ?? _ulasimServisVarMi;
        _isgKkdSaglanacakMi =
            (data['isgKkdSaglanacakMi'] as bool?) ?? _isgKkdSaglanacakMi;
        _avansImkaniVarMi =
            (data['avansImkaniVarMi'] as bool?) ?? _avansImkaniVarMi;
        _fazlaMesaiVarMi =
            (data['fazlaMesaiVarMi'] as bool?) ?? _fazlaMesaiVarMi;
        _acilMi = (data['acilMi'] as bool?) ?? _acilMi;
        _sehirDisinaGiderMi =
            (data['sehirDisinaGiderMi'] as bool?) ?? _sehirDisinaGiderMi;
        _belgeGerekliMi = (data['belgeGerekliMi'] as bool?) ?? _belgeGerekliMi;

        _seciliOdemePeriyodu =
            (data['seciliOdemePeriyodu'] as String?) ?? _seciliOdemePeriyodu;
        _seciliOdemeYontemi =
            (data['seciliOdemeYontemi'] as String?) ?? _seciliOdemeYontemi;
        _seciliSgkDurumu =
            (data['seciliSgkDurumu'] as String?) ?? _seciliSgkDurumu;
        _seciliSozlesmeTipi =
            (data['seciliSozlesmeTipi'] as String?) ?? _seciliSozlesmeTipi;
        _seciliIlanSuresiGun =
            (data['seciliIlanSuresiGun'] as int?) ?? _seciliIlanSuresiGun;

        if (data['fotograflar'] is List) {
          _fotograflar
            ..clear()
            ..addAll(List<String>.from(data['fotograflar'] as List));
        }
        _taslakYuklendi = true;
      });
    } catch (_) {}
  }

  Future<void> _taslagiKaydet() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = {
        'aktifAdim': _aktifAdim,
        'seciliMod': _seciliMod,
        'seciliInsaatKategorisi': _seciliInsaatKategorisi,
        'seciliArananTur': _seciliArananTur,
        'seciliProjeTipi': _seciliProjeTipi,
        'seciliFirmaTuru': _seciliFirmaTuru,
        'seciliHizmetBolgesi': _seciliHizmetBolgesi,
        'seciliBagliSantiyeId': _seciliBagliSantiyeId,
        'seciliBagliSantiyeAdi': _seciliBagliSantiyeAdi,
        'ucretTipi': _ucretTipi,
        'seciliSehir': _seciliSehir,
        'seciliIlce': _seciliIlce,
        'baslik': _baslikCtrl.text,
        'aciklama': _aciklamaCtrl.text,
        'ucretTutari': _ucretTutariCtrl.text,
        'tahminiMiktar': _tahminiMiktarCtrl.text,
        'ekipKisi': _ekipKisiCtrl.text,
        'sirketAdi': _sirketAdiCtrl.text,
        'telefon': _telefonCtrl.text,
        'isSuresi': _isSuresiCtrl.text,
        'konaklamaVarMi': _konaklamaVarMi,
        'yemekVarMi': _yemekVarMi,
        'ulasimServisVarMi': _ulasimServisVarMi,
        'isgKkdSaglanacakMi': _isgKkdSaglanacakMi,
        'avansImkaniVarMi': _avansImkaniVarMi,
        'fazlaMesaiVarMi': _fazlaMesaiVarMi,
        'acilMi': _acilMi,
        'sehirDisinaGiderMi': _sehirDisinaGiderMi,
        'belgeGerekliMi': _belgeGerekliMi,
        'seciliOdemePeriyodu': _seciliOdemePeriyodu,
        'seciliOdemeYontemi': _seciliOdemeYontemi,
        'seciliSgkDurumu': _seciliSgkDurumu,
        'seciliSozlesmeTipi': _seciliSozlesmeTipi,
        'seciliIlanSuresiGun': _seciliIlanSuresiGun,
        'fotograflar': _fotograflar,
      };
      await prefs.setString(_taslakAnahtari, jsonEncode(payload));
    } catch (_) {}
  }

  Future<void> _taslagiTemizle() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_taslakAnahtari);
    } catch (_) {}
  }

  Future<void> _santiyeleriYukle() async {
    if (widget.teamId.isEmpty) return;
    try {
      final list = await widget.servisi.getSantiyelerStream(widget.teamId).first;
      if (mounted) {
        setState(() => _mevcutSantiyeler = list);
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _baslikCtrl.dispose();
    _aciklamaCtrl.dispose();
    _ucretTutariCtrl.dispose();
    _tahminiMiktarCtrl.dispose();
    _ekipKisiCtrl.dispose();
    _sirketAdiCtrl.dispose();
    _telefonCtrl.dispose();
    _isSuresiCtrl.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<String> get _ilAdlari =>
      TurkiyeIlIlce.iller.map((e) => e['il'] as String).toList();

  List<String> get _aktifIlceler {
    final ilMap = TurkiyeIlIlce.iller.firstWhere(
      (e) => e['il'] == _seciliSehir,
      orElse: () => {'ilceler': <String>[]},
    );
    return List<String>.from(ilMap['ilceler'] as List? ?? const []);
  }

  void _baslikOnerisiUret() {
    final katBaslik = InsaatKategorileri.kategoriAdi(_seciliInsaatKategorisi);
    final ilIlce =
        _seciliIlce.isNotEmpty ? '$_seciliSehir / $_seciliIlce' : _seciliSehir;
    String onerilen;
    if (_seciliMod == 0) {
      if (_seciliArananTur == 'normal_isci' ||
          _seciliInsaatKategorisi == 'duz_isci') {
        onerilen = '$ilIlce Projesine Günlük Yevmiyeli Saha İşçisi Aranıyor';
      } else if (_seciliArananTur == 'ekip') {
        onerilen = '$ilIlce Projesine Sözleşmeli $katBaslik Ekibi Aranıyor';
      } else {
        onerilen = '$ilIlce Şantiyemize Deneyimli $katBaslik Ustası Aranıyor';
      }
    } else if (_seciliMod == 3) {
      onerilen =
          '$ilIlce Şantiyemizdeki $katBaslik Ekibimize Usta / İşçi Aranıyor';
    } else if (_seciliMod == 1) {
      if (_seciliArananTur == 'ekip') {
        onerilen =
            '${_ekipKisiCtrl.text.trim().isEmpty ? "6" : _ekipKisiCtrl.text.trim()} Kişilik Hazır $katBaslik Ekibi (Proje Arıyoruz)';
      } else if (_seciliArananTur == 'normal_isci') {
        onerilen = '$ilIlce Genelinde Şantiyede Çalışacak Saha İşçisi';
      } else {
        onerilen = '$_seciliDeneyim Tecrübeli $katBaslik Ustası (İş Arıyorum)';
      }
    } else {
      final sirket =
          _sirketAdiCtrl.text.trim().isNotEmpty
              ? _sirketAdiCtrl.text.trim()
              : 'Kurumsal Firmamız';
      onerilen = '$sirket • $katBaslik & Tedarik / Kiralama';
    }
    setState(() {
      _baslikCtrl.text = onerilen;
    });
  }

  SantiyePazarIlani _onizlemeIlaniOlustur({
    String? ozelBaslik,
    String? ozelAciklama,
  }) {
    final ucret =
        _ucretTipi == 'teklife_acik'
            ? 0.0
            : Formatlayici.parse(_ucretTutariCtrl.text);
    final kisi = Formatlayici.intTryParse(_ekipKisiCtrl.text) ?? 1;
    final katBaslik = InsaatKategorileri.kategoriAdi(_seciliInsaatKategorisi);
    final kategoriStr =
        (_seciliMod == 0 || _seciliMod == 3)
            ? 'is_ilani'
            : (_seciliMod == 1
                ? (_seciliArananTur == 'normal_isci'
                    ? 'normal_isci'
                    : 'usta_ekip')
                : 'sirket_vitrini');
    final ilanVerenHarfRolu =
        _seciliMod == 0
            ? 'muteahhit_proje'
            : (_seciliMod == 3
                ? 'kalfa_ekip'
                : (_seciliMod == 2 ? 'reklam_firma' : 'bireysel_usta'));
    final myUid = FirebaseAuth.instance.currentUser?.uid ?? 'onizleme_uid';

    final baslik =
        ozelBaslik ??
        (_baslikCtrl.text.trim().isNotEmpty
            ? _baslikCtrl.text.trim()
            : '$_seciliSehir $katBaslik İlanı');
    final aciklama =
        ozelAciklama ??
        (_aciklamaCtrl.text.trim().isNotEmpty
            ? _aciklamaCtrl.text.trim()
            : '$_seciliSehir ${_seciliIlce.isNotEmpty ? "/ $_seciliIlce " : ""}projesinde $katBaslik alanında detaylı bilgi ve anlaşma şartları için iletişime geçebilirsiniz.');

    return SantiyePazarIlani(
      id: 'pazar_${DateTime.now().millisecondsSinceEpoch}',
      olusturanUid: myUid,
      olusturanAd: widget.kullaniciAd,
      kullaniciTipi:
          _seciliMod == 0 || _seciliMod == 2
              ? KullaniciRolu.muteahhit
              : (_seciliMod == 3
                  ? KullaniciRolu.taseronKalfa
                  : (_seciliArananTur == 'ekip'
                      ? KullaniciRolu.taseronKalfa
                      : KullaniciRolu.isciUsta)),
      ilanKategorisi: kategoriStr,
      kategoriKodu: _seciliInsaatKategorisi,
      projeTipi: _seciliProjeTipi,
      sgkDurumu: _seciliSgkDurumu,
      arananSeviye: _seciliArananTur,
      ucretTipi: _ucretTipi,
      ucretTutari: ucret,
      tahminiMetrajVeyaGun: _tahminiMiktarCtrl.text.trim(),
      ekipKisiSayisi: kisi,
      konaklamaVarMi: _konaklamaVarMi,
      yemekVarMi: _yemekVarMi,
      ulasimServisVarMi: _ulasimServisVarMi,
      isgKkdSaglanacakMi: _isgKkdSaglanacakMi,
      fazlaMesaiVarMi: _fazlaMesaiVarMi,
      odemePeriyodu: _seciliOdemePeriyodu,
      avansImkaniVarMi: _avansImkaniVarMi,
      deneyimYili: _seciliDeneyim,
      belgeGerekliMi: _belgeGerekliMi,
      baslamaTarihiTipi: _seciliBaslamaTarihi,
      baslik: baslik,
      brans: katBaslik,
      seviye: SantiyePazarIlani.arananSeviyeBasligi(_seciliArananTur),
      sehir: _seciliSehir,
      ilce: _seciliIlce,
      sirketAdi: _sirketAdiCtrl.text.trim(),
      kapasiteVeyaUcret: ucret > 0 ? '${ucret.round()} ₺' : 'Teklife Açık',
      aciklama: aciklama,
      telefon: _telefonCtrl.text.trim(),
      webSitesi: widget.profil.webSitesi,
      fotograflar: List<String>.from(_fotograflar),
      tarih: DateTime.now(),
      acilMi: _acilMi,
      goruntulenmeSayisi: 1,
      favoriSayisi: 0,
      ilanSuresiGun: _seciliIlanSuresiGun,
      bitisTarihi: DateTime.now().add(Duration(days: _seciliIlanSuresiGun)),
      ilanVerenHarfRolu: ilanVerenHarfRolu,
      bagliSantiyeId: _seciliBagliSantiyeId,
      bagliSantiyeAdi: _seciliBagliSantiyeAdi,
      isSuresi: _isSuresiCtrl.text.trim(),
      odemeYontemi: _seciliOdemeYontemi,
      sozlesmeTipi: _seciliSozlesmeTipi,
      musaitlikDurumu: _seciliMusaitlik,
      sehirDisinaGiderMi: _sehirDisinaGiderMi,
      firmaTuru: _seciliFirmaTuru,
      hizmetBolgesi: _seciliHizmetBolgesi,
      kurumsalFaturaVarMi: _kurumsalFaturaVarMi,
    );
  }

  List<String> get _seciliHaklarOzeti {
    final list = <String>[];
    if (_konaklamaVarMi) list.add('Konaklama');
    if (_yemekVarMi) list.add('Yemek');
    if (_ulasimServisVarMi) list.add('Servis');
    if (_isgKkdSaglanacakMi) list.add('İSG & KKD');
    if (_avansImkaniVarMi) list.add('Avans');
    if (_fazlaMesaiVarMi) list.add('Fazla Mesai');
    if (_sehirDisinaGiderMi && _seciliMod == 1) list.add('Şehir Dışına Gider');
    if (_belgeGerekliMi) list.add('MYK / Belge');
    if (_acilMi) list.add('Acil İlan');
    return list;
  }

  void _adimDegistir(int hedefAdim) {
    if (hedefAdim == _aktifAdim) return;
    if (hedefAdim > _aktifAdim) {
      if (_aktifAdim == 1 && _baslikCtrl.text.trim().isEmpty) {
        _baslikOnerisiUret();
      }
    }
    setState(() => _aktifAdim = hedefAdim);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  /// Geri tuşu veya iOS/Android kaydırarak çıkma koruması
  Future<void> _cikisOnayiSor() async {
    if (_cikisDialogAcik || _kaydediliyor) return;
    _cikisDialogAcik = true;

    final karar = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primary = AppTheme.primary(ctx, listen: false);
        final gradient = AppTheme.gradient(ctx, listen: false);

        return _buildLiquidGlassSheet(
          context: ctx,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildSheetHandle(isDark),
                const SizedBox(height: 16),
                Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: primary.withValues(alpha: 0.28),
                    ),
                  ),
                  child: Icon(
                    LucideIcons.fileEdit,
                    size: 24,
                    color: AppTheme.contrastIcon(ctx, isDark: isDark),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'İlandan Çıkmak İstiyor musunuz?',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF102A43),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Girdiğiniz bilgileri taslak olarak kaydedebilir, daha sonra kaldığınız yerden devam edebilirsiniz.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.35,
                    color: isDark ? Colors.white60 : Colors.black54,
                  ),
                ),
                const SizedBox(height: 18),

                // 1. Taslak Kaydet & Çık
                SizedBox(
                  width: double.infinity,
                  child: _buildTemaGradientButon(
                    gradient: gradient,
                    primary: primary,
                    onTap: () => Navigator.pop(ctx, 'taslak'),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(LucideIcons.save, size: 17, color: Colors.white),
                        SizedBox(width: 8),
                        Text(
                          'Taslak Olarak Kaydet ve Çık',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 10),

                // 2. Kaydetmeden Çık
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.pop(ctx, 'cik'),
                    icon: Icon(
                      LucideIcons.logOut,
                      size: 16,
                      color: Colors.red.shade400,
                    ),
                    label: Text(
                      'Kaydetmeden Çık',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Colors.red.shade400,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      side: BorderSide(
                        color: Colors.red.shade400.withValues(alpha: 0.40),
                      ),
                      backgroundColor: Colors.red.withValues(
                        alpha: isDark ? 0.08 : 0.04,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // 3. Düzenlemeye Devam Et
                SizedBox(
                  width: double.infinity,
                  child: TextButton(
                    onPressed: () => Navigator.pop(ctx, 'devam'),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      'İlanı Düzenlemeye Devam Et',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    _cikisDialogAcik = false;
    if (!mounted) return;

    if (karar == 'taslak') {
      await _taslagiKaydet();
      if (!mounted) return;
      final primary = AppTheme.primary(context, listen: false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('İlan taslak olarak kaydedildi.'),
          backgroundColor: primary,
        ),
      );
      setState(() => _cikisaIzinVerildi = true);
      Navigator.of(context).pop(false);
    } else if (karar == 'cik') {
      setState(() => _cikisaIzinVerildi = true);
      Navigator.of(context).pop(false);
    }
  }

  Future<void> _ilaniYayinla() async {
    if (!_limitDurumu.yayinlayabilirMi) {
      await GlassConfirmDialog.sor(
        context: context,
        baslik: 'İlan Yayınlama Limiti',
        aciklama:
            _limitDurumu.engelMesaji ??
            'Haftalık 1 veya aylık 4 ilan kotanızı doldurdunuz.',
        ikon: LucideIcons.alertCircle,
        onayMetni: 'Anladım',
        iptalMetni: null,
      );
      return;
    }

    if (_baslikCtrl.text.trim().isEmpty) {
      _baslikOnerisiUret();
    }

    setState(() => _kaydediliyor = true);
    try {
      final myUid = FirebaseAuth.instance.currentUser?.uid ?? '';
      final katBaslik = InsaatKategorileri.kategoriAdi(_seciliInsaatKategorisi);

      final sansurluBaslik = await KufurFiltreServisi.sansurleVeBildir(
        metin: _baslikCtrl.text.trim(),
        kaynak: 'İlan Başlığı',
        kullaniciUid: myUid,
        kullaniciAd: widget.kullaniciAd,
      );

      final hamAciklama =
          _aciklamaCtrl.text.trim().isEmpty
              ? '$_seciliSehir ${_seciliIlce.isNotEmpty ? "/ $_seciliIlce " : ""}projesinde $katBaslik alanında detaylı bilgi ve anlaşma şartları için iletişime geçebilirsiniz.'
              : _aciklamaCtrl.text.trim();

      final sansurluAciklama = await KufurFiltreServisi.sansurleVeBildir(
        metin: hamAciklama,
        kaynak: 'İlan Açıklaması',
        kullaniciUid: myUid,
        kullaniciAd: widget.kullaniciAd,
      );

      final yeniIlan = _onizlemeIlaniOlustur(
        ozelBaslik: sansurluBaslik,
        ozelAciklama: sansurluAciklama,
      );

      await widget.servisi.pazarIlaniEkle(yeniIlan.toMap());
      await _taslagiTemizle();
      if (!mounted) return;
      setState(() => _cikisaIzinVerildi = true);
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _kaydediliyor = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('İlan yayınlanırken hata oluştu: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }

  Future<void> _fotoEkle() async {
    if (_fotoYukleniyor) return;
    setState(() => _fotoYukleniyor = true);
    try {
      final sonuc = await PazarFotoServisi.fotoSecVeYukle(
        kullaniciUid: FirebaseAuth.instance.currentUser?.uid ?? '',
        kullaniciAd: widget.kullaniciAd,
      );
      if (!mounted) return;
      if (sonuc.guvenliMi && sonuc.url != null && sonuc.url!.isNotEmpty) {
        setState(() => _fotograflar.add(sonuc.url!));
      } else if (sonuc.redNedeni != null && sonuc.redNedeni!.isNotEmpty) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(sonuc.redNedeni!)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Fotoğraf yüklenemedi: $e')));
      }
    } finally {
      if (mounted) setState(() => _fotoYukleniyor = false);
    }
  }

  /// Ortak Liquid Glass Bottom Sheet kapsayıcısı
  Widget _buildLiquidGlassSheet({
    required BuildContext context,
    required Widget child,
    double? maxHeightFactor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetColors =
        isDark
            ? [
              const Color(0xFF131922).withValues(alpha: 0.93),
              const Color(0xFF0A0E15).withValues(alpha: 0.97),
            ]
            : [
              Colors.white.withValues(alpha: 0.93),
              const Color(0xFFF0F6F9).withValues(alpha: 0.97),
            ];

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
        child: Container(
          constraints:
              maxHeightFactor != null
                  ? BoxConstraints(
                    maxHeight:
                        MediaQuery.sizeOf(context).height * maxHeightFactor,
                  )
                  : null,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: sheetColors,
            ),
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
            border: Border(
              top: BorderSide(
                color:
                    isDark
                        ? Colors.white.withValues(alpha: 0.16)
                        : Colors.white.withValues(alpha: 0.85),
                width: 1.1,
              ),
            ),
          ),
          child: SafeArea(top: false, child: child),
        ),
      ),
    );
  }

  Widget _buildSheetHandle(bool isDark) {
    return Container(
      width: 42,
      height: 4,
      decoration: BoxDecoration(
        color:
            isDark
                ? Colors.white.withValues(alpha: 0.24)
                : Colors.black.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(4),
      ),
    );
  }

  /// Tekli seçim için Liquid Glass tasarım dilinde arama destekli liste seçici
  Future<T?> _listeSeciciAc<T>({
    required String baslik,
    required List<_SecimOgesi<T>> ogeler,
    required T seciliDeger,
    bool aramaAktif = false,
  }) async {
    String arama = '';
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final isDark = Theme.of(ctx).brightness == Brightness.dark;
            final primary = AppTheme.primary(ctx, listen: false);
            final contrast = AppTheme.contrastIcon(ctx, isDark: isDark);
            final filtreli =
                arama.trim().isEmpty
                    ? ogeler
                    : ogeler
                        .where(
                          (o) =>
                              o.baslik.toLowerCase().contains(
                                arama.toLowerCase(),
                              ) ||
                              (o.altBaslik?.toLowerCase().contains(
                                    arama.toLowerCase(),
                                  ) ??
                                  false),
                        )
                        .toList();

            return _buildLiquidGlassSheet(
              context: ctx,
              maxHeightFactor: 0.78,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  _buildSheetHandle(isDark),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 10, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            baslik,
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
                          onPressed: () => Navigator.pop(ctx),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 20,
                            color: isDark ? Colors.white70 : Colors.black54,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (aramaAktif)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: AppTheme.cardInsetGradient(isDark),
                          ),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: AppTheme.cardInsetBorder(isDark),
                          ),
                        ),
                        child: TextField(
                          onChanged: (v) => setSheetState(() => arama = v),
                          style: TextStyle(
                            fontSize: 13.5,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                          decoration: InputDecoration(
                            hintText: 'Ara...',
                            hintStyle: TextStyle(
                              color: isDark ? Colors.white38 : Colors.black38,
                            ),
                            prefixIcon: Icon(
                              LucideIcons.search,
                              size: 17,
                              color: contrast,
                            ),
                            isDense: true,
                            border: InputBorder.none,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Divider(
                    height: 1,
                    color:
                        isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.06),
                  ),
                  Flexible(
                    child:
                        filtreli.isEmpty
                            ? Padding(
                              padding: const EdgeInsets.all(28),
                              child: Text(
                                'Sonuç bulunamadı',
                                style: TextStyle(
                                  color:
                                      isDark ? Colors.white54 : Colors.black54,
                                ),
                              ),
                            )
                            : ListView.separated(
                              shrinkWrap: true,
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                16,
                              ),
                              itemCount: filtreli.length,
                              separatorBuilder:
                                  (_, __) => const SizedBox(height: 6),
                              itemBuilder: (_, i) {
                                final item = filtreli[i];
                                final secili = item.deger == seciliDeger;
                                return InkWell(
                                  borderRadius: BorderRadius.circular(14),
                                  onTap: () => Navigator.pop(ctx, item.deger),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 160),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 10,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          secili
                                              ? primary.withValues(
                                                alpha: isDark ? 0.20 : 0.11,
                                              )
                                              : (isDark
                                                  ? Colors.white.withValues(
                                                    alpha: 0.04,
                                                  )
                                                  : Colors.white.withValues(
                                                    alpha: 0.55,
                                                  )),
                                      borderRadius: BorderRadius.circular(14),
                                      border: Border.all(
                                        color:
                                            secili
                                                ? primary.withValues(
                                                  alpha: 0.55,
                                                )
                                                : AppTheme.cardInsetBorder(
                                                  isDark,
                                                ).withValues(alpha: 0.65),
                                        width: secili ? 1.3 : 1,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        if (item.ikon != null) ...[
                                          Container(
                                            width: 34,
                                            height: 34,
                                            decoration: BoxDecoration(
                                              color:
                                                  secili
                                                      ? primary.withValues(
                                                        alpha: 0.18,
                                                      )
                                                      : (isDark
                                                          ? Colors.white
                                                              .withValues(
                                                                alpha: 0.07,
                                                              )
                                                          : Colors.black
                                                              .withValues(
                                                                alpha: 0.05,
                                                              )),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                            ),
                                            child: Icon(
                                              item.ikon,
                                              size: 17,
                                              color:
                                                  secili
                                                      ? contrast
                                                      : (isDark
                                                          ? Colors.white70
                                                          : Colors.black54),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                        ],
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                item.baslik,
                                                style: TextStyle(
                                                  fontSize: 13.5,
                                                  fontWeight:
                                                      secili
                                                          ? FontWeight.w800
                                                          : FontWeight.w600,
                                                  color:
                                                      secili
                                                          ? contrast
                                                          : (isDark
                                                              ? Colors.white
                                                              : const Color(
                                                                0xFF102A43,
                                                              )),
                                                ),
                                              ),
                                              if (item.altBaslik != null &&
                                                  item
                                                      .altBaslik!
                                                      .isNotEmpty) ...[
                                                const SizedBox(height: 2),
                                                Text(
                                                  item.altBaslik!,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: TextStyle(
                                                    fontSize: 11.5,
                                                    color:
                                                        isDark
                                                            ? Colors.white54
                                                            : Colors.black54,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ),
                                        if (secili)
                                          Icon(
                                            Icons.check_circle_rounded,
                                            color: contrast,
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
              ),
            );
          },
        );
      },
    );
  }

  /// Çoklu seçimli Liquid Glass Şantiye Hakları & İmkanları modalı
  Future<void> _santiyeHaklariSeciciAc() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            final isDark = Theme.of(ctx).brightness == Brightness.dark;
            final primary = AppTheme.primary(ctx, listen: false);
            final contrast = AppTheme.contrastIcon(ctx, isDark: isDark);
            final gradient = AppTheme.gradient(ctx, listen: false);

            final ogeler = [
              (
                baslik: 'Konaklama / Yatakhane',
                alt: 'Şantiye lojmanı veya konaklama sağlanır',
                ikon: LucideIcons.bed,
                deger: _konaklamaVarMi,
                degistir: (bool v) => _konaklamaVarMi = v,
              ),
              (
                baslik: 'Yemek (Öğle / 3 Öğün)',
                alt: 'Şantiyede sıcak yemek veya yemek kartı',
                ikon: LucideIcons.utensils,
                deger: _yemekVarMi,
                degistir: (bool v) => _yemekVarMi = v,
              ),
              (
                baslik: 'Servis / Ulaşım',
                alt: 'Şantiyeye gidiş-dönüş personel servisi',
                ikon: LucideIcons.bus,
                deger: _ulasimServisVarMi,
                degistir: (bool v) => _ulasimServisVarMi = v,
              ),
              (
                baslik: 'İSG & KKD Ekipmanları',
                alt: 'Baret, yelek, iş ayakkabısı ve emniyet kemeri',
                ikon: LucideIcons.hardHat,
                deger: _isgKkdSaglanacakMi,
                degistir: (bool v) => _isgKkdSaglanacakMi = v,
              ),
              (
                baslik: 'Haftalık Avans İmkanı',
                alt: 'Hakediş öncesi düzenli nakit avans desteği',
                ikon: LucideIcons.wallet,
                deger: _avansImkaniVarMi,
                degistir: (bool v) => _avansImkaniVarMi = v,
              ),
              (
                baslik: 'Fazla Mesai Ücreti',
                alt: 'Ek çalışma ve pazar mesaisi ayrıca ödenir',
                ikon: LucideIcons.clock,
                deger: _fazlaMesaiVarMi,
                degistir: (bool v) => _fazlaMesaiVarMi = v,
              ),
              (
                baslik: 'MYK / Mesleki Yeterlilik Belgesi',
                alt: 'İlgili branşta resmi belge talep edilir',
                ikon: LucideIcons.shieldCheck,
                deger: _belgeGerekliMi,
                degistir: (bool v) => _belgeGerekliMi = v,
              ),
              (
                baslik: 'Acil İlan Rozeti',
                alt: 'Hemen başlanacak işler için kırmızı ACİL etiketi',
                ikon: LucideIcons.flame,
                deger: _acilMi,
                degistir: (bool v) => _acilMi = v,
              ),
              if (_seciliMod == 1)
                (
                  baslik: 'Şehir Dışına Gidebilirim',
                  alt: 'Konaklamalı farklı şehir projelerine açığım',
                  ikon: LucideIcons.mapPin,
                  deger: _sehirDisinaGiderMi,
                  degistir: (bool v) => _sehirDisinaGiderMi = v,
                ),
            ];

            return _buildLiquidGlassSheet(
              context: ctx,
              maxHeightFactor: 0.80,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 10),
                  _buildSheetHandle(isDark),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 14, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Şantiye Hakları & İmkanları',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color:
                                      isDark
                                          ? Colors.white
                                          : const Color(0xFF102A43),
                                ),
                              ),
                              Text(
                                'İlanınızda sunulacak hakları işaretleyin',
                                style: TextStyle(
                                  fontSize: 12,
                                  color:
                                      isDark ? Colors.white54 : Colors.black54,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _buildTemaGradientButon(
                          gradient: gradient,
                          primary: primary,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 9,
                          ),
                          radius: 12,
                          onTap: () => Navigator.pop(ctx),
                          child: const Text(
                            'Tamam',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                            ),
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
                            : Colors.black.withValues(alpha: 0.06),
                  ),
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
                      itemCount: ogeler.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (_, i) {
                        final item = ogeler[i];
                        return InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () {
                            setSheetState(() => item.degistir(!item.deger));
                            setState(() {});
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 160),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color:
                                  item.deger
                                      ? primary.withValues(
                                        alpha: isDark ? 0.18 : 0.10,
                                      )
                                      : (isDark
                                          ? Colors.white.withValues(alpha: 0.04)
                                          : Colors.white.withValues(
                                            alpha: 0.55,
                                          )),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color:
                                    item.deger
                                        ? primary.withValues(alpha: 0.50)
                                        : AppTheme.cardInsetBorder(
                                          isDark,
                                        ).withValues(alpha: 0.65),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 36,
                                  height: 36,
                                  decoration: BoxDecoration(
                                    color:
                                        item.deger
                                            ? primary.withValues(alpha: 0.18)
                                            : (isDark
                                                ? Colors.white.withValues(
                                                  alpha: 0.07,
                                                )
                                                : Colors.black.withValues(
                                                  alpha: 0.05,
                                                )),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    item.ikon,
                                    size: 17,
                                    color:
                                        item.deger
                                            ? contrast
                                            : (isDark
                                                ? Colors.white70
                                                : Colors.black54),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        item.baslik,
                                        style: TextStyle(
                                          fontSize: 13.5,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              isDark
                                                  ? Colors.white
                                                  : const Color(0xFF102A43),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.alt,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          color:
                                              isDark
                                                  ? Colors.white54
                                                  : Colors.black54,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 160),
                                  width: 22,
                                  height: 22,
                                  decoration: BoxDecoration(
                                    color:
                                        item.deger
                                            ? primary
                                            : Colors.transparent,
                                    borderRadius: BorderRadius.circular(7),
                                    border: Border.all(
                                      color:
                                          item.deger
                                              ? primary
                                              : (isDark
                                                  ? Colors.white30
                                                  : Colors.black26),
                                      width: 1.6,
                                    ),
                                  ),
                                  child:
                                      item.deger
                                          ? const Icon(
                                            Icons.check_rounded,
                                            size: 15,
                                            color: Colors.white,
                                          )
                                          : null,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Liquid Glass hazır şantiye kapak görseli seçme modalı
  Future<void> _hazirGorselSeciciAc() async {
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final isDark = Theme.of(ctx).brightness == Brightness.dark;
        final primary = AppTheme.primary(ctx, listen: false);
        return _buildLiquidGlassSheet(
          context: ctx,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(child: _buildSheetHandle(isDark)),
                const SizedBox(height: 14),
                Text(
                  'Hazır Şantiye Kapak Görseli Seç',
                  style: TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: isDark ? Colors.white : const Color(0xFF102A43),
                  ),
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 1.15,
                  ),
                  itemCount: _hazirKapakGorselleri.length,
                  itemBuilder: (_, i) {
                    final g = _hazirKapakGorselleri[i];
                    final yol = g['yol']!;
                    final ekli = _fotograflar.contains(yol);
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        setState(() {
                          if (!ekli) {
                            _fotograflar.insert(0, yol);
                          } else {
                            _fotograflar.remove(yol);
                            _fotograflar.insert(0, yol);
                          }
                        });
                        Navigator.pop(ctx);
                      },
                      child: Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: ekli ? primary : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.asset(yol, fit: BoxFit.cover),
                              Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      Colors.transparent,
                                      Colors.black.withValues(alpha: 0.72),
                                    ],
                                  ),
                                ),
                              ),
                              Positioned(
                                left: 6,
                                right: 6,
                                bottom: 6,
                                child: Text(
                                  g['ad']!,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (ekli)
                                Positioned(
                                  top: 6,
                                  right: 6,
                                  child: Icon(
                                    Icons.check_circle_rounded,
                                    color: primary,
                                    size: 18,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppTheme.primary(context);
    final contrast = AppTheme.contrastIcon(context, isDark: isDark);
    final gradient = AppTheme.gradient(context);

    return PopScope(
      canPop: _cikisaIzinVerildi,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          _cikisOnayiSor();
        }
      },
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: GlassPageSurface(
          child: Column(
            children: [
              FloatingLiquidAppBar(
                title: 'Yeni İlan Oluştur',
                showPrivacyButton: false,
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: primary.withValues(alpha: 0.30),
                          ),
                        ),
                        child: Text(
                          'Adım ${_aktifAdim + 1}/${_adimBasliklari.length}',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w800,
                            color: contrast,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Kaydedilmiş taslak yüklendi bildirimi
              if (_taslakYuklendi)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 2, 16, 6),
                  child: PanelGlassWidgets.buildInset(
                    context: context,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(LucideIcons.fileCheck, size: 16, color: contrast),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Kaydedilmiş taslağınız yüklendi',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () async {
                            await _taslagiTemizle();
                            if (!mounted) return;
                            setState(() {
                              _varsayilanDegerleriKur();
                              _taslakYuklendi = false;
                            });
                          },
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(horizontal: 8),
                          ),
                          child: Text(
                            'Temizle',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: contrast,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

              // Adım İlerleme Çubuğu
              _buildAdimCubugu(isDark, primary, contrast),

              // Aktif Adım İçeriği
              Expanded(
                child: SingleChildScrollView(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 220),
                    child: KeyedSubtree(
                      key: ValueKey(_aktifAdim),
                      child: _buildAktifAdim(isDark, primary, contrast),
                    ),
                  ),
                ),
              ),

              // Alt Sabit İleri / Geri / Yayınla Çubuğu
              _buildAltNavigasyon(isDark, primary, contrast, gradient),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdimCubugu(bool isDark, Color primary, Color contrast) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      child: Row(
        children: List.generate(_adimBasliklari.length, (i) {
          final aktif = i == _aktifAdim;
          final tamamlandi = i < _aktifAdim;
          return Expanded(
            child: GestureDetector(
              onTap: () => _adimDegistir(i),
              behavior: HitTestBehavior.opaque,
              child: Padding(
                padding: EdgeInsets.only(
                  right: i < _adimBasliklari.length - 1 ? 6 : 0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 220),
                      height: 4,
                      decoration: BoxDecoration(
                        color:
                            aktif || tamamlandi
                                ? primary
                                : (isDark
                                    ? Colors.white.withValues(alpha: 0.12)
                                    : Colors.black.withValues(alpha: 0.08)),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      '${i + 1}. ${_adimBasliklari[i]}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: aktif ? FontWeight.w800 : FontWeight.w600,
                        color:
                            aktif
                                ? contrast
                                : (tamamlandi
                                    ? (isDark ? Colors.white70 : Colors.black87)
                                    : (isDark
                                        ? Colors.white38
                                        : Colors.black38)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _buildAktifAdim(bool isDark, Color primary, Color contrast) {
    switch (_aktifAdim) {
      case 0:
        return _buildAdim1TurVeKategori(isDark, primary, contrast);
      case 1:
        return _buildAdim2UcretVeKonum(isDark, primary, contrast);
      case 2:
        return _buildAdim3HaklarVeFoto(isDark, primary, contrast);
      case 3:
      default:
        return _buildAdim4Onizleme(isDark, primary, contrast);
    }
  }

  // ---------------------------------------------------------------------------
  // ADIM 1: İLAN TÜRÜ & KATEGORİ (TEMİZ LİSTE SEÇİCİLERLE)
  // ---------------------------------------------------------------------------
  Widget _buildAdim1TurVeKategori(bool isDark, Color primary, Color contrast) {
    final modlar = [
      (
        id: 0,
        baslik: 'Ekip / Usta Arıyorum',
        alt: 'Müteahhit veya şantiye projesi için',
        ikon: LucideIcons.building2,
      ),
      (
        id: 3,
        baslik: 'Ekibime Eleman Arıyorum',
        alt: 'Kalfa / taşeron ekibine usta veya işçi',
        ikon: LucideIcons.users,
      ),
      (
        id: 1,
        baslik: 'İş / Proje Arıyorum',
        alt: 'Usta, işçi veya hazır taşeron ekibi',
        ikon: LucideIcons.hammer,
      ),
      (
        id: 2,
        baslik: 'Firma & Tedarik Vitrini',
        alt: 'Malzeme, vinç, iskele veya taahhüt firması',
        ikon: LucideIcons.store,
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBolumBaslik(
          isDark,
          'İlan Türünü Seçin',
          'Önce nasıl bir ilan vereceğinizi belirleyin',
        ),
        const SizedBox(height: 10),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 1.55,
          ),
          itemCount: modlar.length,
          itemBuilder: (_, i) {
            final m = modlar[i];
            final secili = _seciliMod == m.id;
            return InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                setState(() {
                  _seciliMod = m.id;
                  if (m.id == 3) {
                    _seciliArananTur = 'usta';
                    _ucretTipi = 'gunluk';
                  } else if (m.id == 0) {
                    _seciliArananTur = 'ekip';
                    _ucretTipi = 'metrekare';
                  } else if (m.id == 2) {
                    _ucretTipi = 'teklife_acik';
                  }
                });
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color:
                      secili
                          ? primary.withValues(alpha: isDark ? 0.22 : 0.12)
                          : (isDark
                              ? Colors.white.withValues(alpha: 0.05)
                              : Colors.white.withValues(alpha: 0.80)),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color:
                        secili
                            ? primary
                            : AppTheme.cardBorder(isDark),
                    width: secili ? 1.6 : 1,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(
                          m.ikon,
                          size: 20,
                          color:
                              secili
                                  ? contrast
                                  : (isDark ? Colors.white70 : Colors.black54),
                        ),
                        if (secili)
                          Icon(
                            Icons.check_circle_rounded,
                            size: 18,
                            color: contrast,
                          ),
                      ],
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.baslik,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w800,
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          m.alt,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            color: isDark ? Colors.white54 : Colors.black54,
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
        const SizedBox(height: 18),
        _buildBolumBaslik(
          isDark,
          'Kategori & Proje Bilgileri',
          'Tüm seçimleri listeden kolayca seçebilirsiniz',
        ),
        const SizedBox(height: 10),

        PanelGlassWidgets.buildCard(
          context: context,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              _buildSecimSatiri(
                isDark: isDark,
                ikon: LucideIcons.layers,
                etiket: 'İnşaat Branşı / Kategorisi',
                deger: InsaatKategorileri.kategoriAdi(_seciliInsaatKategorisi),
                onTap: () async {
                  final secim = await _listeSeciciAc<String>(
                    baslik: 'İnşaat Branşı Seçin',
                    aramaAktif: true,
                    seciliDeger: _seciliInsaatKategorisi,
                    ogeler:
                        InsaatKategorileri.tumu
                            .map(
                              (k) => _SecimOgesi<String>(
                                deger: k['id'] as String,
                                baslik: k['baslik'] as String,
                                altBaslik: k['aciklama'] as String?,
                                ikon: k['ikon'] as IconData?,
                              ),
                            )
                            .toList(),
                  );
                  if (secim != null) {
                    setState(() => _seciliInsaatKategorisi = secim);
                  }
                },
              ),
              _buildInceAyirici(isDark),

              if (_seciliMod != 2) ...[
                _buildSecimSatiri(
                  isDark: isDark,
                  ikon: LucideIcons.userCheck,
                  etiket:
                      _seciliMod == 1
                          ? 'Çalışma Pozisyonunuz'
                          : 'Aranan Kişi / Ekip Türü',
                  deger: SantiyePazarIlani.arananSeviyeBasligi(
                    _seciliArananTur,
                  ),
                  onTap: () async {
                    final secim = await _listeSeciciAc<String>(
                      baslik: 'Kişi / Ekip Türü Seçin',
                      seciliDeger: _seciliArananTur,
                      ogeler: const [
                        _SecimOgesi(
                          deger: 'ekip',
                          baslik: 'Taşeron / Usta Ekibi',
                          altBaslik: 'Birden fazla kişilik komple ekip',
                          ikon: LucideIcons.users,
                        ),
                        _SecimOgesi(
                          deger: 'usta',
                          baslik: 'Kıdemli Usta / Kalfa',
                          altBaslik: 'Kendi işini çıkaran deneyimli usta',
                          ikon: LucideIcons.hammer,
                        ),
                        _SecimOgesi(
                          deger: 'normal_isci',
                          baslik: 'Normal İşçi / Yevmiyeci',
                          altBaslik: 'Günlük saha ve beden işçisi',
                          ikon: LucideIcons.userRound,
                        ),
                        _SecimOgesi(
                          deger: 'operator',
                          baslik: 'Operatör / Şoför',
                          altBaslik: 'Vinç, kepçe, mikser veya kamyon',
                          ikon: LucideIcons.truck,
                        ),
                      ],
                    );
                    if (secim != null) {
                      setState(() => _seciliArananTur = secim);
                    }
                  },
                ),
                _buildInceAyirici(isDark),

                _buildSecimSatiri(
                  isDark: isDark,
                  ikon: LucideIcons.building,
                  etiket: 'Proje / Yapı Tipi',
                  deger: SantiyePazarIlani.projeTipiBasligi(_seciliProjeTipi),
                  onTap: () async {
                    final secim = await _listeSeciciAc<String>(
                      baslik: 'Proje Tipi Seçin',
                      seciliDeger: _seciliProjeTipi,
                      ogeler: const [
                        _SecimOgesi(
                          deger: 'konut',
                          baslik: 'Konut / Toplu Konut',
                          ikon: LucideIcons.building2,
                        ),
                        _SecimOgesi(
                          deger: 'villa',
                          baslik: 'Villa / Müstakil',
                          ikon: LucideIcons.home,
                        ),
                        _SecimOgesi(
                          deger: 'ticari',
                          baslik: 'Ticari / AVM / Plaza',
                          ikon: LucideIcons.briefcase,
                        ),
                        _SecimOgesi(
                          deger: 'fabrika',
                          baslik: 'Fabrika / Sanayi',
                          ikon: LucideIcons.factory,
                        ),
                        _SecimOgesi(
                          deger: 'altyapi',
                          baslik: 'Altyapı / Yol / Köprü',
                          ikon: LucideIcons.route,
                        ),
                        _SecimOgesi(
                          deger: 'tadilat',
                          baslik: 'Tadilat / Restorasyon',
                          ikon: LucideIcons.paintRoller,
                        ),
                      ],
                    );
                    if (secim != null) {
                      setState(() => _seciliProjeTipi = secim);
                    }
                  },
                ),
              ] else ...[
                _buildSecimSatiri(
                  isDark: isDark,
                  ikon: LucideIcons.briefcase,
                  etiket: 'Firma Faaliyet Türü',
                  deger: SantiyePazarIlani.firmaTuruBasligi(_seciliFirmaTuru),
                  onTap: () async {
                    final secim = await _listeSeciciAc<String>(
                      baslik: 'Firma Faaliyet Türü',
                      seciliDeger: _seciliFirmaTuru,
                      ogeler: const [
                        _SecimOgesi(
                          deger: 'malzeme_tedarik',
                          baslik: 'Yapı Malzemeleri, Beton & Demir Tedarik',
                        ),
                        _SecimOgesi(
                          deger: 'iskele_kalip_kiralama',
                          baslik: 'İskele & Kalıp Sistemleri Kiralama',
                        ),
                        _SecimOgesi(
                          deger: 'makine_vinc_kiralama',
                          baslik: 'Vinç, Kepçe & İş Makinesi Kiralama',
                        ),
                        _SecimOgesi(
                          deger: 'taseron_uygulama',
                          baslik: 'Kurumsal Taşeron & Taahhüt Firması',
                        ),
                        _SecimOgesi(
                          deger: 'muhendislik_proje',
                          baslik: 'Mühendislik, Mimari & Harita Ofisi',
                        ),
                        _SecimOgesi(
                          deger: 'isg_osgb',
                          baslik: 'İSG Danışmanlık, OSGB & KKD Tedarik',
                        ),
                      ],
                    );
                    if (secim != null) {
                      setState(() => _seciliFirmaTuru = secim);
                    }
                  },
                ),
                _buildInceAyirici(isDark),
                _buildSecimSatiri(
                  isDark: isDark,
                  ikon: LucideIcons.map,
                  etiket: 'Hizmet Bölgesi',
                  deger: _seciliHizmetBolgesi,
                  onTap: () async {
                    final secim = await _listeSeciciAc<String>(
                      baslik: 'Hizmet Bölgesi Seçin',
                      seciliDeger: _seciliHizmetBolgesi,
                      ogeler: const [
                        _SecimOgesi(
                          deger: 'Sadece Şehir İçi',
                          baslik: 'Sadece Şehir İçi',
                        ),
                        _SecimOgesi(
                          deger: 'Bölgesel (Çevre İller)',
                          baslik: 'Bölgesel (Çevre İller)',
                        ),
                        _SecimOgesi(
                          deger: 'Tüm Türkiye Geneli',
                          baslik: 'Tüm Türkiye Geneli',
                        ),
                        _SecimOgesi(
                          deger: 'Yurt İçi & Yurt Dışı',
                          baslik: 'Yurt İçi & Yurt Dışı',
                        ),
                      ],
                    );
                    if (secim != null) {
                      setState(() => _seciliHizmetBolgesi = secim);
                    }
                  },
                ),
              ],

              if (_mevcutSantiyeler.isNotEmpty &&
                  (_seciliMod == 0 || _seciliMod == 3)) ...[
                _buildInceAyirici(isDark),
                _buildSecimSatiri(
                  isDark: isDark,
                  ikon: LucideIcons.folderKanban,
                  etiket: 'Kayıtlı Şantiyeye Bağla (Opsiyonel)',
                  deger:
                      _seciliBagliSantiyeAdi.isNotEmpty
                          ? _seciliBagliSantiyeAdi
                          : 'Bağlı şantiye yok',
                  onTap: () async {
                    final secim = await _listeSeciciAc<String>(
                      baslik: 'Şantiye Seçin',
                      seciliDeger: _seciliBagliSantiyeId,
                      ogeler: [
                        const _SecimOgesi(
                          deger: '',
                          baslik: 'Şantiyeye bağlama',
                          altBaslik: 'Bağımsız ilan olarak yayınla',
                        ),
                        ..._mevcutSantiyeler.map(
                          (s) => _SecimOgesi<String>(
                            deger: s.id ?? '',
                            baslik: s.ad,
                            altBaslik: [
                              if (s.il != null && s.il!.isNotEmpty) s.il!,
                              if (s.ilce != null && s.ilce!.isNotEmpty) s.ilce!,
                            ].join(' / '),
                            ikon: LucideIcons.building2,
                          ),
                        ),
                      ],
                    );
                    if (secim != null) {
                      setState(() {
                        _seciliBagliSantiyeId = secim;
                        _seciliBagliSantiyeAdi =
                            secim.isEmpty
                                ? ''
                                : _mevcutSantiyeler
                                    .firstWhere((s) => s.id == secim)
                                    .ad;
                      });
                    }
                  },
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // ADIM 2: ÜCRET, KONUM & İLAN DETAYLARI
  // ---------------------------------------------------------------------------
  Widget _buildAdim2UcretVeKonum(bool isDark, Color primary, Color contrast) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBolumBaslik(
          isDark,
          'Ücret & Miktar Bilgileri',
          'Net fiyat giren ilanlar 3 kat daha fazla teklif alır',
        ),
        const SizedBox(height: 10),
        PanelGlassWidgets.buildCard(
          context: context,
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              _buildSecimSatiri(
                isDark: isDark,
                ikon: LucideIcons.banknote,
                etiket: 'Ücretlendirme Türü',
                deger: SantiyePazarIlani.ucretTipiBasligi(_ucretTipi),
                kompakt: true,
                onTap: () async {
                  final secim = await _listeSeciciAc<String>(
                    baslik: 'Ücretlendirme Türü Seçin',
                    seciliDeger: _ucretTipi,
                    ogeler: const [
                      _SecimOgesi(deger: 'metrekare', baslik: 'm² Hesabı'),
                      _SecimOgesi(deger: 'gunluk', baslik: 'Günlük Yevmiye'),
                      _SecimOgesi(deger: 'goturu', baslik: 'Götürü / Paket'),
                      _SecimOgesi(deger: 'ton', baslik: 'Ton Hesabı'),
                      _SecimOgesi(deger: 'daire', baslik: 'Daire Başı'),
                      _SecimOgesi(deger: 'aylik', baslik: 'Aylık Maaş'),
                      _SecimOgesi(deger: 'adet', baslik: 'Adet / Birim'),
                      _SecimOgesi(deger: 'saatlik', baslik: 'Saatlik / Sefer'),
                      _SecimOgesi(deger: 'teklife_acik', baslik: 'Teklife Açık'),
                    ],
                  );
                  if (secim != null) {
                    setState(() => _ucretTipi = secim);
                  }
                },
              ),
              if (_ucretTipi != 'teklife_acik') ...[
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: _buildMetinAlani(
                        isDark: isDark,
                        primary: primary,
                        controller: _ucretTutariCtrl,
                        etiket: 'Birim Ücret (₺)',
                        ipucu: 'Örn: 450 veya 2500',
                        klavye: TextInputType.number,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: _buildMetinAlani(
                        isDark: isDark,
                        primary: primary,
                        controller: _ekipKisiCtrl,
                        etiket: 'Kişi / Ekip',
                        ipucu: 'Örn: 6',
                        klavye: TextInputType.number,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildMetinAlani(
                      isDark: isDark,
                      primary: primary,
                      controller: _tahminiMiktarCtrl,
                      etiket:
                          _seciliMod == 2
                              ? 'Stok / Kapasite'
                              : 'Tahmini Metraj / İş Hacmi',
                      ipucu: 'Örn: 3.000 m² veya 80 Ton',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetinAlani(
                      isDark: isDark,
                      primary: primary,
                      controller: _isSuresiCtrl,
                      etiket: 'Tahmini Süre',
                      ipucu: 'Örn: 45 İş Günü',
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        _buildBolumBaslik(
          isDark,
          'Konum & İletişim',
          'Şantiye veya çalışma bölgesini seçin',
        ),
        const SizedBox(height: 10),
        PanelGlassWidgets.buildCard(
          context: context,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              _buildSecimSatiri(
                isDark: isDark,
                ikon: LucideIcons.mapPin,
                etiket: 'İl',
                deger: _seciliSehir,
                onTap: () async {
                  final secim = await _listeSeciciAc<String>(
                    baslik: 'İl Seçin',
                    aramaAktif: true,
                    seciliDeger: _seciliSehir,
                    ogeler:
                        _ilAdlari
                            .map(
                              (il) => _SecimOgesi<String>(deger: il, baslik: il),
                            )
                            .toList(),
                  );
                  if (secim != null) {
                    setState(() {
                      _seciliSehir = secim;
                      _seciliIlce = '';
                    });
                  }
                },
              ),
              _buildInceAyirici(isDark),
              _buildSecimSatiri(
                isDark: isDark,
                ikon: LucideIcons.navigation,
                etiket: 'İlçe',
                deger: _seciliIlce.isNotEmpty ? _seciliIlce : 'Tümü / Merkez',
                onTap: () async {
                  final secim = await _listeSeciciAc<String>(
                    baslik: '$_seciliSehir İlçesi Seçin',
                    aramaAktif: true,
                    seciliDeger: _seciliIlce,
                    ogeler: [
                      const _SecimOgesi(deger: '', baslik: 'Tümü / Merkez'),
                      ..._aktifIlceler.map(
                        (ilce) =>
                            _SecimOgesi<String>(deger: ilce, baslik: ilce),
                      ),
                    ],
                  );
                  if (secim != null) {
                    setState(() => _seciliIlce = secim);
                  }
                },
              ),
              _buildInceAyirici(isDark),
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Column(
                  children: [
                    _buildMetinAlani(
                      isDark: isDark,
                      primary: primary,
                      controller: _sirketAdiCtrl,
                      etiket: 'Şirket / Şantiye Adı (Opsiyonel)',
                      ipucu: 'Örn: Demir Yapı İnşaat',
                    ),
                    const SizedBox(height: 10),
                    _buildMetinAlani(
                      isDark: isDark,
                      primary: primary,
                      controller: _telefonCtrl,
                      etiket: 'İletişim Telefonu',
                      ipucu: '05XX XXX XX XX',
                      klavye: TextInputType.phone,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: _buildBolumBaslik(
                isDark,
                'İlan Başlığı & Açıklama',
                'Kısa ve net bir başlık dikkat çeker',
              ),
            ),
            TextButton.icon(
              onPressed: _baslikOnerisiUret,
              icon: Icon(LucideIcons.sparkles, size: 15, color: contrast),
              label: Text(
                'Otomatik Öner',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: contrast,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        PanelGlassWidgets.buildCard(
          context: context,
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              _buildMetinAlani(
                isDark: isDark,
                primary: primary,
                controller: _baslikCtrl,
                etiket: 'İlan Başlığı',
                ipucu: 'Örn: İstanbul Kadıköy Projesine Kalıp & Demir Ekibi',
              ),
              const SizedBox(height: 10),
              _buildMetinAlani(
                isDark: isDark,
                primary: primary,
                controller: _aciklamaCtrl,
                etiket: 'İşin Detayları ve Şartlar',
                ipucu:
                    'İşin kapsamı, çalışma saatleri, hakediş düzeni ve aranan nitelikleri yazın...',
                maxLines: 4,
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // ADIM 3: ŞANTİYE HAKLARI, ÖDEME ŞARTLARI & FOTOĞRAFLAR
  // ---------------------------------------------------------------------------
  Widget _buildAdim3HaklarVeFoto(bool isDark, Color primary, Color contrast) {
    final haklar = _seciliHaklarOzeti;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildBolumBaslik(
          isDark,
          'Şantiye Hakları & Çalışma Şartları',
          'Kalabalık butonlar yerine listeden temizce seçin',
        ),
        const SizedBox(height: 10),

        PanelGlassWidgets.buildCard(
          context: context,
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            children: [
              InkWell(
                onTap: _santiyeHaklariSeciciAc,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          LucideIcons.listChecks,
                          size: 18,
                          color: contrast,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'Şantiye Hakları & İmkanları',
                                    style: TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color:
                                          isDark
                                              ? Colors.white
                                              : Colors.black87,
                                    ),
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: primary.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    '${haklar.length} seçili',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: contrast,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              haklar.isEmpty
                                  ? 'Seçmek için dokunun (Konaklama, Yemek, Servis...)'
                                  : haklar.join(' • '),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color:
                                    isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.chevron_right_rounded,
                        color: isDark ? Colors.white38 : Colors.black38,
                      ),
                    ],
                  ),
                ),
              ),
              _buildInceAyirici(isDark),

              _buildSecimSatiri(
                isDark: isDark,
                ikon: LucideIcons.calendarClock,
                etiket: 'Ödeme Periyodu',
                deger: _odemePeriyoduBasligi(_seciliOdemePeriyodu),
                onTap: () async {
                  final secim = await _listeSeciciAc<String>(
                    baslik: 'Ödeme Periyodu Seçin',
                    seciliDeger: _seciliOdemePeriyodu,
                    ogeler: const [
                      _SecimOgesi(deger: 'gunluk', baslik: 'Günlük Ödeme'),
                      _SecimOgesi(deger: 'haftalik', baslik: 'Haftalık Ödeme'),
                      _SecimOgesi(deger: '15_gunluk', baslik: '15 Günde Bir'),
                      _SecimOgesi(deger: 'aylik', baslik: 'Aylık Ödeme'),
                      _SecimOgesi(
                        deger: 'hakedis',
                        baslik: 'Hakediş / İş Teslimi',
                      ),
                    ],
                  );
                  if (secim != null) {
                    setState(() => _seciliOdemePeriyodu = secim);
                  }
                },
              ),
              _buildInceAyirici(isDark),

              _buildSecimSatiri(
                isDark: isDark,
                ikon: LucideIcons.creditCard,
                etiket: 'Ödeme Yöntemi',
                deger: SantiyePazarIlani.odemeYontemiBasligi(
                  _seciliOdemeYontemi,
                ),
                onTap: () async {
                  final secim = await _listeSeciciAc<String>(
                    baslik: 'Ödeme Yöntemi Seçin',
                    seciliDeger: _seciliOdemeYontemi,
                    ogeler: const [
                      _SecimOgesi(
                        deger: 'nakit_havale',
                        baslik: 'Nakit / Banka Havale',
                      ),
                      _SecimOgesi(
                        deger: 'hakedis_fatura',
                        baslik: 'Resmi Hakediş + Fatura',
                      ),
                      _SecimOgesi(
                        deger: 'cek_vadeli',
                        baslik: 'Çek / Vadeli Ödeme',
                      ),
                      _SecimOgesi(
                        deger: 'barter_daire',
                        baslik: 'Daire / Araç Takası (Barter)',
                      ),
                    ],
                  );
                  if (secim != null) {
                    setState(() => _seciliOdemeYontemi = secim);
                  }
                },
              ),
              _buildInceAyirici(isDark),

              _buildSecimSatiri(
                isDark: isDark,
                ikon: LucideIcons.shieldCheck,
                etiket: 'SGK & Resmiyet Durumu',
                deger: SantiyePazarIlani.sgkDurumBasligi(_seciliSgkDurumu),
                onTap: () async {
                  final secim = await _listeSeciciAc<String>(
                    baslik: 'SGK Durumu Seçin',
                    seciliDeger: _seciliSgkDurumu,
                    ogeler: const [
                      _SecimOgesi(
                        deger: 'sgk_yapilacak',
                        baslik: 'SGK Girişi Yapılacaktır',
                      ),
                      _SecimOgesi(
                        deger: 'taseron_sozlesmesi',
                        baslik: 'Fatura & Taşeron Sözleşmesi',
                      ),
                      _SecimOgesi(
                        deger: 'yevmiyeli',
                        baslik: 'Serbest / Günlük Yevmiye',
                      ),
                    ],
                  );
                  if (secim != null) {
                    setState(() => _seciliSgkDurumu = secim);
                  }
                },
              ),
              _buildInceAyirici(isDark),

              _buildSecimSatiri(
                isDark: isDark,
                ikon: LucideIcons.fileSignature,
                etiket: 'Sözleşme Tipi',
                deger: SantiyePazarIlani.sozlesmeTipiBasligi(
                  _seciliSozlesmeTipi,
                ),
                onTap: () async {
                  final secim = await _listeSeciciAc<String>(
                    baslik: 'Sözleşme Tipi Seçin',
                    seciliDeger: _seciliSozlesmeTipi,
                    ogeler: const [
                      _SecimOgesi(
                        deger: 'resmi_taseron',
                        baslik: 'Yazılı Taşeron / Hizmet Sözleşmesi',
                      ),
                      _SecimOgesi(
                        deger: 'noter_onayli',
                        baslik: 'Noter Onaylı Resmi Sözleşme',
                      ),
                      _SecimOgesi(
                        deger: 'santiye_protokolu',
                        baslik: 'Şantiye Islak İmzalı Tutanak',
                      ),
                    ],
                  );
                  if (secim != null) {
                    setState(() => _seciliSozlesmeTipi = secim);
                  }
                },
              ),
              _buildInceAyirici(isDark),

              _buildSecimSatiri(
                isDark: isDark,
                ikon: LucideIcons.timer,
                etiket: 'İlan Yayın Süresi',
                deger: '$_seciliIlanSuresiGun Gün Yayında Kalır',
                onTap: () async {
                  final secim = await _listeSeciciAc<int>(
                    baslik: 'Yayın Süresi Seçin',
                    seciliDeger: _seciliIlanSuresiGun,
                    ogeler: const [
                      _SecimOgesi(deger: 3, baslik: '3 Gün (Hızlı İlan)'),
                      _SecimOgesi(deger: 7, baslik: '7 Gün (Önerilen)'),
                      _SecimOgesi(deger: 15, baslik: '15 Gün (Uzun Süreli)'),
                    ],
                  );
                  if (secim != null) {
                    setState(() => _seciliIlanSuresiGun = secim);
                  }
                },
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),
        _buildBolumBaslik(
          isDark,
          'Fotoğraflar & Kapak Resmi',
          'İlk fotoğraf ilanınızın kapak görseli olarak görünür',
        ),
        const SizedBox(height: 10),
        PanelGlassWidgets.buildCard(
          context: context,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _fotoYukleniyor ? null : _fotoEkle,
                      icon:
                          _fotoYukleniyor
                              ? SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: contrast,
                                ),
                              )
                              : Icon(
                                LucideIcons.imagePlus,
                                size: 16,
                                color: contrast,
                              ),
                      label: Text(
                        _fotoYukleniyor ? 'Yükleniyor...' : 'Fotoğraf Yükle',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: contrast,
                        backgroundColor: primary.withValues(
                          alpha: isDark ? 0.14 : 0.08,
                        ),
                        side: BorderSide(
                          color: primary.withValues(alpha: 0.45),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _hazirGorselSeciciAc,
                      icon: Icon(
                        LucideIcons.images,
                        size: 16,
                        color: isDark ? Colors.white70 : Colors.black87,
                      ),
                      label: const Text(
                        'Hazır Kapak Seç',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor:
                            isDark ? Colors.white70 : Colors.black87,
                        side: BorderSide(
                          color: AppTheme.cardBorder(isDark),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 11),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              if (_fotograflar.isNotEmpty) ...[
                const SizedBox(height: 12),
                SizedBox(
                  height: 98,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _fotograflar.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 10),
                    itemBuilder: (_, i) {
                      final foto = _fotograflar[i];
                      final kapakMi = i == 0;
                      return Stack(
                        children: [
                          GestureDetector(
                            onTap: () {
                              if (kapakMi) return;
                              setState(() {
                                _fotograflar.removeAt(i);
                                _fotograflar.insert(0, foto);
                              });
                            },
                            child: Container(
                              width: 112,
                              height: 98,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      kapakMi ? primary : Colors.transparent,
                                  width: 2,
                                ),
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: PazarGorselYardimcisi.buildGorsel(
                                  foto,
                                  width: 112,
                                  height: 98,
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            left: 6,
                            bottom: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 6,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color:
                                    kapakMi
                                        ? primary
                                        : Colors.black.withValues(alpha: 0.65),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                kapakMi ? 'KAPAK' : 'Kapak Yap',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                          Positioned(
                            top: 4,
                            right: 4,
                            child: GestureDetector(
                              onTap: () {
                                setState(() => _fotograflar.removeAt(i));
                              },
                              child: Container(
                                width: 22,
                                height: 22,
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.7),
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close_rounded,
                                  color: Colors.white,
                                  size: 14,
                                ),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ] else ...[
                const SizedBox(height: 10),
                Text(
                  'Henüz fotoğraf eklenmedi. İsterseniz kendi şantiye fotoğrafınızı yükleyebilir veya hazır bir kapak görseli seçebilirsiniz.',
                  style: TextStyle(
                    fontSize: 12,
                    color: isDark ? Colors.white54 : Colors.black54,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // ADIM 4: CANLI İLAN ÖNİZLEME (KAPAK RESMİ + İLANLAR ARASINDA GÖRÜNÜM)
  // ---------------------------------------------------------------------------
  Widget _buildAdim4Onizleme(bool isDark, Color primary, Color contrast) {
    final ilan = _onizlemeIlaniOlustur();
    final kapak = ilan.fotograflar.isNotEmpty ? ilan.fotograflar.first : '';
    final fiyatMetni = ilan.fiyatVurgusu;
    final turBilgi = _turRozetBilgisi(ilan, primary);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: _buildBolumBaslik(
                isDark,
                'Kapak Resmi & Detay Önizleme',
                'İlanınıza girenler ilk olarak bunu görecek',
              ),
            ),
            TextButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder:
                        (_) => PazarIlanDetaySayfasi(
                          ilan: ilan,
                          benimIlanim: true,
                          initialFavori: false,
                          mevcutAnlasmaVar: false,
                          onFavoriToggle: (_) {},
                        ),
                  ),
                );
              },
              icon: Icon(LucideIcons.eye, size: 15, color: contrast),
              label: Text(
                'Tam Detay',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w800,
                  color: contrast,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        PanelGlassWidgets.buildCard(
          context: context,
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(18),
                ),
                child: SizedBox(
                  height: 190,
                  width: double.infinity,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      kapak.isNotEmpty
                          ? PazarGorselYardimcisi.buildGorsel(
                            kapak,
                            width: double.infinity,
                            height: 190,
                            fit: BoxFit.cover,
                          )
                          : Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  turBilgi.renk.withValues(alpha: 0.25),
                                  primary.withValues(alpha: 0.12),
                                ],
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  LucideIcons.hardHat,
                                  size: 42,
                                  color: turBilgi.renk,
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  'Kapak fotoğrafı eklenmedi',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color:
                                        isDark
                                            ? Colors.white60
                                            : Colors.black54,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                Colors.black.withValues(alpha: 0.25),
                                Colors.transparent,
                                Colors.black.withValues(alpha: 0.65),
                              ],
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 10,
                        left: 10,
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: turBilgi.renk,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                turBilgi.etiket,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                            if (ilan.acilMi) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade600,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: const Text(
                                  'ACİL',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.5,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      Positioned(
                        left: 12,
                        right: 12,
                        bottom: 10,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Expanded(
                              child: Text(
                                ilan.baslik,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w800,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black.withValues(alpha: 0.72),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: Colors.white.withValues(alpha: 0.18),
                                ),
                              ),
                              child: Text(
                                fiyatMetni,
                                style: const TextStyle(
                                  color: Color(0xFF34D399),
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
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
              Padding(
                padding: const EdgeInsets.all(12),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    _buildMiniBilgi(
                      isDark,
                      LucideIcons.mapPin,
                      '${ilan.sehir}${ilan.ilce.isNotEmpty ? " / ${ilan.ilce}" : ""}',
                    ),
                    _buildMiniBilgi(isDark, LucideIcons.layers, ilan.brans),
                    _buildMiniBilgi(
                      isDark,
                      LucideIcons.users,
                      '${ilan.ekipKisiSayisi} Kişi',
                    ),
                    if (ilan.tahminiMetrajVeyaGun.isNotEmpty)
                      _buildMiniBilgi(
                        isDark,
                        LucideIcons.ruler,
                        ilan.tahminiMetrajVeyaGun,
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 22),

        _buildBolumBaslik(
          isDark,
          'İlanlar Arasında Nasıl Görünecek?',
          'Pazar akışındaki diğer ilanların arasında birebir görünüm',
        ),
        const SizedBox(height: 10),

        _buildKomsuIlanHayaleti(
          isDark,
          'Ankara Çankaya Şantiyesine Seramik Ustası',
          'Ankara • Seramik & Fayans',
          '380 ₺ / m²',
        ),
        const SizedBox(height: 8),

        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: primary, width: 1.6),
            boxShadow: [
              BoxShadow(
                color: primary.withValues(alpha: isDark ? 0.22 : 0.14),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: _buildCanliAkisKarti(ilan, isDark, primary),
        ),

        const SizedBox(height: 8),
        _buildKomsuIlanHayaleti(
          isDark,
          'İzmir Bornova 120 Daire Elektrik Tesisat Ekibi',
          'İzmir • Elektrik Tesisat',
          '2.900 ₺ / Gün',
        ),
      ],
    );
  }

  Widget _buildCanliAkisKarti(
    SantiyePazarIlani ilan,
    bool isDark,
    Color primary,
  ) {
    final kapak = ilan.fotograflar.isNotEmpty ? ilan.fotograflar.first : '';
    final turBilgi = _turRozetBilgisi(ilan, primary);
    final fiyatMetni = ilan.fiyatVurgusu;
    final ozellikler = <String>[
      ilan.ucretTuruKisa,
      if (ilan.tahminiMetrajVeyaGun.isNotEmpty) ilan.tahminiMetrajVeyaGun,
      if (ilan.ekipKisiSayisi > 0) '${ilan.ekipKisiSayisi} Kişi',
      if (ilan.konaklamaVarMi) 'Konaklama',
      if (ilan.yemekVarMi) 'Yemek',
      if (ilan.ulasimServisVarMi) 'Servis',
    ].take(5).toList();

    return PanelGlassWidgets.buildCard(
      context: context,
      padding: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  width: 88,
                  height: 88,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      kapak.isNotEmpty
                          ? PazarGorselYardimcisi.buildGorsel(
                            kapak,
                            width: 88,
                            height: 88,
                            fit: BoxFit.cover,
                          )
                          : Container(
                            color: turBilgi.renk.withValues(alpha: 0.14),
                            child: Icon(
                              LucideIcons.hardHat,
                              color: turBilgi.renk,
                              size: 28,
                            ),
                          ),
                      if (ilan.acilMi)
                        Positioned(
                          top: 5,
                          left: 5,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 5,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.red.shade600,
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: const Text(
                              'ACİL',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 8.5,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 88,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: turBilgi.renk.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              turBilgi.etiket,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w800,
                                color: turBilgi.renk,
                              ),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            'Şimdi',
                            style: TextStyle(
                              fontSize: 10,
                              color: isDark ? Colors.white54 : Colors.black45,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        ilan.baslik,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          height: 1.2,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Icon(
                            LucideIcons.mapPin,
                            size: 11.5,
                            color: isDark ? Colors.white54 : Colors.black45,
                          ),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              '${ilan.sehir}${ilan.ilce.isNotEmpty ? "/${ilan.ilce}" : ""} • ${ilan.brans}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color:
                                    isDark ? Colors.white60 : Colors.black54,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            fiyatMetni,
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                              color:
                                  isDark
                                      ? const Color(0xFF34D399)
                                      : const Color(0xFF047857),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Divider(
            height: 1,
            color:
                isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : Colors.black.withValues(alpha: 0.07),
          ),
          const SizedBox(height: 7),
          SizedBox(
            height: 22,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: ozellikler.length,
              separatorBuilder: (_, __) => const SizedBox(width: 6),
              itemBuilder: (_, i) {
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color:
                        isDark
                            ? Colors.white.withValues(alpha: 0.06)
                            : Colors.black.withValues(alpha: 0.04),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    ozellikler[i],
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKomsuIlanHayaleti(
    bool isDark,
    String baslik,
    String alt,
    String fiyat,
  ) {
    return Opacity(
      opacity: 0.42,
      child: PanelGlassWidgets.buildInset(
        context: context,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color:
                    isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : Colors.black.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                LucideIcons.building2,
                size: 18,
                color: isDark ? Colors.white38 : Colors.black38,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    baslik,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.white70 : Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    alt,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 10.5,
                      color: isDark ? Colors.white54 : Colors.black54,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              fiyat,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w800,
                color: isDark ? Colors.white70 : Colors.black87,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ALT SABİT NAVİGASYON BAR (GERİ / DEVAM ET / İLANI YAYINLA)
  // ---------------------------------------------------------------------------
  Widget _buildAltNavigasyon(
    bool isDark,
    Color primary,
    Color contrast,
    List<Color> gradient,
  ) {
    final sonAdim = _aktifAdim == _adimBasliklari.length - 1;
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: EdgeInsets.fromLTRB(
            16,
            10,
            16,
            MediaQuery.paddingOf(context).bottom + 12,
          ),
          decoration: BoxDecoration(
            color:
                isDark
                    ? const Color(0xFF0E1218).withValues(alpha: 0.84)
                    : Colors.white.withValues(alpha: 0.84),
            border: Border(
              top: BorderSide(
                color:
                    isDark
                        ? Colors.white.withValues(alpha: 0.09)
                        : AppTheme.cardBorder(isDark),
              ),
            ),
          ),
          child: Row(
            children: [
              if (_aktifAdim > 0) ...[
                OutlinedButton.icon(
                  onPressed:
                      _kaydediliyor
                          ? null
                          : () => _adimDegistir(_aktifAdim - 1),
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    size: 17,
                    color: contrast,
                  ),
                  label: Text(
                    'Geri',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: contrast,
                    ),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: contrast,
                    side: BorderSide(color: primary.withValues(alpha: 0.40)),
                    backgroundColor: primary.withValues(
                      alpha: isDark ? 0.10 : 0.06,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: _buildTemaGradientButon(
                  gradient: gradient,
                  primary: primary,
                  onTap:
                      _kaydediliyor
                          ? null
                          : (sonAdim
                              ? _ilaniYayinla
                              : () => _adimDegistir(_aktifAdim + 1)),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_kaydediliyor)
                        const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      else
                        Icon(
                          sonAdim
                              ? LucideIcons.send
                              : Icons.arrow_forward_rounded,
                          size: 18,
                          color: Colors.white,
                        ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _kaydediliyor
                              ? 'Yayınlanıyor...'
                              : (sonAdim
                                  ? 'İlanı Yayınla'
                                  : 'Devam Et (${_adimBasliklari[_aktifAdim + 1]})'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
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
    );
  }

  Widget _buildTemaGradientButon({
    required List<Color> gradient,
    required Color primary,
    required Widget child,
    VoidCallback? onTap,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(
      horizontal: 16,
      vertical: 14,
    ),
    double radius = 14,
  }) {
    final disabled = onTap == null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(radius),
        child: Ink(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors:
                  disabled
                      ? [
                        primary.withValues(alpha: 0.45),
                        primary.withValues(alpha: 0.35),
                      ]
                      : gradient,
            ),
            borderRadius: BorderRadius.circular(radius),
            boxShadow:
                disabled
                    ? null
                    : [
                      BoxShadow(
                        color: primary.withValues(alpha: 0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
          ),
          child: child,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // ORTAK YARDIMCI BİLEŞENLER
  // ---------------------------------------------------------------------------
  Widget _buildBolumBaslik(bool isDark, String baslik, String altBaslik) {
    return Column(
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
        const SizedBox(height: 2),
        Text(
          altBaslik,
          style: TextStyle(
            fontSize: 12,
            color: isDark ? Colors.white54 : Colors.black54,
          ),
        ),
      ],
    );
  }

  Widget _buildSecimSatiri({
    required bool isDark,
    required IconData ikon,
    required String etiket,
    required String deger,
    required VoidCallback onTap,
    bool kompakt = false,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: kompakt ? 2 : 14,
          vertical: kompakt ? 8 : 12,
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                color:
                    isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.black.withValues(alpha: 0.045),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                ikon,
                size: 16,
                color: isDark ? Colors.white70 : Colors.black54,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    etiket,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white54 : Colors.black54,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    deger,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF102A43),
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: isDark ? Colors.white38 : Colors.black38,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetinAlani({
    required bool isDark,
    required Color primary,
    required TextEditingController controller,
    required String etiket,
    required String ipucu,
    TextInputType? klavye,
    int maxLines = 1,
  }) {
    return TextField(
      controller: controller,
      keyboardType: klavye,
      maxLines: maxLines,
      style: TextStyle(
        fontSize: 13.5,
        fontWeight: FontWeight.w600,
        color: isDark ? Colors.white : Colors.black87,
      ),
      decoration: InputDecoration(
        labelText: etiket,
        hintText: ipucu,
        isDense: true,
        filled: true,
        fillColor:
            isDark
                ? Colors.white.withValues(alpha: 0.05)
                : Colors.black.withValues(alpha: 0.035),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: primary, width: 1.4),
        ),
      ),
    );
  }

  Widget _buildInceAyirici(bool isDark) {
    return Divider(
      height: 1,
      indent: 14,
      endIndent: 14,
      color:
          isDark
              ? Colors.white.withValues(alpha: 0.07)
              : Colors.black.withValues(alpha: 0.06),
    );
  }

  Widget _buildMiniBilgi(bool isDark, IconData ikon, String metin) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(ikon, size: 13, color: isDark ? Colors.white54 : Colors.black54),
        const SizedBox(width: 4),
        Text(
          metin,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white70 : Colors.black87,
          ),
        ),
      ],
    );
  }

  ({String etiket, Color renk}) _turRozetBilgisi(
    SantiyePazarIlani ilan,
    Color primary,
  ) {
    switch (ilan.ilanKategorisi) {
      case 'is_ilani':
        return (etiket: 'İŞ İLANI', renk: primary);
      case 'sirket_vitrini':
        return (etiket: 'FİRMA / TEDARİK', renk: const Color(0xFF6366F1));
      case 'normal_isci':
        return (etiket: 'SAHA İŞÇİSİ', renk: const Color(0xFFEA580C));
      default:
        return (etiket: 'USTA / EKİP', renk: const Color(0xFF059669));
    }
  }

  String _odemePeriyoduBasligi(String kod) {
    switch (kod) {
      case 'gunluk':
        return 'Günlük Ödeme';
      case 'haftalik':
        return 'Haftalık Ödeme';
      case '15_gunluk':
        return '15 Günde Bir';
      case 'aylik':
        return 'Aylık Ödeme';
      case 'hakedis':
        return 'Hakediş / İş Teslimi';
      default:
        return 'Haftalık Ödeme';
    }
  }
}

class _SecimOgesi<T> {
  final T deger;
  final String baslik;
  final String? altBaslik;
  final IconData? ikon;

  const _SecimOgesi({
    required this.deger,
    required this.baslik,
    this.altBaslik,
    this.ikon,
  });
}

import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../tema_ayarlari.dart';
import '../widgets/saha_animasyonlu_ikonlar.dart';

/// Uygulamadaki 4 ana kullanıcı rolü
class KullaniciRolu {
  static const String muteahhit = 'muteahhit';
  static const String santiyeSefi = 'santiye_sefi';
  static const String taseronKalfa = 'taseron_kalfa';
  static const String isciUsta = 'isci_usta';

  static const List<Map<String, dynamic>> tumRoller = [
    {
      'id': muteahhit,
      'baslik': 'Müteahhit / Şirket Sahibi',
      'altBaslik': 'Şantiye yönetimi, taşeron/usta ilanı ve kurumsal ekip takibi',
      'ikon': LucideIcons.building2,
      'renk': Color(0xFF0F7C86),
    },
    {
      'id': santiyeSefi,
      'baslik': 'Şantiye Şefi / Mühendis / Mimar',
      'altBaslik': 'Saha koordinasyonu, ekip puantajı, CAD proje ve günlük rapor',
      'ikon': LucideIcons.hardHat,
      'renk': Color(0xFF0E7490),
    },
    {
      'id': taseronKalfa,
      'baslik': 'Taşeron / Ekip Başı / Kalfa',
      'altBaslik': 'Kendi ekibinin puantajı, götürü/metraj iş alma ve ekip vitrini',
      'ikon': LucideIcons.users,
      'renk': Color(0xFF0F766E),
    },
    {
      'id': isciUsta,
      'baslik': 'Usta / İşçi / Operatör',
      'altBaslik': 'Kişisel yevmiye & mesai defteri, iş ilanları ve usta kartviziti',
      'ikon': LucideIcons.hammer,
      'renk': Color(0xFFD97706),
    },
  ];

  static String rolBasligi(String? rolId) {
    switch (rolId) {
      case muteahhit:
        return 'Müteahhit / Şirket';
      case santiyeSefi:
        return 'Şantiye Şefi / Mühendis';
      case taseronKalfa:
        return 'Taşeron / Ekip Başı';
      case isciUsta:
        return 'Usta / İşçi';
      default:
        return 'Belirtilmedi';
    }
  }

  static IconData rolIkonu(String? rolId) {
    switch (rolId) {
      case muteahhit:
        return LucideIcons.building2;
      case santiyeSefi:
        return LucideIcons.hardHat;
      case taseronKalfa:
        return LucideIcons.users;
      case isciUsta:
        return LucideIcons.hammer;
      default:
        return LucideIcons.idCard;
    }
  }

  /// Seçilen role göre "Ne iş yapıyor / Hangi branşta?" seçenekleri
  static List<String> bransSecenekleri(String rolId) {
    switch (rolId) {
      case muteahhit:
        return const [
          'Anahtar Teslim Konut & Yapı',
          'Kaba İnşaat & Betonarme',
          'Kentsel Dönüşüm & Taahhüt',
          'Tadilat, Dekorasyon & İnce İşler',
          'Altyapı, Yol & Hafriyat',
          'Çelik & Endüstriyel Yapı',
          'Yapı Malzemeleri & Tedarik',
        ];
      case santiyeSefi:
        return const [
          'İnşaat Mühendisi',
          'Mimar / İç Mimar',
          'Şantiye Şefi / Saha Koordinatörü',
          'İnşaat Teknikeri / Teknisyeni',
          'Harita / Elektrik / Makine Mühendisi',
          'İSG Uzmanı / Yapı Denetim',
        ];
      case taseronKalfa:
        return const [
          'Kalıp & Demir Ekibi',
          'Duvar, Sıva & Alçı Ekibi',
          'Boya & Dış Cephe Mantolama',
          'Seramik, Fayans & Mermer',
          'Elektrik & Mekanik Tesisat',
          'Çatı, İzolasyon & Su Yalıtımı',
          'Hafriyat, Yıkım & İş Makinesi',
          'Anahtar Teslim İnce İşler',
        ];
      case isciUsta:
      default:
        return const [
          'Kalıp Ustası / Kalıpçı',
          'Demir Ustası / Demirci',
          'Duvar & Sıva Ustası',
          'Alçı, Alçıpan & Boya Ustası',
          'Seramik & Fayans Ustası',
          'Elektrik / Sıhhi Tesisat Ustası',
          'Dış Cephe & İzolasyon Ustası',
          'Kaynakçı / Çelik Montaj Ustası',
          'Kepçe / Vinç / Kamyon Operatörü',
          'Saha Elemanı / Düz İşçi',
        ];
    }
  }

  /// Seçilen role göre "O işte ne görevde ve ne seviyede?" seçenekleri
  static List<String> seviyeSecenekleri(String rolId) {
    switch (rolId) {
      case muteahhit:
        return const [
          'Şirket Sahibi / Müteahhit',
          'Şirket Ortağı / Yönetim',
          'Proje & Taahhüt Yöneticisi',
          'Satınalma & İhale Sorumlusu',
        ];
      case santiyeSefi:
        return const [
          'Proje Müdürü / Baş Şef (10+ Yıl)',
          'Kıdemli Şantiye Şefi (5-10 Yıl)',
          'Saha Şefi / Mühendisi (2-5 Yıl)',
          'Yardımcı Saha Mühendisi / Tekniker',
        ];
      case taseronKalfa:
        return const [
          'Taşeron Firma Sahibi',
          'Baş Kalfa / Ekip Çavuşu',
          'Formen / Ekip Sorumlusu',
          'Götürü Ustası / Ekip Başı',
        ];
      case isciUsta:
      default:
        return const [
          'Baş Usta (10+ Yıl Deneyim)',
          'Usta (Kendi Başına İş Çıkaran)',
          'Kalfa / Kıdemli Usta',
          'Usta Yardımcısı / Kalfa Adayı',
          'Çırak / Yetiştirilmek Üzere',
          'Sertifikalı Operatör',
          'Düz İşçi / Yevmiyeli Çalışan',
        ];
    }
  }

  /// Çalışma şekli / ekip büyüklüğü seçenekleri
  static List<String> kapasiteVeyaCalismaSekliSecenekleri(String rolId) {
    switch (rolId) {
      case muteahhit:
      case santiyeSefi:
        return const [
          '1-3 Aktif Şantiye',
          '4-10 Aktif Şantiye',
          '10+ Büyük Ölçekli Proje',
          'Tekil Proje / Tadilat',
        ];
      case taseronKalfa:
        return const [
          '2 - 5 Kişilik Ekip',
          '6 - 12 Kişilik Ekip',
          '13 - 25 Kişilik Ekip',
          '25+ Kişilik Büyük Ekip',
        ];
      case isciUsta:
      default:
        return const [
          'Günlük Yevmiye Usulü',
          'Metrekare / Götürü Usulü',
          'Aylık Sabit Maaşlı',
          'Yevmiye veya Götürü (Farketmez)',
        ];
    }
  }
}

class KullaniciSahaProfili {
  final String kullaniciTipi; // muteahhit, santiye_sefi, taseron_kalfa, isci_usta
  final String brans; // Ne iş yaptığı / uzmanlık alanı
  final String seviye; // Görevi ve seviyesi
  final String calismaKapasitesi; // Ekip büyüklüğü veya çalışma şekli
  final String sirketAdi; // Müteahhit/Taşeron/Şef için firma adı
  final String sehir;
  final String telefon;
  final String hakkinda;
  final String webSitesi;
  final List<String> fotograflar;
  final double gunlukYevmiyeBeklentisi;
  final bool isAriyorum; // Usta/Taşeron için "İş Arıyorum / Ekibim Boşta"
  final bool ustaAriyorum; // Müteahhit/Şef için "Usta / Taşeron Arıyorum"
  final bool vitrindeGoster; // Şantiye Pazarı rehberinde gösterilsin mi

  const KullaniciSahaProfili({
    this.kullaniciTipi = '',
    this.brans = '',
    this.seviye = '',
    this.calismaKapasitesi = '',
    this.sirketAdi = '',
    this.sehir = 'İstanbul',
    this.telefon = '',
    this.hakkinda = '',
    this.webSitesi = '',
    this.fotograflar = const [],
    this.gunlukYevmiyeBeklentisi = 0,
    this.isAriyorum = false,
    this.ustaAriyorum = false,
    this.vitrindeGoster = true,
  });

  bool get tamamlandiMi =>
      kullaniciTipi.trim().isNotEmpty &&
      brans.trim().isNotEmpty &&
      seviye.trim().isNotEmpty;

  bool get isciVeyaUstaMi => kullaniciTipi == KullaniciRolu.isciUsta;
  bool get muteahhitVeyaYoneticiMi =>
      kullaniciTipi == KullaniciRolu.muteahhit ||
      kullaniciTipi == KullaniciRolu.santiyeSefi ||
      kullaniciTipi == KullaniciRolu.taseronKalfa;

  factory KullaniciSahaProfili.fromUserDoc(Map<String, dynamic>? data) {
    if (data == null) return const KullaniciSahaProfili();
    final nested = data['sahaProfili'] is Map
        ? Map<String, dynamic>.from(data['sahaProfili'] as Map)
        : <String, dynamic>{};

    String pickStr(String key, [String fallback = '']) {
      final v1 = (nested[key] ?? data[key])?.toString().trim() ?? '';
      return v1.isNotEmpty ? v1 : fallback;
    }

    return KullaniciSahaProfili(
      kullaniciTipi: pickStr('kullaniciTipi'),
      brans: pickStr('brans'),
      seviye: pickStr('seviye'),
      calismaKapasitesi: pickStr('calismaKapasitesi'),
      sirketAdi: pickStr('sirketAdi'),
      sehir: pickStr('sehir', 'İstanbul'),
      telefon: pickStr('telefon'),
      hakkinda: pickStr('hakkinda'),
      webSitesi: pickStr('webSitesi'),
      fotograflar: List<String>.from(
        (nested['fotograflar'] ?? data['fotograflar']) as List? ?? const [],
      ),
      gunlukYevmiyeBeklentisi:
          ((nested['gunlukYevmiyeBeklentisi'] ?? data['gunlukYevmiyeBeklentisi'] ?? 0)
                  as num)
              .toDouble(),
      isAriyorum: (nested['isAriyorum'] ?? data['isAriyorum']) == true,
      ustaAriyorum: (nested['ustaAriyorum'] ?? data['ustaAriyorum']) == true,
      vitrindeGoster:
          (nested['vitrindeGoster'] ?? data['vitrindeGoster'] ?? true) == true,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'kullaniciTipi': kullaniciTipi,
      'brans': brans,
      'seviye': seviye,
      'calismaKapasitesi': calismaKapasitesi,
      'sirketAdi': sirketAdi,
      'sehir': sehir,
      'telefon': telefon,
      'hakkinda': hakkinda,
      'webSitesi': webSitesi,
      'fotograflar': fotograflar,
      'gunlukYevmiyeBeklentisi': gunlukYevmiyeBeklentisi,
      'isAriyorum': isAriyorum,
      'ustaAriyorum': ustaAriyorum,
      'vitrindeGoster': vitrindeGoster,
      'profilGuncellemeTarihi': FieldValue.serverTimestamp(),
    };
  }
}

/// İnşaat Sektörü Bütün İş Kolları & Branş Kategorileri
class InsaatKategorileri {
  static const List<Map<String, dynamic>> tumu = [
    {
      'id': 'kalip_demir',
      'baslik': 'Kalıp & Demir (Birlikte)',
      'aciklama': 'Kalıp çakımı ve donatı demir bağlama ekibi',
      'ikon': LucideIcons.brickWall,
    },
    {
      'id': 'kalip',
      'baslik': 'Sadece Kalıp',
      'aciklama': 'Ahşap, çelik, tünel veya tırmanır kalıp işçiliği',
      'ikon': LucideIcons.hammer,
    },
    {
      'id': 'demir',
      'baslik': 'Sadece Demir',
      'aciklama': 'Temel, perde, kolon donatı bağlama ve büküm',
      'ikon': LucideIcons.wrench,
    },
    {
      'id': 'duz_isci',
      'baslik': 'Genel Şantiye Düz İşçisi (İşçi Arama)',
      'aciklama': 'Beden işçisi, malzeme taşıma, temizlik ve yevmiyeli saha elemanı',
      'ikon': LucideIcons.userRoundCheck,
    },
    {
      'id': 'kaba_iscilik',
      'baslik': 'Kaba İşçilik & Duvar',
      'aciklama': 'Tuğla, gazbeton, bims duvar örme ve kaba yapı işleri',
      'ikon': LucideIcons.layers,
    },
    {
      'id': 'siva',
      'baslik': 'Sıva (Kara, Alçı & Makine)',
      'aciklama': 'İç/dış kaba kara sıva, alçı perdah, makine alçı sıvası',
      'ikon': LucideIcons.paintRoller,
    },
    {
      'id': 'ince_iscilik',
      'baslik': 'İnce İşçilik & Boya',
      'aciklama': 'İç/dış boya badana, alçıpan, asma tavan, kartonpiyer',
      'ikon': LucideIcons.paintbrush,
    },
    {
      'id': 'seramik_fayans',
      'baslik': 'Seramik, Fayans & Granit',
      'aciklama': 'Zemin ve banyo fayans kaplama, mermer, granit döşeme',
      'ikon': LucideIcons.boxes,
    },
    {
      'id': 'sap',
      'baslik': 'Şap Dökümü',
      'aciklama': 'Helikopterli şap, tesviye betonu, kuru/yaş düz şap',
      'ikon': LucideIcons.gauge,
    },
    {
      'id': 'mantolama_cephe',
      'baslik': 'Dış Cephe Mantolama & Kompozit',
      'aciklama': 'Isı yalıtımı, kompozit panel, silikon/mekanik giydirme cephe',
      'ikon': LucideIcons.building2,
    },
    {
      'id': 'cati_izolasyon',
      'baslik': 'Çatı, Su & Isı Yalıtımı',
      'aciklama': 'Çatı karkas, membran, şıngıl, temel ve perde su izolasyonu',
      'ikon': LucideIcons.house,
    },
    {
      'id': 'elektrik',
      'baslik': 'Elektrik & Zayıf Akım',
      'aciklama': 'Şantiye elektrik hattı, kablo tavası, aydınlatma, pano',
      'ikon': LucideIcons.zap,
    },
    {
      'id': 'mekanik_tesisat',
      'baslik': 'Sıhhi & Mekanik Tesisat',
      'aciklama': 'Temiz/pis su tesisatı, kalorifer, doğalgaz, yangın hattı',
      'ikon': LucideIcons.wrench,
    },
    {
      'id': 'celik_kaynak',
      'baslik': 'Çelik Konstrüksiyon & Kaynak',
      'aciklama': 'Ağır/hafif çelik montajı, gazaltı ve elektrik kaynağı',
      'ikon': LucideIcons.flame,
    },
    {
      'id': 'hafriyat_yikim',
      'baslik': 'Hafriyat, Kazı & Yıkım',
      'aciklama': 'Temel kazısı, moloz nakliyesi, kontrollü bina yıkımı',
      'ikon': LucideIcons.pickaxe,
    },
    {
      'id': 'operator',
      'baslik': 'İş Makinesi Operatörü',
      'aciklama': 'Ekskavatör, beko loder, kule vinç, forklift, kamyon şoförü',
      'ikon': LucideIcons.hardHat,
    },
    {
      'id': 'peyzaj_cevre',
      'baslik': 'Peyzaj & Çevre Düzenleme',
      'aciklama': 'Kilit taşı, bordür, bahçe duvarı ve saha peyzajı',
      'ikon': LucideIcons.sparkles,
    },
    {
      'id': 'iskele',
      'baslik': 'İskele Kurulum & Söküm',
      'aciklama': 'Güvenlikli flanşlı dış cephe iskelesi montaj ve kiralama',
      'ikon': LucideIcons.layers,
    },
    {
      'id': 'hazir_beton_demir',
      'baslik': 'Hazır Beton, Demir & Malzeme Tedariki',
      'aciklama': 'C25/C35 hazır beton, nervürlü demir, tuğla, gazbeton ve yapı market',
      'ikon': LucideIcons.truck,
    },
    {
      'id': 'kiralik_vinc_makine',
      'baslik': 'Kule Vinç, Mobil Vinç & Makine Kiralama',
      'aciklama': 'Kule vinç, hiyap, ekskavatör, JCB, manitou ve jeneratör kiralama',
      'ikon': LucideIcons.tractor,
    },
    {
      'id': 'muhendislik_mimari',
      'baslik': 'Mühendislik, Mimari Proje & Yapı Denetim',
      'aciklama': 'Statik/mimari proje çizimi, harita aplikasyon, şantiye şefliği',
      'ikon': LucideIcons.compass,
    },
    {
      'id': 'isg_osgb',
      'baslik': 'İSG Danışmanlık, OSGB & KKD Ekipman',
      'aciklama': '6331 İSG uzmanlığı, yüksekte çalışma filesi ve KKD tedariki',
      'ikon': LucideIcons.shieldCheck,
    },
  ];

  static String kategoriAdi(String id) {
    final bul = tumu.firstWhere((e) => e['id'] == id, orElse: () => const {});
    return (bul['baslik'] as String?) ?? id;
  }

  static String baslikBul(String id) => kategoriAdi(id);

  static IconData kategoriIkonu(String id) {
    final bul = tumu.firstWhere((e) => e['id'] == id, orElse: () => const {});
    return (bul['ikon'] as IconData?) ?? LucideIcons.hardHat;
  }
}

/// Şantiye Pazarı İlan / Şirket / İş Arıyorum modeli
class SantiyePazarIlani {
  final String id;
  final String olusturanUid;
  final String olusturanAd;
  final String kullaniciTipi;
  final String ilanKategorisi; // 'is_ilani' | 'usta_ekip' | 'normal_isci' | 'sirket_vitrini'
  final String arananSeviye; // 'ekip' | 'usta' | 'normal_isci' | 'operator'
  final String ucretTipi; // 'metrekare' | 'goturu' | 'gunluk' | 'teklife_acik'
  final double ucretTutari;
  final String tahminiMetrajVeyaGun;
  final int ekipKisiSayisi;
  final bool konaklamaVarMi;
  final bool yemekVarMi;
  final String baslik;
  final String brans;
  final String seviye;
  final String sehir;
  final String ilce;
  final String sirketAdi;
  final String kapasiteVeyaUcret;
  final String aciklama;
  final String telefon;
  final DateTime tarih;
  final bool acilMi;

  // Sektörel / Web İlan Standart Alanları
  final String kategoriKodu; // 'kalip_demir', 'kalip', 'demir', 'duz_isci', 'siva', vb.
  final String projeTipi; // 'konut' | 'villa' | 'ticari' | 'fabrika' | 'altyapi' | 'tadilat'
  final String sgkDurumu; // 'sgk_yapilacak' | 'taseron_sozlesmesi' | 'yevmiyeli'
  final bool ulasimServisVarMi;
  final bool isgKkdSaglanacakMi;
  final bool fazlaMesaiVarMi;
  final String aletEkipmanDurumu; // 'santiyeden' | 'ustadan' | 'ortak'
  final String odemePeriyodu; // 'haftalik' | 'onbes_gunluk' | 'aylik' | 'is_bitimi'
  final bool avansImkaniVarMi;
  final String deneyimYili;
  final bool belgeGerekliMi;
  final String baslamaTarihiTipi; // 'hemen' | 'bir_hafta' | 'belirli_tarih'
  final String webSitesi; // İlan sahibinin veya şirketin web sitesi
  final List<String> fotograflar; // İlanın veya referans işlerin fotoğrafları

  // İstatistik & Favori Alanları
  final int goruntulenmeSayisi;
  final int favoriSayisi;
  final List<String> favorileyenUidler;

  // Süre & Premium Alanları
  final int ilanSuresiGun; // 3 (ücretsiz), 7 (1 hafta), 14 (2 hafta), 30 (1 ay)
  final DateTime? bitisTarihi;
  final bool oneCikarildiMi; // Vitrinde öne çıkarılan ilan

  // 4 Kullanıcı Gözüyle Zenginleştirilmiş Sektörel Alanlar
  final String ilanVerenHarfRolu; // 'muteahhit_proje' | 'kalfa_ekip' | 'bireysel_usta' | 'reklam_firma'
  final String bagliSantiyeId;
  final String bagliSantiyeAdi;
  final String isSuresi; // Örn: '45 Gün', '3 Ay', 'Sürekli'
  final String yapiDetayi; // Örn: '2 Blok • 48 Daire • B+8 Kat'
  final String odemeYontemi; // 'nakit_havale' | 'hakedis_fatura' | 'cek_vadeli' | 'barter_daire'
  final String sozlesmeTipi; // 'noter_onayli' | 'resmi_taseron' | 'santiye_protokolu'
  final bool faturaGerekliMi;
  final bool teminatKesintisiVarMi;
  final String ekipKadroDetayi; // Örn: '4 Usta, 2 Kalfa, 2 Düz İşçi'
  final String musaitlikDurumu; // 'hemen_bosta' | '3_gun_icinde' | '1_hafta_sonra' | 'randevulu'
  final bool sehirDisinaGiderMi;
  final List<String> ekipmanListesi; // Örn: ['Kendi Kalıbımız Var', 'Lazer & Ölçüm Aletleri']
  final List<String> sertifikalar; // Örn: ['MYK Belgesi', 'Ustalık Belgesi', 'İSG Yüksekte Çalışma']
  final String mesaiPolitikasi; // Örn: '%50 Zamlı', 'Saatlik Ek Ücret', 'Yevmiyeye Dahil'
  final String firmaTuru; // 'taseron_uygulama' | 'malzeme_tedarik' | 'makine_vinc_kiralama' | 'iskele_kalip_kiralama' | 'muhendislik_proje' | 'isg_osgb'
  final String hizmetBolgesi; // 'Tüm Türkiye' | 'Bölgesel (Çevre İller)' | 'Sadece Bulunduğu İl'
  final bool kurumsalFaturaVarMi;
  final String kampanyaBilgisi; // Örn: 'Peşin alımlarda %10 iskonto'
  final String fiyatListesiOzeti; // Örn: 'C30 Beton: 2.450 ₺/m³ • Flanşlı İskele: 45 ₺/m²'

  const SantiyePazarIlani({
    required this.id,
    required this.olusturanUid,
    required this.olusturanAd,
    required this.kullaniciTipi,
    required this.ilanKategorisi,
    this.arananSeviye = 'ekip',
    this.ucretTipi = 'gunluk',
    this.ucretTutari = 0,
    this.tahminiMetrajVeyaGun = '',
    this.ekipKisiSayisi = 1,
    this.konaklamaVarMi = false,
    this.yemekVarMi = true,
    required this.baslik,
    required this.brans,
    required this.seviye,
    required this.sehir,
    this.ilce = '',
    this.sirketAdi = '',
    this.kapasiteVeyaUcret = '',
    required this.aciklama,
    this.telefon = '',
    required this.tarih,
    this.acilMi = false,
    this.kategoriKodu = '',
    this.projeTipi = 'konut',
    this.sgkDurumu = 'sgk_yapilacak',
    this.ulasimServisVarMi = false,
    this.isgKkdSaglanacakMi = true,
    this.fazlaMesaiVarMi = false,
    this.aletEkipmanDurumu = 'santiyeden',
    this.odemePeriyodu = 'haftalik',
    this.avansImkaniVarMi = true,
    this.deneyimYili = '',
    this.belgeGerekliMi = false,
    this.baslamaTarihiTipi = 'hemen',
    this.webSitesi = '',
    this.fotograflar = const [],
    this.goruntulenmeSayisi = 0,
    this.favoriSayisi = 0,
    this.favorileyenUidler = const [],
    this.ilanSuresiGun = 3,
    this.bitisTarihi,
    this.oneCikarildiMi = false,
    this.ilanVerenHarfRolu = '',
    this.bagliSantiyeId = '',
    this.bagliSantiyeAdi = '',
    this.isSuresi = '',
    this.yapiDetayi = '',
    this.odemeYontemi = 'nakit_havale',
    this.sozlesmeTipi = 'resmi_taseron',
    this.faturaGerekliMi = false,
    this.teminatKesintisiVarMi = false,
    this.ekipKadroDetayi = '',
    this.musaitlikDurumu = 'hemen_bosta',
    this.sehirDisinaGiderMi = true,
    this.ekipmanListesi = const [],
    this.sertifikalar = const [],
    this.mesaiPolitikasi = '%50 Zamlı',
    this.firmaTuru = 'taseron_uygulama',
    this.hizmetBolgesi = 'Tüm Türkiye',
    this.kurumsalFaturaVarMi = true,
    this.kampanyaBilgisi = '',
    this.fiyatListesiOzeti = '',
  });

  bool get suresiDolduMu {
    final bitis = bitisTarihi ?? tarih.add(Duration(days: ilanSuresiGun));
    return DateTime.now().isAfter(bitis);
  }

  Duration get kalanSure {
    final bitis = bitisTarihi ?? tarih.add(Duration(days: ilanSuresiGun));
    return bitis.difference(DateTime.now());
  }

  String get kalanSureMetni {
    final sure = kalanSure;
    if (sure.isNegative) return 'Süresi Doldu';
    final gun = sure.inDays;
    final saat = sure.inHours % 24;
    final dakika = sure.inMinutes % 60;
    if (gun > 0) {
      return '$gun gün $saat saat';
    } else if (saat > 0) {
      return '$saat saat $dakika dk';
    } else {
      return '$dakika dakika kaldı';
    }
  }

  static String ucretTipiBasligi(String tip) {
    switch (tip) {
      case 'metrekare':
        return 'm² Hesabı';
      case 'ton':
        return 'Ton Hesabı';
      case 'daire':
        return 'Daire Başı';
      case 'oda':
        return 'Oda Başı';
      case 'adet':
        return 'Adet / Birim';
      case 'goturu':
        return 'Götürü / Paket';
      case 'gunluk':
        return 'Günlük Yevmiye';
      case 'aylik':
        return 'Aylık Maaş';
      case 'saatlik':
        return 'Saatlik / Sefer';
      case 'teklife_acik':
      default:
        return 'Teklife Açık';
    }
  }

  static String odemeYontemiBasligi(String kod) {
    switch (kod) {
      case 'nakit_havale':
        return 'Nakit / Banka Havale';
      case 'hakedis_fatura':
        return 'Resmi Hakediş + Fatura';
      case 'cek_vadeli':
        return 'Çek / Vadeli Ödeme';
      case 'barter_daire':
        return 'Daire / Araç Takası (Barter)';
      default:
        return 'Nakit / Havale';
    }
  }

  static String sozlesmeTipiBasligi(String kod) {
    switch (kod) {
      case 'noter_onayli':
        return 'Noter Onaylı Resmi Sözleşme';
      case 'resmi_taseron':
        return 'Yazılı Taşeron / Hizmet Sözleşmesi';
      case 'santiye_protokolu':
        return 'Şantiye Islak İmzalı Tutanak';
      default:
        return 'Yazılı Sözleşme';
    }
  }

  static String musaitlikDurumuBasligi(String kod) {
    switch (kod) {
      case 'hemen_bosta':
        return 'Hemen İşe Başlayabilir';
      case '3_gun_icinde':
        return '3 Gün İçinde Müsait';
      case '1_hafta_sonra':
        return '1 Hafta Sonra Müsait';
      case 'randevulu':
        return 'İleri Tarihli / Randevulu';
      default:
        return 'Müsait';
    }
  }

  static String firmaTuruBasligi(String kod) {
    switch (kod) {
      case 'malzeme_tedarik':
        return 'Yapı Malzemeleri, Beton & Demir Tedarik';
      case 'iskele_kalip_kiralama':
        return 'İskele & Kalıp Sistemleri Kiralama';
      case 'makine_vinc_kiralama':
        return 'Vinç, Kepçe & İş Makinesi Kiralama';
      case 'taseron_uygulama':
        return 'Kurumsal Taşeron & Taahhüt Firması';
      case 'muhendislik_proje':
        return 'Mühendislik, Mimari & Harita Ofisi';
      case 'isg_osgb':
        return 'İSG Danışmanlık, OSGB & KKD Tedarik';
      default:
        return 'Yapı & Taahhüt Firması';
    }
  }

  static String arananSeviyeBasligi(String seviyeKod) {
    switch (seviyeKod) {
      case 'ekip':
        return 'Taşeron / Usta Ekibi';
      case 'usta':
        return 'Kıdemli Usta / Kalfa';
      case 'normal_isci':
        return 'Normal İşçi / Yevmiyeci';
      case 'operator':
        return 'Operatör / Şoför';
      default:
        return 'Usta / Ekip';
    }
  }

  static String projeTipiBasligi(String kod) {
    switch (kod) {
      case 'konut':
        return 'Konut / Toplu Konut';
      case 'villa':
        return 'Villa / Müstakil';
      case 'ticari':
        return 'Ticari / AVM / Plaza';
      case 'fabrika':
        return 'Fabrika / Sanayi';
      case 'altyapi':
        return 'Altyapı / Yol / Köprü';
      case 'tadilat':
        return 'Tadilat / Restorasyon';
      default:
        return 'Genel Şantiye';
    }
  }

  static String sgkDurumBasligi(String kod) {
    switch (kod) {
      case 'sgk_yapilacak':
        return 'SGK Girişi Yapılacaktır';
      case 'taseron_sozlesmesi':
        return 'Fatura & Taşeron Sözleşmesi';
      case 'yevmiyeli':
        return 'Serbest / Günlük Yevmiye';
      default:
        return 'Görüşülecek';
    }
  }

  /// Binlik ayırıcılı temiz fiyat vurgusu (örn: "2.800 ₺ / Gün", "420 ₺ / m²")
  String get fiyatVurgusu {
    if (ucretTutari > 0) {
      final int tam = ucretTutari.round();
      final str = tam.toString();
      final buf = StringBuffer();
      for (int i = 0; i < str.length; i++) {
        final rev = str.length - i;
        buf.write(str[i]);
        if (rev > 1 && rev % 3 == 1) buf.write('.');
      }
      final formatted = buf.toString();
      switch (ucretTipi) {
        case 'metrekare':
          return '$formatted ₺ / m²';
        case 'ton':
          return '$formatted ₺ / Ton';
        case 'daire':
          return '$formatted ₺ / Daire';
        case 'oda':
          return '$formatted ₺ / Oda';
        case 'adet':
          return '$formatted ₺ / Adet';
        case 'gunluk':
          return '$formatted ₺ / Gün';
        case 'aylik':
          return '$formatted ₺ / Ay';
        case 'saatlik':
          return '$formatted ₺ / Saat';
        default:
          return '$formatted ₺';
      }
    }
    if (kapasiteVeyaUcret.trim().isNotEmpty) {
      return kapasiteVeyaUcret.trim();
    }
    return 'Teklif Usulü';
  }

  /// Kısa hesap türü etiketi (örn: "m² Hesabı", "Günlük", "Ton Hesabı")
  String get ucretTuruKisa {
    switch (ucretTipi) {
      case 'metrekare':
        return 'm² Hesabı';
      case 'ton':
        return 'Ton Hesabı';
      case 'daire':
        return 'Daire Başı';
      case 'oda':
        return 'Oda Başı';
      case 'adet':
        return 'Adet Başı';
      case 'goturu':
        return 'Götürü';
      case 'gunluk':
        return 'Günlük';
      case 'aylik':
        return 'Aylık';
      case 'saatlik':
        return 'Saatlik';
      default:
        return ucretTipiBasligi(ucretTipi);
    }
  }

  String get ucretEtiketi {
    if (ucretTutari > 0) {
      return '$fiyatVurgusu • $ucretTuruKisa';
    }
    if (kapasiteVeyaUcret.trim().isNotEmpty) {
      return '${kapasiteVeyaUcret.trim()} • $ucretTuruKisa';
    }
    return ucretTuruKisa;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'olusturanUid': olusturanUid,
      'olusturanAd': olusturanAd,
      'kullaniciTipi': kullaniciTipi,
      'ilanKategorisi': ilanKategorisi,
      'arananSeviye': arananSeviye,
      'ucretTipi': ucretTipi,
      'ucretTutari': ucretTutari,
      'tahminiMetrajVeyaGun': tahminiMetrajVeyaGun,
      'ekipKisiSayisi': ekipKisiSayisi,
      'konaklamaVarMi': konaklamaVarMi,
      'yemekVarMi': yemekVarMi,
      'baslik': baslik,
      'brans': brans,
      'seviye': seviye,
      'sehir': sehir,
      'ilce': ilce,
      'sirketAdi': sirketAdi,
      'kapasiteVeyaUcret': kapasiteVeyaUcret,
      'aciklama': aciklama,
      'telefon': telefon,
      'tarih': Timestamp.fromDate(tarih),
      'acilMi': acilMi,
      'kategoriKodu': kategoriKodu,
      'projeTipi': projeTipi,
      'sgkDurumu': sgkDurumu,
      'ulasimServisVarMi': ulasimServisVarMi,
      'isgKkdSaglanacakMi': isgKkdSaglanacakMi,
      'fazlaMesaiVarMi': fazlaMesaiVarMi,
      'aletEkipmanDurumu': aletEkipmanDurumu,
      'odemePeriyodu': odemePeriyodu,
      'avansImkaniVarMi': avansImkaniVarMi,
      'deneyimYili': deneyimYili,
      'belgeGerekliMi': belgeGerekliMi,
      'baslamaTarihiTipi': baslamaTarihiTipi,
      'webSitesi': webSitesi,
      'fotograflar': fotograflar,
      'goruntulenmeSayisi': goruntulenmeSayisi,
      'favoriSayisi': favoriSayisi,
      'favorileyenUidler': favorileyenUidler,
      'ilanSuresiGun': ilanSuresiGun,
      'bitisTarihi': bitisTarihi != null ? Timestamp.fromDate(bitisTarihi!) : null,
      'oneCikarildiMi': oneCikarildiMi,
      'ilanVerenHarfRolu': ilanVerenHarfRolu,
      'bagliSantiyeId': bagliSantiyeId,
      'bagliSantiyeAdi': bagliSantiyeAdi,
      'isSuresi': isSuresi,
      'yapiDetayi': yapiDetayi,
      'odemeYontemi': odemeYontemi,
      'sozlesmeTipi': sozlesmeTipi,
      'faturaGerekliMi': faturaGerekliMi,
      'teminatKesintisiVarMi': teminatKesintisiVarMi,
      'ekipKadroDetayi': ekipKadroDetayi,
      'musaitlikDurumu': musaitlikDurumu,
      'sehirDisinaGiderMi': sehirDisinaGiderMi,
      'ekipmanListesi': ekipmanListesi,
      'sertifikalar': sertifikalar,
      'mesaiPolitikasi': mesaiPolitikasi,
      'firmaTuru': firmaTuru,
      'hizmetBolgesi': hizmetBolgesi,
      'kurumsalFaturaVarMi': kurumsalFaturaVarMi,
      'kampanyaBilgisi': kampanyaBilgisi,
      'fiyatListesiOzeti': fiyatListesiOzeti,
    };
  }

  factory SantiyePazarIlani.fromMap(Map<String, dynamic> map) {
    DateTime parsedDate = DateTime.now();
    final rawDate = map['tarih'];
    if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    }

    final int suresiGun = ((map['ilanSuresiGun'] ?? 3) as num).toInt();
    DateTime? parsedBitis;
    final rawBitis = map['bitisTarihi'];
    if (rawBitis is Timestamp) {
      parsedBitis = rawBitis.toDate();
    } else if (rawBitis is String) {
      parsedBitis = DateTime.tryParse(rawBitis);
    }
    parsedBitis ??= parsedDate.add(Duration(days: suresiGun));

    return SantiyePazarIlani(
      id: (map['id'] ?? '').toString(),
      olusturanUid: (map['olusturanUid'] ?? '').toString(),
      olusturanAd: (map['olusturanAd'] ?? 'Şantiye Üyesi').toString(),
      kullaniciTipi:
          (map['kullaniciTipi'] ?? KullaniciRolu.muteahhit).toString(),
      ilanKategorisi: (map['ilanKategorisi'] ?? 'is_ilani').toString(),
      arananSeviye: (map['arananSeviye'] ?? 'ekip').toString(),
      ucretTipi: (map['ucretTipi'] ?? 'gunluk').toString(),
      ucretTutari: ((map['ucretTutari'] ?? 0) as num).toDouble(),
      tahminiMetrajVeyaGun: (map['tahminiMetrajVeyaGun'] ?? '').toString(),
      ekipKisiSayisi: ((map['ekipKisiSayisi'] ?? 1) as num).toInt(),
      konaklamaVarMi: map['konaklamaVarMi'] == true,
      yemekVarMi: (map['yemekVarMi'] ?? true) == true,
      baslik: (map['baslik'] ?? '').toString(),
      brans: (map['brans'] ?? '').toString(),
      seviye: (map['seviye'] ?? '').toString(),
      sehir: (map['sehir'] ?? 'İstanbul').toString(),
      ilce: (map['ilce'] ?? '').toString(),
      sirketAdi: (map['sirketAdi'] ?? '').toString(),
      kapasiteVeyaUcret: (map['kapasiteVeyaUcret'] ?? '').toString(),
      aciklama: (map['aciklama'] ?? '').toString(),
      telefon: (map['telefon'] ?? '').toString(),
      tarih: parsedDate,
      acilMi: map['acilMi'] == true,
      kategoriKodu: (map['kategoriKodu'] ?? '').toString(),
      projeTipi: (map['projeTipi'] ?? 'konut').toString(),
      sgkDurumu: (map['sgkDurumu'] ?? 'sgk_yapilacak').toString(),
      ulasimServisVarMi: map['ulasimServisVarMi'] == true,
      isgKkdSaglanacakMi: (map['isgKkdSaglanacakMi'] ?? true) == true,
      fazlaMesaiVarMi: map['fazlaMesaiVarMi'] == true,
      aletEkipmanDurumu: (map['aletEkipmanDurumu'] ?? 'santiyeden').toString(),
      odemePeriyodu: (map['odemePeriyodu'] ?? 'haftalik').toString(),
      avansImkaniVarMi: (map['avansImkaniVarMi'] ?? true) == true,
      deneyimYili: (map['deneyimYili'] ?? '').toString(),
      belgeGerekliMi: map['belgeGerekliMi'] == true,
      baslamaTarihiTipi: (map['baslamaTarihiTipi'] ?? 'hemen').toString(),
      webSitesi: (map['webSitesi'] ?? '').toString(),
      fotograflar: List<String>.from(
        map['fotograflar'] as List? ?? const [],
      ),
      goruntulenmeSayisi: ((map['goruntulenmeSayisi'] ?? 0) as num).toInt(),
      favoriSayisi: ((map['favoriSayisi'] ?? 0) as num).toInt(),
      favorileyenUidler: List<String>.from(map['favorileyenUidler'] as List? ?? const []),
      ilanSuresiGun: suresiGun,
      bitisTarihi: parsedBitis,
      oneCikarildiMi: map['oneCikarildiMi'] == true,
      ilanVerenHarfRolu: (map['ilanVerenHarfRolu'] ?? '').toString(),
      bagliSantiyeId: (map['bagliSantiyeId'] ?? '').toString(),
      bagliSantiyeAdi: (map['bagliSantiyeAdi'] ?? '').toString(),
      isSuresi: (map['isSuresi'] ?? '').toString(),
      yapiDetayi: (map['yapiDetayi'] ?? '').toString(),
      odemeYontemi: (map['odemeYontemi'] ?? 'nakit_havale').toString(),
      sozlesmeTipi: (map['sozlesmeTipi'] ?? 'resmi_taseron').toString(),
      faturaGerekliMi: map['faturaGerekliMi'] == true,
      teminatKesintisiVarMi: map['teminatKesintisiVarMi'] == true,
      ekipKadroDetayi: (map['ekipKadroDetayi'] ?? '').toString(),
      musaitlikDurumu: (map['musaitlikDurumu'] ?? 'hemen_bosta').toString(),
      sehirDisinaGiderMi: (map['sehirDisinaGiderMi'] ?? true) == true,
      ekipmanListesi: List<String>.from(map['ekipmanListesi'] as List? ?? const []),
      sertifikalar: List<String>.from(map['sertifikalar'] as List? ?? const []),
      mesaiPolitikasi: (map['mesaiPolitikasi'] ?? '%50 Zamlı').toString(),
      firmaTuru: (map['firmaTuru'] ?? 'taseron_uygulama').toString(),
      hizmetBolgesi: (map['hizmetBolgesi'] ?? 'Tüm Türkiye').toString(),
      kurumsalFaturaVarMi: (map['kurumsalFaturaVarMi'] ?? true) == true,
      kampanyaBilgisi: (map['kampanyaBilgisi'] ?? '').toString(),
      fiyatListesiOzeti: (map['fiyatListesiOzeti'] ?? '').toString(),
    );
  }
}

/// Şantiye Pazarında İlan Sahibi / Ekip Yöneticisi ile Müteahhit Arasındaki İletişim & Anlaşma Teklifi Modeli
class PazarAnlasmaTeklifi {
  final String id;
  final String ilanId;
  final String ilanBaslik;
  final String gonderenUid;
  final String gonderenAd;
  final String gonderenTelefon;
  final String gonderenTeamId;
  final String aliciUid;
  final String aliciAd;
  final String aliciTelefon;
  final String brans;
  final String ekipAdi; // Örn: "Sıvacı Ekibi", "Kalıpçı Ekibi", "Demir Ustası"
  final String santiyeId;
  final String santiyeAdi;
  final String ucretTipi; // 'metrekare' | 'goturu' | 'gunluk' | 'oda' | 'adet' | 'daire' | 'ton'
  final String isBirimi; // 'm²', 'oda', 'adet', 'daire', 'ton', 'gün', '%'
  final double birimUcret;
  final double tahminiIsMiktari; // m², oda, gün veya 1 paket
  final int ekipKisiSayisi;
  final String durum; // 'bekliyor' | 'karsi_teklif' | 'onaylandi' | 'ekibe_aktarildi' | 'reddedildi'
  final List<Map<String, dynamic>> mesajlar;
  final DateTime guncellenmeTarihi;

  // Resmi / Noter Onaylı Sözleşme & Anlaşma Şartları Alanları
  final String anlasmaTuru; // 'ekip_projeye' | 'isci_ekibe' | 'tedarik_hizmet'
  final String sozlesmeTipi; // 'noter_onayli' | 'resmi_taseron' | 'isci_hizmet'
  final bool noterOnayliMi;
  final String isverenTcVergiNo;
  final String yukleniciTcVergiNo;
  final String odemeYontemi; // 'nakit_havale' | 'hakedis_fatura' | 'cek_vadeli' | 'barter_daire'
  final String odemePeriyodu; // 'haftalik' | 'onbes_gunluk' | 'aylik' | 'is_bitimi'
  final double avansTutari;
  final String isBaslangicTarihi;
  final String isSuresiVeyaTeslim;
  final String gecikmeCezasi;
  final String garantiSuresi;
  final bool konaklamaVarMi;
  final bool yemekVarMi;
  final bool ulasimVarMi;
  final String sgkVeIsgSarti;
  final String malzemeAletSarti;
  final String ozelSartlar;
  final String hedefOzelEkipId;
  final String hedefOzelEkipAdi;

  const PazarAnlasmaTeklifi({
    required this.id,
    required this.ilanId,
    required this.ilanBaslik,
    required this.gonderenUid,
    required this.gonderenAd,
    this.gonderenTelefon = '',
    this.gonderenTeamId = '',
    required this.aliciUid,
    required this.aliciAd,
    this.aliciTelefon = '',
    required this.brans,
    required this.ekipAdi,
    this.santiyeId = '',
    this.santiyeAdi = 'Genel Şantiye',
    required this.ucretTipi,
    this.isBirimi = '',
    required this.birimUcret,
    this.tahminiIsMiktari = 1,
    this.ekipKisiSayisi = 1,
    this.durum = 'bekliyor',
    this.mesajlar = const [],
    required this.guncellenmeTarihi,
    this.anlasmaTuru = 'ekip_projeye',
    this.sozlesmeTipi = 'resmi_taseron',
    this.noterOnayliMi = false,
    this.isverenTcVergiNo = '',
    this.yukleniciTcVergiNo = '',
    this.odemeYontemi = 'nakit_havale',
    this.odemePeriyodu = 'haftalik',
    this.avansTutari = 0,
    this.isBaslangicTarihi = '',
    this.isSuresiVeyaTeslim = '30 İş Günü',
    this.gecikmeCezasi = 'Günlük binde 2 gecikme cezası',
    this.garantiSuresi = '12 Ay İşçilik Kusur Garantisi',
    this.konaklamaVarMi = true,
    this.yemekVarMi = true,
    this.ulasimVarMi = true,
    this.sgkVeIsgSarti = '6331 Sayılı İSG Kanunu ve 5510 Sayılı SGK mevzuatına tam uyum zorunludur.',
    this.malzemeAletSarti = 'Ana inşaat malzemeleri işverene, el aletleri yükleniciye aittir.',
    this.ozelSartlar = '',
    this.hedefOzelEkipId = '',
    this.hedefOzelEkipAdi = '',
  });

  PazarAnlasmaTeklifi copyWith({
    String? id,
    String? ilanId,
    String? ilanBaslik,
    String? gonderenUid,
    String? gonderenAd,
    String? gonderenTelefon,
    String? gonderenTeamId,
    String? aliciUid,
    String? aliciAd,
    String? aliciTelefon,
    String? brans,
    String? ekipAdi,
    String? santiyeId,
    String? santiyeAdi,
    String? ucretTipi,
    String? isBirimi,
    double? birimUcret,
    double? tahminiIsMiktari,
    int? ekipKisiSayisi,
    String? durum,
    List<Map<String, dynamic>>? mesajlar,
    DateTime? guncellenmeTarihi,
    String? anlasmaTuru,
    String? sozlesmeTipi,
    bool? noterOnayliMi,
    String? isverenTcVergiNo,
    String? yukleniciTcVergiNo,
    String? odemeYontemi,
    String? odemePeriyodu,
    double? avansTutari,
    String? isBaslangicTarihi,
    String? isSuresiVeyaTeslim,
    String? gecikmeCezasi,
    String? garantiSuresi,
    bool? konaklamaVarMi,
    bool? yemekVarMi,
    bool? ulasimVarMi,
    String? sgkVeIsgSarti,
    String? malzemeAletSarti,
    String? ozelSartlar,
    String? hedefOzelEkipId,
    String? hedefOzelEkipAdi,
  }) {
    return PazarAnlasmaTeklifi(
      id: id ?? this.id,
      ilanId: ilanId ?? this.ilanId,
      ilanBaslik: ilanBaslik ?? this.ilanBaslik,
      gonderenUid: gonderenUid ?? this.gonderenUid,
      gonderenAd: gonderenAd ?? this.gonderenAd,
      gonderenTelefon: gonderenTelefon ?? this.gonderenTelefon,
      gonderenTeamId: gonderenTeamId ?? this.gonderenTeamId,
      aliciUid: aliciUid ?? this.aliciUid,
      aliciAd: aliciAd ?? this.aliciAd,
      aliciTelefon: aliciTelefon ?? this.aliciTelefon,
      brans: brans ?? this.brans,
      ekipAdi: ekipAdi ?? this.ekipAdi,
      santiyeId: santiyeId ?? this.santiyeId,
      santiyeAdi: santiyeAdi ?? this.santiyeAdi,
      ucretTipi: ucretTipi ?? this.ucretTipi,
      isBirimi: isBirimi ?? this.isBirimi,
      birimUcret: birimUcret ?? this.birimUcret,
      tahminiIsMiktari: tahminiIsMiktari ?? this.tahminiIsMiktari,
      ekipKisiSayisi: ekipKisiSayisi ?? this.ekipKisiSayisi,
      durum: durum ?? this.durum,
      mesajlar: mesajlar ?? this.mesajlar,
      guncellenmeTarihi: guncellenmeTarihi ?? this.guncellenmeTarihi,
      anlasmaTuru: anlasmaTuru ?? this.anlasmaTuru,
      sozlesmeTipi: sozlesmeTipi ?? this.sozlesmeTipi,
      noterOnayliMi: noterOnayliMi ?? this.noterOnayliMi,
      isverenTcVergiNo: isverenTcVergiNo ?? this.isverenTcVergiNo,
      yukleniciTcVergiNo: yukleniciTcVergiNo ?? this.yukleniciTcVergiNo,
      odemeYontemi: odemeYontemi ?? this.odemeYontemi,
      odemePeriyodu: odemePeriyodu ?? this.odemePeriyodu,
      avansTutari: avansTutari ?? this.avansTutari,
      isBaslangicTarihi: isBaslangicTarihi ?? this.isBaslangicTarihi,
      isSuresiVeyaTeslim: isSuresiVeyaTeslim ?? this.isSuresiVeyaTeslim,
      gecikmeCezasi: gecikmeCezasi ?? this.gecikmeCezasi,
      garantiSuresi: garantiSuresi ?? this.garantiSuresi,
      konaklamaVarMi: konaklamaVarMi ?? this.konaklamaVarMi,
      yemekVarMi: yemekVarMi ?? this.yemekVarMi,
      ulasimVarMi: ulasimVarMi ?? this.ulasimVarMi,
      sgkVeIsgSarti: sgkVeIsgSarti ?? this.sgkVeIsgSarti,
      malzemeAletSarti: malzemeAletSarti ?? this.malzemeAletSarti,
      ozelSartlar: ozelSartlar ?? this.ozelSartlar,
      hedefOzelEkipId: hedefOzelEkipId ?? this.hedefOzelEkipId,
      hedefOzelEkipAdi: hedefOzelEkipAdi ?? this.hedefOzelEkipAdi,
    );
  }

  String get birimMetni {
    if (isBirimi.isNotEmpty) return isBirimi;
    switch (ucretTipi) {
      case 'oda':
        return 'Oda';
      case 'adet':
        return 'Adet';
      case 'daire':
        return 'Daire';
      case 'ton':
        return 'Ton';
      case 'goturu':
        return 'Paket';
      case 'gunluk':
        return 'Gün';
      case 'metrekare':
      default:
        return 'm²';
    }
  }

  double get toplamTahminiTutar {
    if (ucretTipi == 'goturu') return birimUcret;
    return birimUcret * (tahminiIsMiktari <= 0 ? 1 : tahminiIsMiktari);
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ilanId': ilanId,
      'ilanBaslik': ilanBaslik,
      'gonderenUid': gonderenUid,
      'gonderenAd': gonderenAd,
      'gonderenTelefon': gonderenTelefon,
      'gonderenTeamId': gonderenTeamId,
      'aliciUid': aliciUid,
      'aliciAd': aliciAd,
      'aliciTelefon': aliciTelefon,
      'brans': brans,
      'ekipAdi': ekipAdi,
      'santiyeId': santiyeId,
      'santiyeAdi': santiyeAdi,
      'ucretTipi': ucretTipi,
      'isBirimi': isBirimi,
      'birimUcret': birimUcret,
      'tahminiIsMiktari': tahminiIsMiktari,
      'ekipKisiSayisi': ekipKisiSayisi,
      'durum': durum,
      'mesajlar': mesajlar,
      'guncellenmeTarihi': Timestamp.fromDate(guncellenmeTarihi),
      'anlasmaTuru': anlasmaTuru,
      'sozlesmeTipi': sozlesmeTipi,
      'noterOnayliMi': noterOnayliMi,
      'isverenTcVergiNo': isverenTcVergiNo,
      'yukleniciTcVergiNo': yukleniciTcVergiNo,
      'odemeYontemi': odemeYontemi,
      'odemePeriyodu': odemePeriyodu,
      'avansTutari': avansTutari,
      'isBaslangicTarihi': isBaslangicTarihi,
      'isSuresiVeyaTeslim': isSuresiVeyaTeslim,
      'gecikmeCezasi': gecikmeCezasi,
      'garantiSuresi': garantiSuresi,
      'konaklamaVarMi': konaklamaVarMi,
      'yemekVarMi': yemekVarMi,
      'ulasimVarMi': ulasimVarMi,
      'sgkVeIsgSarti': sgkVeIsgSarti,
      'malzemeAletSarti': malzemeAletSarti,
      'ozelSartlar': ozelSartlar,
      'hedefOzelEkipId': hedefOzelEkipId,
      'hedefOzelEkipAdi': hedefOzelEkipAdi,
    };
  }

  factory PazarAnlasmaTeklifi.fromMap(Map<String, dynamic> map) {
    DateTime parsedDate = DateTime.now();
    final rawDate = map['guncellenmeTarihi'];
    if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    }
    final rawMsgs = map['mesajlar'] as List<dynamic>? ?? const [];
    final int kisi = ((map['ekipKisiSayisi'] ?? 1) as num).toInt();
    return PazarAnlasmaTeklifi(
      id: (map['id'] ?? '').toString(),
      ilanId: (map['ilanId'] ?? '').toString(),
      ilanBaslik: (map['ilanBaslik'] ?? '').toString(),
      gonderenUid: (map['gonderenUid'] ?? '').toString(),
      gonderenAd: (map['gonderenAd'] ?? '').toString(),
      gonderenTelefon: (map['gonderenTelefon'] ?? '').toString(),
      gonderenTeamId: (map['gonderenTeamId'] ?? '').toString(),
      aliciUid: (map['aliciUid'] ?? '').toString(),
      aliciAd: (map['aliciAd'] ?? '').toString(),
      aliciTelefon: (map['aliciTelefon'] ?? '').toString(),
      brans: (map['brans'] ?? '').toString(),
      ekipAdi: (map['ekipAdi'] ?? 'Saha Ekibi').toString(),
      santiyeId: (map['santiyeId'] ?? '').toString(),
      santiyeAdi: (map['santiyeAdi'] ?? 'Genel Şantiye').toString(),
      ucretTipi: (map['ucretTipi'] ?? 'metrekare').toString(),
      isBirimi: (map['isBirimi'] ?? '').toString(),
      birimUcret: ((map['birimUcret'] ?? 0) as num).toDouble(),
      tahminiIsMiktari: ((map['tahminiIsMiktari'] ?? 1) as num).toDouble(),
      ekipKisiSayisi: kisi,
      durum: (map['durum'] ?? 'bekliyor').toString(),
      mesajlar:
          rawMsgs
              .whereType<Map>()
              .map((m) => Map<String, dynamic>.from(m))
              .toList(),
      guncellenmeTarihi: parsedDate,
      anlasmaTuru: (map['anlasmaTuru'] ?? (kisi > 1 ? 'ekip_projeye' : 'isci_ekibe')).toString(),
      sozlesmeTipi: (map['sozlesmeTipi'] ?? 'resmi_taseron').toString(),
      noterOnayliMi: map['noterOnayliMi'] == true,
      isverenTcVergiNo: (map['isverenTcVergiNo'] ?? '').toString(),
      yukleniciTcVergiNo: (map['yukleniciTcVergiNo'] ?? '').toString(),
      odemeYontemi: (map['odemeYontemi'] ?? 'nakit_havale').toString(),
      odemePeriyodu: (map['odemePeriyodu'] ?? 'haftalik').toString(),
      avansTutari: ((map['avansTutari'] ?? 0) as num).toDouble(),
      isBaslangicTarihi: (map['isBaslangicTarihi'] ?? '').toString(),
      isSuresiVeyaTeslim: (map['isSuresiVeyaTeslim'] ?? '30 İş Günü').toString(),
      gecikmeCezasi: (map['gecikmeCezasi'] ?? 'Günlük binde 2 gecikme cezası').toString(),
      garantiSuresi: (map['garantiSuresi'] ?? '12 Ay İşçilik Kusur Garantisi').toString(),
      konaklamaVarMi: (map['konaklamaVarMi'] ?? true) == true,
      yemekVarMi: (map['yemekVarMi'] ?? true) == true,
      ulasimVarMi: (map['ulasimVarMi'] ?? true) == true,
      sgkVeIsgSarti: (map['sgkVeIsgSarti'] ?? '6331 Sayılı İSG Kanunu ve 5510 Sayılı SGK mevzuatına tam uyum zorunludur.').toString(),
      malzemeAletSarti: (map['malzemeAletSarti'] ?? 'Ana inşaat malzemeleri işverene, el aletleri yükleniciye aittir.').toString(),
      ozelSartlar: (map['ozelSartlar'] ?? '').toString(),
      hedefOzelEkipId: (map['hedefOzelEkipId'] ?? '').toString(),
      hedefOzelEkipAdi: (map['hedefOzelEkipAdi'] ?? '').toString(),
    );
  }
}

/// Şantiyeye Özel Atanmış Taşeron / Usta Ekibi (Örn: "Sıvacı Ekibi") ve Hakediş / Puantaj Modeli
class SantiyeOzelEkibi {
  final String id;
  final String ekipAdi; // Örn: "Sıvacı Ekibi", "Kalıpçı Ekibi"
  final String brans;
  final String ekipBasiAd;
  final String ekipBasiTelefon;
  final String? ekipBasiUid;
  final String santiyeId;
  final String santiyeAdi;
  final int kisiSayisi;
  final String anlasmaTipi; // 'metrekare' | 'goturu' | 'gunluk' | 'oda' | 'adet' | 'daire' | 'ton'
  final String isBirimi; // 'm²', 'oda', 'adet', 'daire', 'ton', 'gün', '%'
  final double birimUcret; // m² birim fiyatı, oda fiyatı, götürü paket tutarı veya günlük ekip yevmiyesi
  final double toplamAnlasmaMiktari; // Toplam m², toplam oda, toplam gün veya 100 (%)
  final double tamamlananMiktar; // Yapılan m², biten oda, çalışılan gün veya tamamlanan %
  final double toplamHakedisTutari;
  final double odenenTutar;
  final String? bagliIsciId; // İşçiler sekmesindeki karşılığı
  final List<Map<String, dynamic>> hakedisKayitlari;
  final DateTime olusturulmaTarihi;

  const SantiyeOzelEkibi({
    required this.id,
    required this.ekipAdi,
    required this.brans,
    required this.ekipBasiAd,
    this.ekipBasiTelefon = '',
    this.ekipBasiUid,
    this.santiyeId = '',
    required this.santiyeAdi,
    this.kisiSayisi = 1,
    required this.anlasmaTipi,
    this.isBirimi = '',
    required this.birimUcret,
    this.toplamAnlasmaMiktari = 100,
    this.tamamlananMiktar = 0,
    this.toplamHakedisTutari = 0,
    this.odenenTutar = 0,
    this.bagliIsciId,
    this.hakedisKayitlari = const [],
    required this.olusturulmaTarihi,
  });

  double get kalanBakiye => toplamHakedisTutari - odenenTutar;

  double get ilerlemeOrani {
    if (toplamAnlasmaMiktari <= 0) return 0;
    final ratio = tamamlananMiktar / toplamAnlasmaMiktari;
    return ratio.clamp(0.0, 1.0);
  }

  String get birimEtiketi {
    if (isBirimi.isNotEmpty) return isBirimi;
    switch (anlasmaTipi) {
      case 'oda':
        return 'Oda';
      case 'adet':
        return 'Adet';
      case 'daire':
        return 'Daire';
      case 'ton':
        return 'Ton';
      case 'metrekare':
        return 'm²';
      case 'goturu':
        return '%';
      case 'gunluk':
      default:
        return 'Gün';
    }
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'ekipAdi': ekipAdi,
      'brans': brans,
      'ekipBasiAd': ekipBasiAd,
      'ekipBasiTelefon': ekipBasiTelefon,
      if (ekipBasiUid != null) 'ekipBasiUid': ekipBasiUid,
      'santiyeId': santiyeId,
      'santiyeAdi': santiyeAdi,
      'kisiSayisi': kisiSayisi,
      'anlasmaTipi': anlasmaTipi,
      'isBirimi': isBirimi,
      'birimUcret': birimUcret,
      'toplamAnlasmaMiktari': toplamAnlasmaMiktari,
      'tamamlananMiktar': tamamlananMiktar,
      'toplamHakedisTutari': toplamHakedisTutari,
      'odenenTutar': odenenTutar,
      if (bagliIsciId != null) 'bagliIsciId': bagliIsciId,
      'hakedisKayitlari': hakedisKayitlari,
      'olusturulmaTarihi': Timestamp.fromDate(olusturulmaTarihi),
    };
  }

  factory SantiyeOzelEkibi.fromMap(Map<String, dynamic> map, String docId) {
    DateTime parsedDate = DateTime.now();
    final rawDate = map['olusturulmaTarihi'];
    if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    }
    final rawLogs = map['hakedisKayitlari'] as List<dynamic>? ?? const [];
    return SantiyeOzelEkibi(
      id: docId.isNotEmpty ? docId : (map['id'] ?? '').toString(),
      ekipAdi: (map['ekipAdi'] ?? 'Saha Ekibi').toString(),
      brans: (map['brans'] ?? '').toString(),
      ekipBasiAd: (map['ekipBasiAd'] ?? '').toString(),
      ekipBasiTelefon: (map['ekipBasiTelefon'] ?? '').toString(),
      ekipBasiUid: map['ekipBasiUid'] as String?,
      santiyeId: (map['santiyeId'] ?? '').toString(),
      santiyeAdi: (map['santiyeAdi'] ?? 'Genel Şantiye').toString(),
      kisiSayisi: ((map['kisiSayisi'] ?? 1) as num).toInt(),
      anlasmaTipi: (map['anlasmaTipi'] ?? 'metrekare').toString(),
      isBirimi: (map['isBirimi'] ?? '').toString(),
      birimUcret: ((map['birimUcret'] ?? 0) as num).toDouble(),
      toplamAnlasmaMiktari:
          ((map['toplamAnlasmaMiktari'] ?? 100) as num).toDouble(),
      tamamlananMiktar: ((map['tamamlananMiktar'] ?? 0) as num).toDouble(),
      toplamHakedisTutari:
          ((map['toplamHakedisTutari'] ?? 0) as num).toDouble(),
      odenenTutar: ((map['odenenTutar'] ?? 0) as num).toDouble(),
      bagliIsciId: map['bagliIsciId'] as String?,
      hakedisKayitlari:
          rawLogs
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList(),
      olusturulmaTarihi: parsedDate,
    );
  }
}

/// Benzer İlan ve Arama Bildirim Alarmı Modeli
class PazarIlanAlarmi {
  final String id;
  final String sehir; // 'Tüm Türkiye' veya il adı
  final String bransFiltre; // Boş ise tüm branşlar
  final String arananSeviye; // 'tumu' | 'ekip' | 'usta' | 'normal_isci'
  final String ucretTipi; // 'tumu' | 'metrekare' | 'goturu' | 'gunluk'
  final String anahtarKelime;
  final bool aktif;

  const PazarIlanAlarmi({
    required this.id,
    this.sehir = 'Tüm Türkiye',
    this.bransFiltre = '',
    this.arananSeviye = 'tumu',
    this.ucretTipi = 'tumu',
    this.anahtarKelime = '',
    this.aktif = true,
  });

  bool ilanaUyuyorMu(SantiyePazarIlani ilan) {
    if (!aktif) return false;
    if (sehir != 'Tüm Türkiye' && ilan.sehir != sehir) return false;
    if (arananSeviye != 'tumu' && ilan.arananSeviye != arananSeviye) {
      return false;
    }
    if (ucretTipi != 'tumu' && ilan.ucretTipi != ucretTipi) return false;
    if (bransFiltre.trim().isNotEmpty &&
        !ilan.brans.toLowerCase().contains(bransFiltre.toLowerCase()) &&
        !ilan.baslik.toLowerCase().contains(bransFiltre.toLowerCase())) {
      return false;
    }
    if (anahtarKelime.trim().isNotEmpty) {
      final q = anahtarKelime.toLowerCase();
      final hay =
          '${ilan.baslik} ${ilan.brans} ${ilan.aciklama} ${ilan.seviye}'
              .toLowerCase();
      if (!hay.contains(q)) return false;
    }
    return true;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sehir': sehir,
      'bransFiltre': bransFiltre,
      'arananSeviye': arananSeviye,
      'ucretTipi': ucretTipi,
      'anahtarKelime': anahtarKelime,
      'aktif': aktif,
    };
  }

  factory PazarIlanAlarmi.fromMap(Map<String, dynamic> map) {
    return PazarIlanAlarmi(
      id: (map['id'] ?? '').toString(),
      sehir: (map['sehir'] ?? 'Tüm Türkiye').toString(),
      bransFiltre: (map['bransFiltre'] ?? '').toString(),
      arananSeviye: (map['arananSeviye'] ?? 'tumu').toString(),
      ucretTipi: (map['ucretTipi'] ?? 'tumu').toString(),
      anahtarKelime: (map['anahtarKelime'] ?? '').toString(),
      aktif: (map['aktif'] ?? true) == true,
    );
  }
}

/// Kullanıcının veya Şirketin Tamamladığı Geçmiş İşler & Portföy Modeli
class KullaniciIsGecmisi {
  final String id;
  final String kullaniciUid;
  final String projeAdi;
  final String isVerenVeyaSirket;
  final String rolVeyaKapsam;
  final String sehir;
  final String tamamlanmaYili;
  final String metrajVeyaBuyukluk;
  final String aciklama;
  final DateTime tarih;

  const KullaniciIsGecmisi({
    required this.id,
    required this.kullaniciUid,
    required this.projeAdi,
    required this.isVerenVeyaSirket,
    this.rolVeyaKapsam = '',
    this.sehir = '',
    this.tamamlanmaYili = '',
    this.metrajVeyaBuyukluk = '',
    this.aciklama = '',
    required this.tarih,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'kullaniciUid': kullaniciUid,
      'projeAdi': projeAdi,
      'isVerenVeyaSirket': isVerenVeyaSirket,
      'rolVeyaKapsam': rolVeyaKapsam,
      'sehir': sehir,
      'tamamlanmaYili': tamamlanmaYili,
      'metrajVeyaBuyukluk': metrajVeyaBuyukluk,
      'aciklama': aciklama,
      'tarih': Timestamp.fromDate(tarih),
    };
  }

  factory KullaniciIsGecmisi.fromMap(Map<String, dynamic> map) {
    DateTime parsedDate = DateTime.now();
    final rawDate = map['tarih'];
    if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    }
    return KullaniciIsGecmisi(
      id: (map['id'] ?? '').toString(),
      kullaniciUid: (map['kullaniciUid'] ?? '').toString(),
      projeAdi: (map['projeAdi'] ?? '').toString(),
      isVerenVeyaSirket: (map['isVerenVeyaSirket'] ?? '').toString(),
      rolVeyaKapsam: (map['rolVeyaKapsam'] ?? '').toString(),
      sehir: (map['sehir'] ?? '').toString(),
      tamamlanmaYili: (map['tamamlanmaYili'] ?? '').toString(),
      metrajVeyaBuyukluk: (map['metrajVeyaBuyukluk'] ?? '').toString(),
      aciklama: (map['aciklama'] ?? '').toString(),
      tarih: parsedDate,
    );
  }
}

/// Şantiye Pazarı ve Profesyonel Profil Referans & Değerlendirme Modeli
class KullaniciReferansi {
  final String id;
  final String hedefUid; // Referansı alan usta/şirket
  final String hedefAd;
  final String referansVerenUid; // Referansı yazan kişi/şirket
  final String referansVerenAd;
  final String referansVerenSirket;
  final String referansVerenUnvan;
  final String referansVerenTelefon;
  final String projeAdi;
  final String yorum;
  final double puan; // 1.0 - 5.0
  final DateTime tarih;

  const KullaniciReferansi({
    required this.id,
    required this.hedefUid,
    this.hedefAd = '',
    required this.referansVerenUid,
    required this.referansVerenAd,
    this.referansVerenSirket = '',
    this.referansVerenUnvan = '',
    this.referansVerenTelefon = '',
    this.projeAdi = '',
    required this.yorum,
    this.puan = 5.0,
    required this.tarih,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'hedefUid': hedefUid,
      'hedefAd': hedefAd,
      'referansVerenUid': referansVerenUid,
      'referansVerenAd': referansVerenAd,
      'referansVerenSirket': referansVerenSirket,
      'referansVerenUnvan': referansVerenUnvan,
      'referansVerenTelefon': referansVerenTelefon,
      'projeAdi': projeAdi,
      'yorum': yorum,
      'puan': puan,
      'tarih': Timestamp.fromDate(tarih),
    };
  }

  factory KullaniciReferansi.fromMap(Map<String, dynamic> map) {
    DateTime parsedDate = DateTime.now();
    final rawDate = map['tarih'];
    if (rawDate is Timestamp) {
      parsedDate = rawDate.toDate();
    } else if (rawDate is String) {
      parsedDate = DateTime.tryParse(rawDate) ?? DateTime.now();
    }
    return KullaniciReferansi(
      id: (map['id'] ?? '').toString(),
      hedefUid: (map['hedefUid'] ?? '').toString(),
      hedefAd: (map['hedefAd'] ?? '').toString(),
      referansVerenUid: (map['referansVerenUid'] ?? '').toString(),
      referansVerenAd: (map['referansVerenAd'] ?? 'Şantiye Üyesi').toString(),
      referansVerenSirket: (map['referansVerenSirket'] ?? '').toString(),
      referansVerenUnvan: (map['referansVerenUnvan'] ?? '').toString(),
      referansVerenTelefon: (map['referansVerenTelefon'] ?? '').toString(),
      projeAdi: (map['projeAdi'] ?? '').toString(),
      yorum: (map['yorum'] ?? '').toString(),
      puan: ((map['puan'] ?? 5.0) as num).toDouble(),
      tarih: parsedDate,
    );
  }
}

/// AnaMenuEkrani içerisindeki kart tasarımlarının (_buildPanelGlassCard, _buildPanelGlassInset,
/// _buildPanelGlassIconBadge) birebir aynısını tüm ekranlarda kullanmak için ortak Liquid Glass bileşenleri.
class PanelGlassWidgets {
  static Widget buildCard({
    required BuildContext context,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(18),
    Color? borderAccent,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppTheme.cardGradient(isDark),
        ),
        border: Border.all(
          color: borderAccent ?? AppTheme.cardBorder(isDark),
        ),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.28 : 0.05),
            blurRadius: isDark ? 18 : 12,
            offset: const Offset(0, 8),
          ),
          BoxShadow(
            color: AppTheme.glow(context).withValues(alpha: isDark ? 0.04 : 0.08),
            blurRadius: isDark ? 12 : 18,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Padding(padding: padding, child: child),
    );
  }

  /// Pazar yeri ve form diyalogları için derin siyah buzlu cam (Frosted Glass with Blur)
  static Widget buildModalSheet({
    required BuildContext context,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(18),
    BorderRadius? borderRadius,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final r = borderRadius ?? BorderRadius.circular(24);

    return ClipRRect(
      borderRadius: r,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: isDark
                  ? [
                      const Color(0xFF0C0E14).withValues(alpha: 0.90),
                      const Color(0xFF040508).withValues(alpha: 0.95),
                    ]
                  : [
                      const Color(0xFFF8FAFC).withValues(alpha: 0.92),
                      const Color(0xFFE2E8F0).withValues(alpha: 0.96),
                    ],
            ),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.14)
                  : const Color(0xFFCBD5E1),
              width: 1.2,
            ),
            borderRadius: r,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.65 : 0.15),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: AppTheme.glow(context).withValues(alpha: isDark ? 0.06 : 0.08),
                blurRadius: 20,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          padding: padding,
          child: child,
        ),
      ),
    );
  }

  static Widget buildInset({
    required BuildContext context,
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(14),
    Color? borderColor,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: AppTheme.cardInsetGradient(isDark),
        ),
        border: Border.all(
          color: borderColor ?? AppTheme.cardInsetBorder(isDark),
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Padding(padding: padding, child: child),
    );
  }

  static Widget buildIconBadge({
    required BuildContext context,
    required IconData icon,
    Color? accentColor,
    bool compact = false,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final color = accentColor ?? AppTheme.contrastIcon(context, isDark: isDark);
    final size = compact ? 38.0 : 48.0;

    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: isDark ? 0.24 : 0.18),
            (isDark
                    ? color.withValues(alpha: 0.12)
                    : color.withValues(alpha: 0.08))
                .withValues(alpha: isDark ? 0.72 : 0.96),
          ],
        ),
        borderRadius: BorderRadius.circular(compact ? 12 : 14),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.28 : 0.22),
        ),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: isDark ? 0.18 : 0.10),
            blurRadius: compact ? 8 : 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: SahaAnimasyonluIkon(
        icon: icon,
        color: color,
        size: compact ? 18 : 24,
      ),
    );
  }
}


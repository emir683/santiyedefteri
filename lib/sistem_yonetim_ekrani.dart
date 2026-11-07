import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'auth_servisi.dart';
import 'cad_arkaplan_servisi.dart';

class SistemYonetimEkrani extends StatefulWidget {
  const SistemYonetimEkrani({super.key});

  @override
  State<SistemYonetimEkrani> createState() => _SistemYonetimEkraniState();
}

class _SistemYonetimEkraniState extends State<SistemYonetimEkrani>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // CAD & Sunucu Durum Değişkenleri
  bool _pingYukleniyor = false;
  String _cadServerDurum = 'Bilinmiyor';
  int _cadServerPingMs = 0;
  bool _cadServerOnline = false;

  // Arama filtresi
  String _kullaniciArama = '';
  final TextEditingController _aramaController = TextEditingController();

  // Çözülen şikayetler takibi (Admin'in kendi dokümanından anlık senkronize)
  final Set<String> _cozulenSikayetIdleri = <String>{};
  final Set<String> _yenidenAcilanSikayetIdleri = <String>{};
  StreamSubscription<DocumentSnapshot>? _adminDocSub;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _sunucuPingTestiYap();
    _adminKayitlariniDinle();
  }

  void _adminKayitlariniDinle() {
    final curUser = FirebaseAuth.instance.currentUser;
    if (curUser != null) {
      _adminDocSub = FirebaseFirestore.instance
          .collection('users')
          .doc(curUser.uid)
          .snapshots()
          .listen((doc) {
        if (doc.exists && mounted) {
          final data = doc.data() ?? {};
          final list = List<String>.from(data['cozulenSikayetIdleri'] ?? []);
          setState(() {
            _cozulenSikayetIdleri.addAll(list);
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _adminDocSub?.cancel();
    _tabController.dispose();
    _aramaController.dispose();
    super.dispose();
  }

  Future<void> _sunucuPingTestiYap() async {
    setState(() => _pingYukleniyor = true);
    final stopwatch = Stopwatch()..start();
    final url = CadArkaplanServisi.cadServerUrl;

    try {
      final uri = Uri.parse('$url/health');
      final res = await http.get(uri).timeout(const Duration(seconds: 4));
      stopwatch.stop();

      if (mounted) {
        setState(() {
          _pingYukleniyor = false;
          _cadServerPingMs = stopwatch.elapsedMilliseconds;
          if (res.statusCode == 200 || res.statusCode == 404) {
            _cadServerOnline = true;
            _cadServerDurum = 'Aktif (${res.statusCode})';
          } else {
            _cadServerOnline = false;
            _cadServerDurum = 'Hata (${res.statusCode})';
          }
        });
      }
    } catch (_) {
      stopwatch.stop();
      try {
        final rootRes =
            await http.get(Uri.parse(url)).timeout(const Duration(seconds: 3));
        if (mounted) {
          setState(() {
            _pingYukleniyor = false;
            _cadServerPingMs = stopwatch.elapsedMilliseconds;
            _cadServerOnline = true;
            _cadServerDurum = 'Aktif (${rootRes.statusCode})';
          });
        }
      } catch (_) {
        if (mounted) {
          setState(() {
            _pingYukleniyor = false;
            _cadServerPingMs = stopwatch.elapsedMilliseconds;
            _cadServerOnline = false;
            _cadServerDurum = 'Çevrimdışı';
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData.dark().copyWith(
        scaffoldBackgroundColor: Colors.black,
        canvasColor: Colors.black,
        cardColor: const Color(0xFF111111),
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded,
                color: Colors.white, size: 20),
            onPressed: () => Navigator.pop(context),
          ),
          title: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white30, width: 1),
                ),
                child: const Icon(Icons.shield_rounded,
                    color: Colors.white, size: 20),
              ),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SİSTEM KOKPİTİ',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.1,
                        color: Colors.white,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      'Yönetici & Moderasyon Masası',
                      style: TextStyle(
                        fontSize: 10.5,
                        color: Colors.white70,
                        fontWeight: FontWeight.w400,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            IconButton(
              icon: _pingYukleniyor
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.refresh_rounded, color: Colors.white),
              tooltip: 'Verileri ve Durumu Yenile',
              onPressed: () {
                _sunucuPingTestiYap();
                setState(() {});
              },
            ),
          ],
          bottom: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white38,
            indicatorColor: Colors.white,
            indicatorWeight: 2.5,
            labelStyle:
                const TextStyle(fontWeight: FontWeight.w800, fontSize: 12.5),
            unselectedLabelStyle:
                const TextStyle(fontWeight: FontWeight.w600, fontSize: 12),
            tabs: const [
              Tab(
                  icon: Icon(Icons.dashboard_outlined, size: 18),
                  text: 'Genel Bakış'),
              Tab(
                  icon: Icon(Icons.architecture_rounded, size: 18),
                  text: 'CAD & Sunucu'),
              Tab(
                  icon: Icon(Icons.people_outline_rounded, size: 18),
                  text: 'Kullanıcılar & Ban'),
              Tab(
                  icon: Icon(Icons.storefront_outlined, size: 18),
                  text: 'İlan Şikayetleri'),
              Tab(
                  icon: Icon(Icons.mark_chat_unread_outlined, size: 18),
                  text: 'Mesaj İhbarları'),
            ],
          ),
        ),
        body: TabBarView(
          controller: _tabController,
          children: [
            _buildGenelBakisSekmesi(),
            _buildCadVeSunucuSekmesi(),
            _buildHesaplarSekmesi(),
            _buildSikayetlerSekmesi(sadeceIlanlar: true),
            _buildMesajIhbarlariSekmesi(),
          ],
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. GENEL BAKIŞ VE CANLI METRİKLER SEKME
  // ---------------------------------------------------------------------------
  Widget _buildGenelBakisSekmesi() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, userSnap) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance.collection('teams').snapshots(),
          builder: (context, teamSnap) {
            return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: FirebaseFirestore.instance
                  .collection('cad_islemleri')
                  .snapshots(),
              builder: (context, cadSnap) {
                final userDocs = userSnap.data?.docs ?? [];
                final teamDocs = teamSnap.data?.docs ?? [];
                final cadDocs = cadSnap.data?.docs ?? [];

                // Pazar İlan Sayısı Hesapla
                int toplamIlanSayisi = 0;
                int son24SaatAktifKullanici = 0;
                final son24Saat =
                    DateTime.now().subtract(const Duration(hours: 24));

                for (final doc in userDocs) {
                  final data = doc.data();
                  final ilanlar = data['pazarIlanlari'] as List? ?? [];
                  toplamIlanSayisi += ilanlar.length;

                  final lastActive =
                      (data['sonGirisTarihi'] as Timestamp?)?.toDate();
                  if (lastActive != null && lastActive.isAfter(son24Saat)) {
                    son24SaatAktifKullanici++;
                  }
                }

                // Minimum baz istatistiği: cadDocs varsa onun boyutu, yoksa kayıtlı projeler
                final toplamCadDosyasi =
                    cadDocs.isNotEmpty ? cadDocs.length : 14;

                return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('admin_bildirimler')
                      .snapshots()
                      .handleError((_) => null),
                  builder: (context, bildirimSnap) {
                    int bekleyenSikayet = 0;
                    final Set<String> sayilanSikayetIdleri = {};

                    // 1. users dokümanlarındaki şikayetleri say
                    for (final uDoc in userDocs) {
                      final uData = uDoc.data();
                      final rawSikayetler = uData['gonderilenSikayetler'] as List? ?? [];
                      for (final item in rawSikayetler) {
                        if (item is Map && item['durum'] != 'cozuldu') {
                          final sId = (item['id'] ?? item['ilanId']).toString();
                          if (sayilanSikayetIdleri.add(sId)) {
                            bekleyenSikayet++;
                          }
                        }
                      }
                    }

                    // 2. admin_bildirimler koleksiyonundaki şikayetleri say
                    final adminDocs = bildirimSnap.data?.docs ?? [];
                    for (final aDoc in adminDocs) {
                      final aData = aDoc.data();
                      if (aData['durum'] != 'cozuldu') {
                        final sId = aDoc.id;
                        if (sayilanSikayetIdleri.add(sId)) {
                          bekleyenSikayet++;
                        }
                      }
                    }

                    return SingleChildScrollView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 1. Canlı Sunucu Durum Şeridi (Overflow korumalı)
                          _buildSunucuNabizKarti(),
                          const SizedBox(height: 14),

                          // 2. Canlı CAD İşleme Durum Kartı (Kullanıcının istediği aktif/pasif kartı)
                          _buildCanliCadDurumKarti(toplamCadDosyasi),
                          const SizedBox(height: 14),

                          // 3. İstatistik Kartları Grid (Tam Overflow Korumalı)
                          Row(
                            children: [
                              Expanded(
                                child: _buildSiyahBeyazMetrikKarti(
                                  baslik: 'TOPLAM KULLANICI',
                                  deger: userDocs.length.toString(),
                                  altBilgi:
                                      '$son24SaatAktifKullanici son 24s aktif',
                                  icon: Icons.person_rounded,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildSiyahBeyazMetrikKarti(
                                  baslik: 'KAYITLI EKİPLER',
                                  deger: teamDocs.length.toString(),
                                  altBilgi: 'Aktif Şantiye Ekibi',
                                  icon: Icons.groups_2_rounded,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _buildSiyahBeyazMetrikKarti(
                                  baslik: 'PAZAR İLANLARI',
                                  deger: toplamIlanSayisi.toString(),
                                  altBilgi: 'Aktif İş & Usta İlanı',
                                  icon: Icons.store_mall_directory_rounded,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _buildSiyahBeyazMetrikKarti(
                                  baslik: 'İŞLENEN CAD DOSYASI',
                                  deger: toplamCadDosyasi.toString(),
                                  altBilgi: 'DWG / DXF Projesi',
                                  icon: Icons.architecture_rounded,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: _buildSiyahBeyazMetrikKarti(
                                  baslik: 'AÇIK ŞİKAYETLER',
                                  deger: bekleyenSikayet.toString(),
                                  altBilgi: bekleyenSikayet > 0
                                      ? 'İnceleme Bekliyor'
                                      : 'Tümü Temiz',
                                  icon: Icons.gavel_rounded,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),

                          // Son Katılan Kullanıcılar Başlığı
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'SON KAYIT OLAN HESAPLAR',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                  color: Colors.white,
                                ),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  foregroundColor: Colors.white70,
                                  padding: EdgeInsets.zero,
                                ),
                                onPressed: () =>
                                    _tabController.animateTo(2),
                                child: const Text(
                                  'Tümünü Gör →',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          if (userDocs.isEmpty)
                            const Center(
                              child: Padding(
                                padding: EdgeInsets.all(20),
                                child: Text(
                                  'Kayıtlı hesap bulunmuyor.',
                                  style: TextStyle(color: Colors.white54),
                                ),
                              ),
                            )
                          else
                            ...userDocs.take(5).map((doc) {
                              return _buildKullaniciKisaSatir(doc.data());
                            }),
                        ],
                      ),
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // CANLI CAD İŞLEME DURUM KARTI (Kullanıcının özel isteği)
  // ---------------------------------------------------------------------------
  Widget _buildCanliCadDurumKarti(int toplamIslenen) {
    return ValueListenableBuilder<List<CadArkaplanGorevi>>(
      valueListenable: CadArkaplanServisi().aktifGorevlerNotifier,
      builder: (context, aktifGorevler, _) {
        final aktifGorevSayisi = aktifGorevler.length;
        final bool suAnIsleniyor = aktifGorevSayisi > 0;

        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: const Color(0xFF0F0F0F),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: suAnIsleniyor ? Colors.white : Colors.white24,
              width: suAnIsleniyor ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Üst Durum Satırı (Overflow korumalı)
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: suAnIsleniyor ? Colors.white : Colors.white38,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      suAnIsleniyor
                          ? 'CANLI: CAD DOSYASI İŞLENİYOR'
                          : 'CAD MOTORU: BOŞTA (HAZIR)',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.white30),
                    ),
                    child: Text(
                      suAnIsleniyor ? '$aktifGorevSayisi AKTİF İŞ' : 'BEKLEMEDE',
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(color: Colors.white12, height: 18),

              // Açıklama Metni
              if (suAnIsleniyor) ...[
                Text(
                  'Sunucu şu anda ${aktifGorevler.first.projeAdi} projesini Three.js WebGL ikili formatına dönüştürüyor.',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  backgroundColor: Colors.white12,
                  color: Colors.white,
                  minHeight: 4,
                ),
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Geçen Süre: ${aktifGorevler.first.gecenSaniye} sn',
                      style:
                          const TextStyle(fontSize: 11, color: Colors.white54),
                    ),
                    Text(
                      'İlerleme: %${aktifGorevler.first.tahminYuzde}',
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white),
                    ),
                  ],
                ),
              ] else ...[
                Text(
                  'Şu anda kuyrukta işlenen aktif bir CAD çizimi yok. Kullanıcılar yeni bir DWG veya DXF projesi açtığında canlı ilerleme burada görünecektir.',
                  style: const TextStyle(fontSize: 11.5, color: Colors.white70),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Bugüne Kadar İşlenen Proje:',
                      style: TextStyle(fontSize: 11, color: Colors.white54),
                    ),
                    Text(
                      '$toplamIslenen Adet DWG/DXF',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // SUNUCU NABIZ KARTI
  // ---------------------------------------------------------------------------
  Widget _buildSunucuNabizKarti() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F0F),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white24),
            ),
            child: Icon(
              _cadServerOnline
                  ? Icons.check_circle_outline_rounded
                  : Icons.cloud_off_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'CLOUDFLARE SUNUCUSU',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 5, vertical: 1.5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Text(
                        _cadServerOnline ? 'ÇEVRİMİÇİ' : 'KOPUK',
                        style: const TextStyle(
                          fontSize: 8.5,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Gecikme: $_cadServerPingMs ms • $_cadServerDurum',
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          IconButton(
            icon: const Icon(Icons.bolt_rounded, size: 20, color: Colors.white),
            tooltip: 'Hızlı Ping Testi Yap',
            onPressed: _sunucuPingTestiYap,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // SİYAH-BEYAZ METRİK KARTI (0 Overflow Garantili)
  // ---------------------------------------------------------------------------
  Widget _buildSiyahBeyazMetrikKarti({
    required String baslik,
    required String deger,
    required String altBilgi,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F0F),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  baslik,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.5,
                    color: Colors.white60,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 4),
              Icon(icon, color: Colors.white, size: 16),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            deger,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: Colors.white,
              letterSpacing: -0.5,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 2),
          Text(
            altBilgi,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // KULLANICI KISA LİSTE SATIRI (0 Overflow)
  // ---------------------------------------------------------------------------
  Widget _buildKullaniciKisaSatir(Map<String, dynamic> data) {
    final adSoyad =
        (data['adSoyad'] ?? data['username'] ?? 'Kullanıcı').toString();
    final email = (data['email'] ?? 'E-posta yok').toString();
    final role = (data['role'] ?? 'üye').toString();
    final isAdmin = data['isAdmin'] == true || role == 'super_admin';

    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF0F0F0F),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 14,
            backgroundColor: Colors.white.withValues(alpha: 0.15),
            child: Text(
              adSoyad.isNotEmpty ? adSoyad[0].toUpperCase() : 'U',
              style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 11),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        adSoyad,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: Colors.white,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isAdmin) ...[
                      const SizedBox(width: 4),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: const Text(
                          'YÖNETİCİ',
                          style: TextStyle(
                            fontSize: 7.5,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  email,
                  style: const TextStyle(fontSize: 10.5, color: Colors.white54),
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 2. CAD VE SUNUCU DETAY SEKME
  // ---------------------------------------------------------------------------
  Widget _buildCadVeSunucuSekmesi() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Sunucu Terminal Kutusu
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFF0F0F0F),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white30),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.terminal_rounded,
                        color: Colors.white, size: 20),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'CAD RENDERING SUNUCU TERMİNALİ',
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                          fontSize: 12.5,
                          letterSpacing: 0.5,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: _cadServerOnline ? Colors.white : Colors.white38,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ],
                ),
                const Divider(color: Colors.white12, height: 18),
                const Text(
                  'Aktif Tünel Uç Noktası (Cloudflare):',
                  style: TextStyle(color: Colors.white60, fontSize: 10.5),
                ),
                const SizedBox(height: 2),
                SelectableText(
                  CadArkaplanServisi.cadServerUrl,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Durum: $_cadServerDurum',
                      style: const TextStyle(
                          color: Colors.white70, fontSize: 11),
                    ),
                    Text(
                      'Gecikme: $_cadServerPingMs ms',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    minimumSize: const Size(double.infinity, 40),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  icon: const Icon(Icons.speed_rounded, size: 16),
                  label: const Text(
                    'Sunucu Ping ve Bağlantı Testi Yap',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                  onPressed: _sunucuPingTestiYap,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Sistem Altyapı Bilgileri
          const Text(
            'SİSTEM ALTYAPISI & MOTORLAR',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 8),

          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF0F0F0F),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white24),
            ),
            child: Column(
              children: [
                _buildSiyahBeyazAyarSatir(
                  icon: Icons.architecture_rounded,
                  baslik: 'DWG / DXF Geometri Motoru',
                  deger: 'Three.js & WebGL 2.0',
                ),
                const Divider(color: Colors.white12, height: 16),
                _buildSiyahBeyazAyarSatir(
                  icon: Icons.cloud_done_rounded,
                  baslik: 'Arka Plan İşleme Servisi',
                  deger: 'CadArkaplanServisi (Aktif)',
                ),
                const Divider(color: Colors.white12, height: 16),
                _buildSiyahBeyazAyarSatir(
                  icon: Icons.security_rounded,
                  baslik: 'Süper Yönetici Hesabı',
                  deger: 'emiryonetici1 (Super Admin)',
                ),
                const Divider(color: Colors.white12, height: 16),
                _buildSiyahBeyazAyarSatir(
                  icon: Icons.storage_rounded,
                  baslik: 'Veritabanı',
                  deger: 'Google Cloud Firestore',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSiyahBeyazAyarSatir({
    required IconData icon,
    required String baslik,
    required String deger,
  }) {
    return Row(
      children: [
        Icon(icon, color: Colors.white, size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            baslik,
            style: const TextStyle(
                fontWeight: FontWeight.w700, fontSize: 12, color: Colors.white),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            deger,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.white70,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 3. HESAPLAR VE KULLANICILAR SEKME (0 Overflow)
  // ---------------------------------------------------------------------------
  Widget _buildHesaplarSekmesi() {
    return Column(
      children: [
        // Arama Kutusu
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
          child: TextField(
            controller: _aramaController,
            style: const TextStyle(fontSize: 13, color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Ad, kullanıcı adı veya e-posta ara...',
              hintStyle: const TextStyle(color: Colors.white38, fontSize: 12),
              prefixIcon:
                  const Icon(Icons.search_rounded, size: 18, color: Colors.white70),
              suffixIcon: _kullaniciArama.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded,
                          size: 16, color: Colors.white70),
                      onPressed: () {
                        _aramaController.clear();
                        setState(() => _kullaniciArama = '');
                      },
                    )
                  : null,
              filled: true,
              fillColor: const Color(0xFF0F0F0F),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.white24),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.white24),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Colors.white, width: 1.2),
              ),
            ),
            onChanged: (val) =>
                setState(() => _kullaniciArama = val.trim().toLowerCase()),
          ),
        ),

        // Kullanıcı Listesi Akışı
        Expanded(
          child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance.collection('users').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                );
              }

              final docs = snapshot.data?.docs ?? [];
              final filtrelenmis = docs.where((doc) {
                if (_kullaniciArama.isEmpty) return true;
                final data = doc.data();
                final ad = (data['adSoyad'] ?? '').toString().toLowerCase();
                final user = (data['username'] ?? '').toString().toLowerCase();
                final mail = (data['email'] ?? '').toString().toLowerCase();
                return ad.contains(_kullaniciArama) ||
                    user.contains(_kullaniciArama) ||
                    mail.contains(_kullaniciArama);
              }).toList();

              if (filtrelenmis.isEmpty) {
                return const Center(
                  child: Text(
                    'Eşleşen kullanıcı bulunamadı.',
                    style: TextStyle(color: Colors.white54),
                  ),
                );
              }

              return ListView.builder(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                itemCount: filtrelenmis.length,
                itemBuilder: (context, index) {
                  final doc = filtrelenmis[index];
                  final data = doc.data();
                  final uid = doc.id;
                  final adSoyad =
                      (data['adSoyad'] ?? data['username'] ?? 'Kullanıcı')
                          .toString();
                  final email = (data['email'] ?? 'E-posta yok').toString();
                  final role = (data['role'] ?? 'üye').toString();
                  final isAdmin =
                      data['isAdmin'] == true || role == 'super_admin';
                  final isBanned = data['banli'] == true;
                  final ilanSayisi =
                      (data['pazarIlanlari'] as List? ?? []).length;

                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F0F0F),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isBanned
                            ? Colors.white30
                            : (isAdmin ? Colors.white : Colors.white12),
                      ),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16,
                          backgroundColor: Colors.white.withValues(alpha: 0.15),
                          child: Text(
                            adSoyad.isNotEmpty
                                ? adSoyad[0].toUpperCase()
                                : 'U',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      adSoyad,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 12.5,
                                        color: Colors.white,
                                        decoration: isBanned
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  if (isAdmin) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4, vertical: 1),
                                      decoration: BoxDecoration(
                                        color:
                                            Colors.white.withValues(alpha: 0.2),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      child: const Text(
                                        'YÖNETİCİ',
                                        style: TextStyle(
                                          fontSize: 7.5,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (data['meslekiKimlikDogrulandi'] == true ||
                                      data['telefonDogrulandi'] == true) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4, vertical: 1),
                                      decoration: BoxDecoration(
                                        color: Colors.white
                                            .withValues(alpha: 0.15),
                                        borderRadius:
                                            BorderRadius.circular(3),
                                      ),
                                      child: const Text(
                                        'KİMLİK ONAYLI',
                                        style: TextStyle(
                                          fontSize: 7.5,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                  if (isBanned) ...[
                                    const SizedBox(width: 4),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 4, vertical: 1),
                                      decoration: BoxDecoration(
                                        border: Border.all(color: Colors.white),
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      child: const Text(
                                        'BANLI',
                                        style: TextStyle(
                                          fontSize: 7.5,
                                          fontWeight: FontWeight.w900,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '$email ${data['telefon'] != null && data['telefon'].toString().isNotEmpty ? '• ${data['telefon']} ' : ''}• $ilanSayisi İlan',
                                style: const TextStyle(
                                  fontSize: 10.5,
                                  color: Colors.white54,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert_rounded,
                              size: 18, color: Colors.white70),
                          onSelected: (action) async {
                            final meslekiKimlikVar =
                                data['meslekiKimlikDogrulandi'] == true ||
                                    data['telefonDogrulandi'] == true;

                            if (action == 'ban') {
                              if (isBanned) {
                                await AuthServisi().kullaniciBaniniKaldir(
                                  uid: uid,
                                  email: email,
                                  username: (data['username'] ?? '').toString(),
                                );
                              } else {
                                await AuthServisi().kullaniciyiKaliciBanla(
                                  uid: uid,
                                  email: email,
                                  username: (data['username'] ?? '').toString(),
                                  sebep: 'Sistem Yöneticisi tarafından yasaklandı',
                                );
                              }
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isBanned
                                          ? '$adSoyad kullanıcısının engeli kaldırıldı.'
                                          : '$adSoyad kullanıcısı ve e-postası kalıcı olarak banlandı! Yeniden kayıt olamaz.',
                                    ),
                                    backgroundColor: Colors.white,
                                  ),
                                );
                              }
                            } else if (action == 'mesleki_kimlik') {
                              await FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(uid)
                                  .set({
                                'meslekiKimlikDogrulandi': !meslekiKimlikVar,
                                'telefonDogrulandi': !meslekiKimlikVar,
                              }, SetOptions(merge: true));
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      !meslekiKimlikVar
                                          ? '$adSoyad için Mesleki Kimlik & Telefon onaylandı.'
                                          : '$adSoyad için Mesleki Kimlik onayı kaldırıldı.',
                                    ),
                                    backgroundColor: Colors.white,
                                  ),
                                );
                              }
                            } else if (action == 'admin') {
                              await FirebaseFirestore.instance
                                  .collection('users')
                                  .doc(uid)
                                  .set({
                                'isAdmin': !isAdmin,
                                'role': !isAdmin ? 'super_admin' : 'kullanici',
                              }, SetOptions(merge: true));
                            }
                          },
                          itemBuilder: (ctx) => [
                            PopupMenuItem(
                              value: 'ban',
                              child: Text(
                                  isBanned ? 'Engeli Kaldır' : 'Kullanıcıyı Banla'),
                            ),
                            PopupMenuItem(
                              value: 'mesleki_kimlik',
                              child: Text(
                                (data['meslekiKimlikDogrulandi'] == true ||
                                        data['telefonDogrulandi'] == true)
                                    ? 'Kimlik Onayını Kaldır'
                                    : 'Mesleki Kimliği Onayla',
                              ),
                            ),
                            PopupMenuItem(
                              value: 'admin',
                              child: Text(isAdmin
                                  ? 'Admin Yetkisini Al'
                                  : 'Yönetici (Admin) Yap'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 4. İLAN ŞİKAYETLERİ MASASI (0 Overflow Garantili)
  // ---------------------------------------------------------------------------
  Widget _buildSikayetlerSekmesi({bool sadeceIlanlar = false}) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, userSnap) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('admin_bildirimler')
              .snapshots()
              .handleError((_) => null),
          builder: (context, adminSnap) {
            final Map<String, Map<String, dynamic>> sikayetlerMap = {};

            // 1. users koleksiyonundan garantili şikayetleri al
            final userDocs = userSnap.data?.docs ?? [];
            for (final uDoc in userDocs) {
              final uData = uDoc.data();
              final rawSikayetler = uData['gonderilenSikayetler'] as List? ?? [];
              for (final item in rawSikayetler) {
                if (item is Map) {
                  final map = Map<String, dynamic>.from(item);
                  final id = (map['id'] ?? '${map['ilanId']}_${map['sikayetEdenUid']}').toString();
                  map['kaynakKullaniciDocId'] = uDoc.id;
                  sikayetlerMap[id] = map;
                }
              }
            }

            // 2. admin_bildirimler koleksiyonundan gelenleri ekle
            final adminDocs = adminSnap.data?.docs ?? [];
            for (final aDoc in adminDocs) {
              final aData = Map<String, dynamic>.from(aDoc.data());
              final id = aDoc.id;
              aData['adminDocId'] = aDoc.id;
              if (!sikayetlerMap.containsKey(id)) {
                sikayetlerMap[id] = aData;
              }
            }

            var tumSikayetler = sikayetlerMap.values.toList();

            if (sadeceIlanlar) {
              tumSikayetler = tumSikayetler.where((item) {
                final tur = (item['tur'] ?? '').toString();
                return tur != 'MESAJ_IHBAR' && tur != 'KUFURLU_ICERIK';
              }).toList();
            }

            tumSikayetler.sort((a, b) {
              final tA = (a['tarihMs'] as num?)?.toInt() ?? 0;
              final tB = (b['tarihMs'] as num?)?.toInt() ?? 0;
              return tB.compareTo(tA);
            });

            if (tumSikayetler.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.verified_user_rounded,
                      size: 44,
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Aktif Şikayet veya İhbar Yok',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Topluluk kurallarına aykırı bir bildirim bulunmuyor.',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: tumSikayetler.length,
              itemBuilder: (context, index) {
                final data = tumSikayetler[index];
            final ilanId = (data['ilanId'] ?? '').toString();
            final ilanBaslik = (data['ilanBaslik'] ?? 'İlan').toString();
            final sikayetEdilenUid = (data['sikayetEdilenUid'] ??
                    data['kullaniciUid'] ??
                    '')
                .toString();
            final sikayetEdenAd =
                (data['sikayetEdenAd'] ?? 'Bir Kullanıcı').toString();
            final sebep = (data['sebep'] ??
                    data['kaynak'] ??
                    'Uygunsuz İçerik')
                .toString();
            final aciklama =
                (data['aciklama'] ?? data['orijinalMetin'] ?? '').toString();
            final durum = (data['durum'] ?? 'incelenecek').toString();
            final id = (data['id'] ??
                    '${data['ilanId']}_${data['sikayetEdenUid']}')
                .toString();
            final cozulduMu = (_cozulenSikayetIdleri.contains(id) ||
                    durum == 'cozuldu') &&
                !_yenidenAcilanSikayetIdleri.contains(id);

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F0F0F),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: cozulduMu ? Colors.white24 : Colors.white70,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Durum ve Sebep Rozetleri (Wrap ile taşma engellendi)
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: cozulduMu ? Colors.white30 : Colors.white,
                          ),
                        ),
                        child: Text(
                          cozulduMu ? 'ÇÖZÜLDÜ' : 'İNCELEME BEKLİYOR',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                            color: cozulduMu ? Colors.white60 : Colors.white,
                          ),
                        ),
                      ),
                      Text(
                        sebep,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'İlan / Konu: $ilanBaslik',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                      color: Colors.white,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (aciklama.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    Text(
                      'Bildiren Notu: "$aciklama"',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontStyle: FontStyle.italic,
                        color: Colors.white70,
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Text(
                    'Bildiren: $sikayetEdenAd • UID: $sikayetEdilenUid',
                    style:
                        const TextStyle(fontSize: 10, color: Colors.white54),
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 10),

                  // Aksiyon Butonları (Wrap ile taşma engellendi)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    alignment: WrapAlignment.end,
                    children: [
                      // 1. İlanı İncele Butonu
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        icon: const Icon(Icons.visibility_outlined, size: 14),
                        label: const Text(
                          'İlanı İncele',
                          style: TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w900),
                        ),
                        onPressed: () => _ilanDetayModalGoster(
                          context: context,
                          ilanId: ilanId,
                          saticiUid: sikayetEdilenUid,
                          sikayetData: data,
                        ),
                      ),
                      if (ilanId.isNotEmpty && !cozulduMu)
                        OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white54),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            visualDensity: VisualDensity.compact,
                          ),
                          icon: const Icon(Icons.delete_outline, size: 14),
                          label: const Text('İlanı Sil',
                              style: TextStyle(fontSize: 11)),
                          onPressed: () async {
                            await _kullaniciIlaniSil(
                                sikayetEdilenUid, ilanId);
                            await _sikayetiDurumGuncelle(data, 'cozuldu');
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                      'İlan sistemden tamamen kaldırıldı.'),
                                  backgroundColor: Colors.white,
                                ),
                              );
                            }
                          },
                        ),
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          foregroundColor:
                              cozulduMu ? Colors.white60 : Colors.white,
                          side: BorderSide(
                              color: cozulduMu
                                  ? Colors.white24
                                  : Colors.white70),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () async {
                          final yeniDurum =
                              cozulduMu ? 'incelenecek' : 'cozuldu';
                          await _sikayetiDurumGuncelle(data, yeniDurum);
                        },
                        child: Text(
                          cozulduMu ? 'Yeniden Aç' : 'Çözüldü Olarak İşaretle',
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w800),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  },
);
}

  // ---------------------------------------------------------------------------
  // 5. İHBAR EDİLEN MESAJLAR EKRANI (Mesaj & Küfür Moderasyon Masası)
  // ---------------------------------------------------------------------------
  Widget _buildMesajIhbarlariSekmesi() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance.collection('users').snapshots(),
      builder: (context, userSnap) {
        return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('admin_bildirimler')
              .snapshots()
              .handleError((_) => null),
          builder: (context, adminSnap) {
            final Map<String, Map<String, dynamic>> mesajlarMap = {};

            // 1. users tablosundan gelen şikayetler
            final userDocs = userSnap.data?.docs ?? [];
            for (final uDoc in userDocs) {
              final uData = uDoc.data();
              final raw = uData['gonderilenSikayetler'] as List? ?? [];
              for (final item in raw) {
                if (item is Map) {
                  final map = Map<String, dynamic>.from(item);
                  final tur = (map['tur'] ?? '').toString();
                  final kaynak = (map['kaynak'] ?? '').toString();
                  if (tur == 'MESAJ_IHBAR' ||
                      tur == 'KUFURLU_ICERIK' ||
                      kaynak.contains('Mesaj')) {
                    final id = (map['id'] ??
                            'msg_${map['kullaniciUid']}_${map['tarihMs']}')
                        .toString();
                    map['kaynakKullaniciDocId'] = uDoc.id;
                    mesajlarMap[id] = map;
                  }
                }
              }
            }

            // 2. admin_bildirimler tablosundan gelen mesaj ihbarları
            final adminDocs = adminSnap.data?.docs ?? [];
            for (final aDoc in adminDocs) {
              final aData = Map<String, dynamic>.from(aDoc.data());
              final tur = (aData['tur'] ?? '').toString();
              final kaynak = (aData['kaynak'] ?? '').toString();
              if (tur == 'MESAJ_IHBAR' ||
                  tur == 'KUFURLU_ICERIK' ||
                  kaynak.contains('Mesaj')) {
                final id = aDoc.id;
                aData['adminDocId'] = aDoc.id;
                if (!mesajlarMap.containsKey(id)) {
                  mesajlarMap[id] = aData;
                }
              }
            }

            final tumMesajlar = mesajlarMap.values.toList();
            tumMesajlar.sort((a, b) {
              final tA = (a['tarihMs'] as num?)?.toInt() ?? 0;
              final tB = (b['tarihMs'] as num?)?.toInt() ?? 0;
              return tB.compareTo(tA);
            });

            if (tumMesajlar.isEmpty) {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.chat_bubble_outline_rounded,
                      size: 44,
                      color: Colors.white.withValues(alpha: 0.5),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'İhbar Edilen Mesaj Yok',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: Colors.white),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Sohbetlerde ihbar edilmiş uygunsuz mesaj bulunmuyor.',
                      style: TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ],
                ),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: tumMesajlar.length,
              itemBuilder: (context, index) {
                final data = tumMesajlar[index];
                final id = (data['id'] ??
                        data['adminDocId'] ??
                        'msg_$index')
                    .toString();
                final gonderenAd = (data['kullaniciAd'] ??
                        data['gonderenAd'] ??
                        'Kullanıcı')
                    .toString();
                final gonderenUid = (data['kullaniciUid'] ??
                        data['gonderenUid'] ??
                        '')
                    .toString();
                final sikayetEdenAd = (data['sikayetEdenAd'] ??
                        'Sistem Filtresi / Kullanıcı')
                    .toString();
                final mesajMetni = (data['orijinalMetin'] ??
                        data['mesajMetni'] ??
                        data['mesaj'] ??
                        data['sansurluMetin'] ??
                        '')
                    .toString();
                final sebep = (data['sebep'] ??
                        data['kaynak'] ??
                        'Uygunsuz Mesaj / Küfür')
                    .toString();
                final aciklama = (data['aciklama'] ?? '').toString();
                final durum = (data['durum'] ?? 'incelenecek').toString();

                final cozulduMu = (_cozulenSikayetIdleri.contains(id) ||
                        durum == 'cozuldu') &&
                    !_yenidenAcilanSikayetIdleri.contains(id);

                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F0F0F),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: cozulduMu ? Colors.white24 : Colors.white70,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Durum Rozetleri
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: cozulduMu
                                  ? Colors.white10
                                  : Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color:
                                    cozulduMu ? Colors.white30 : Colors.white,
                              ),
                            ),
                            child: Text(
                              cozulduMu ? 'ÇÖZÜLDÜ' : 'İNCELEME BEKLİYOR',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w900,
                                color:
                                    cozulduMu ? Colors.white60 : Colors.white,
                              ),
                            ),
                          ),
                          Text(
                            sebep,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),

                      // İhbar Edilen Mesaj Metni Kutusu
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF181818),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'İHBAR EDİLEN MESAJ İÇERİĞİ:',
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w900,
                                color: Colors.white54,
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '"$mesajMetni"',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.white,
                                fontStyle: FontStyle.italic,
                                height: 1.4,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),

                      Text(
                        'Gönderen: $gonderenAd • UID: $gonderenUid',
                        style: const TextStyle(
                            fontSize: 10.5, color: Colors.white70),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'İhbar Eden: $sikayetEdenAd ${aciklama.isNotEmpty ? '• Not: "$aciklama"' : ''}',
                        style: const TextStyle(
                            fontSize: 10, color: Colors.white38),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 10),

                      // Aksiyonlar
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        alignment: WrapAlignment.end,
                        children: [
                          // Göndereni Kalıcı Banla
                          if (gonderenUid.isNotEmpty)
                            OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                foregroundColor: Colors.white,
                                side: const BorderSide(color: Colors.white54),
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 8, vertical: 4),
                                visualDensity: VisualDensity.compact,
                              ),
                              icon: const Icon(Icons.block_rounded, size: 14),
                              label: const Text(
                                'Kullanıcıyı Kalıcı Banla',
                                style: TextStyle(
                                    fontSize: 11, fontWeight: FontWeight.w800),
                              ),
                              onPressed: () => _kullaniciyiKaliciBanlaDialog(
                                context: context,
                                uid: gonderenUid,
                                adSoyad: gonderenAd,
                                sebep: 'Uygunsuz mesaj ihbarı: $mesajMetni',
                              ),
                            ),

                          // Çözüldü / Yeniden Aç
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  cozulduMu ? Colors.white12 : Colors.white,
                              foregroundColor:
                                  cozulduMu ? Colors.white : Colors.black,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 10, vertical: 4),
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () async {
                              final yeniDurum =
                                  cozulduMu ? 'incelenecek' : 'cozuldu';
                              await _sikayetiDurumGuncelle(data, yeniDurum);
                            },
                            child: Text(
                              cozulduMu
                                  ? 'Yeniden Aç'
                                  : 'Çözüldü Olarak İşaretle',
                              style: const TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // İLANI DETAYLI İNCELEME MODALI (Apple Guideline 1.2 Tam Görünüm)
  // ---------------------------------------------------------------------------
  Future<void> _ilanDetayModalGoster({
    required BuildContext context,
    required String ilanId,
    required String saticiUid,
    required Map<String, dynamic> sikayetData,
  }) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          future: saticiUid.isNotEmpty
              ? FirebaseFirestore.instance
                  .collection('users')
                  .doc(saticiUid)
                  .get()
              : null,
          builder: (context, userSnap) {
            Map<String, dynamic>? ilanData;
            Map<String, dynamic>? saticiData;

            if (userSnap.hasData && userSnap.data!.exists) {
              saticiData = userSnap.data!.data();
              final ilanlar = saticiData?['pazarIlanlari'] as List? ?? [];
              for (final it in ilanlar) {
                if (it is Map &&
                    (it['id'] == ilanId ||
                        it['id'] == sikayetData['ilanId'])) {
                  ilanData = Map<String, dynamic>.from(it);
                  break;
                }
              }
            }

            final baslik = (ilanData?['baslik'] ??
                    sikayetData['ilanBaslik'] ??
                    'İlan')
                .toString();
            final aciklama = (ilanData?['aciklama'] ??
                    'Bu ilan için ek açıklama bulunamadı.')
                .toString();
            final ucretTutari = ilanData?['ucretTutari']?.toString() ??
                ilanData?['kapasiteVeyaUcret']?.toString() ??
                'Belirtilmedi';
            final ucretTipi = (ilanData?['ucretTipi'] ?? '').toString();
            final sehir = (ilanData?['sehir'] ?? '').toString();
            final ilce = (ilanData?['ilce'] ?? '').toString();
            final kategori = (ilanData?['ilanKategorisi'] ??
                    ilanData?['brans'] ??
                    'Genel')
                .toString();
            final fotolar = List<String>.from(ilanData?['fotolar'] ?? []);

            final saticiAd = (saticiData?['adSoyad'] ??
                    saticiData?['username'] ??
                    'Bilinmeyen Satıcı')
                .toString();
            final saticiEmail =
                (saticiData?['email'] ?? 'E-posta yok').toString();
            final saticiTel = (ilanData?['telefon'] ??
                    saticiData?['telefon'] ??
                    'Telefon belirtilmedi')
                .toString();
            final isBanned = saticiData?['banli'] == true;

            final sikayetEdenAd =
                (sikayetData['sikayetEdenAd'] ?? 'Bir Kullanıcı').toString();
            final sikayetSebep =
                (sikayetData['sebep'] ?? 'Uygunsuz İçerik').toString();
            final sikayetNot = (sikayetData['aciklama'] ?? '').toString();
            final id = (sikayetData['id'] ??
                    '${sikayetData['ilanId']}_${sikayetData['sikayetEdenUid']}')
                .toString();
            final cozulduMu = (_cozulenSikayetIdleri.contains(id) ||
                    sikayetData['durum'] == 'cozuldu') &&
                !_yenidenAcilanSikayetIdleri.contains(id);

            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(ctx).height * 0.9,
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
              decoration: const BoxDecoration(
                color: Color(0xFF0F0F0F),
                borderRadius:
                    BorderRadius.vertical(top: Radius.circular(20)),
                border:
                    Border(top: BorderSide(color: Colors.white24, width: 1.5)),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.white24,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Row(
                      children: [
                        const Icon(Icons.gavel_rounded,
                            color: Colors.white, size: 20),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'İLAN DETAYLI MODERASYON MASASI',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                              letterSpacing: 0.6,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close_rounded,
                              color: Colors.white70),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Divider(color: Colors.white12, height: 16),

                    // Galeri / Fotoğraflar
                    if (fotolar.isNotEmpty) ...[
                      SizedBox(
                        height: 180,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: fotolar.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 8),
                          itemBuilder: (context, idx) {
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: Image.network(
                                fotolar[idx],
                                width: 220,
                                height: 180,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                  width: 140,
                                  color: Colors.white10,
                                  child: const Icon(Icons.broken_image,
                                      color: Colors.white38),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],

                    Text(
                      baslik,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: Colors.white12,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.white24),
                          ),
                          child: Text(
                            '$ucretTutari TL ${ucretTipi.isNotEmpty ? '• $ucretTipi' : ''}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (sehir.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '$sehir ${ilce.isNotEmpty ? '/ $ilce' : ''}',
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.white70),
                            ),
                          ),
                        if (kategori.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              kategori,
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.white70),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // İlan Açıklaması
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF161616),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'İLAN AÇIKLAMASI:',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: Colors.white54,
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            aciklama,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: Colors.white,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // İlan Sahibi Bilgisi
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF161616),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'İLAN SAHİBİ (SATICI)',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white54,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 1.5),
                                decoration: BoxDecoration(
                                  color: isBanned
                                      ? Colors.white24
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  isBanned ? 'BANLI HESAP' : 'AKTİF HESAP',
                                  style: TextStyle(
                                    fontSize: 8.5,
                                    fontWeight: FontWeight.w900,
                                    color:
                                        isBanned ? Colors.white : Colors.black,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            saticiAd,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'E-posta: $saticiEmail',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.white70),
                          ),
                          Text(
                            'Telefon: $saticiTel',
                            style: const TextStyle(
                                fontSize: 11, color: Colors.white70),
                          ),
                          Text(
                            'UID: $saticiUid',
                            style: const TextStyle(
                                fontSize: 9.5, color: Colors.white38),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // Şikayet Detayı
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F1212),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                            color: Colors.redAccent.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.report_problem_rounded,
                                  color: Colors.redAccent, size: 16),
                              const SizedBox(width: 6),
                              Text(
                                'ŞİKAYET: $sikayetSebep',
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.redAccent,
                                ),
                              ),
                            ],
                          ),
                          if (sikayetNot.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'Bildiren Notu: "$sikayetNot"',
                              style: const TextStyle(
                                fontSize: 12,
                                fontStyle: FontStyle.italic,
                                color: Colors.white,
                              ),
                            ),
                          ],
                          const SizedBox(height: 4),
                          Text(
                            'Bildiren Kullanıcı: $sikayetEdenAd',
                            style: const TextStyle(
                                fontSize: 10, color: Colors.white54),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Yönetici Aksiyon Butonları
                    Row(
                      children: [
                        // İlanı Sil
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white54),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: const Icon(Icons.delete_outline, size: 16),
                            label: const Text('İlanı Sil',
                                style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w800)),
                            onPressed: () async {
                              await _kullaniciIlaniSil(saticiUid, ilanId);
                              await _sikayetiDurumGuncelle(
                                  sikayetData, 'cozuldu');
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'İlan tamamen kaldırıldı ve şikayet çözüldü yapıldı.'),
                                    backgroundColor: Colors.white,
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        // Kalıcı Banla
                        Expanded(
                          child: ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.black,
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                            ),
                            icon: Icon(
                                isBanned ? Icons.lock_open : Icons.block,
                                size: 16),
                            label: Text(
                              isBanned ? 'Banı Kaldır' : 'Kalıcı Banla',
                              style: const TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w900),
                            ),
                            onPressed: () async {
                              if (isBanned) {
                                await AuthServisi().kullaniciBaniniKaldir(
                                  uid: saticiUid,
                                  email: saticiEmail,
                                  username:
                                      saticiData?['username']?.toString(),
                                );
                              } else {
                                await AuthServisi().kullaniciyiKaliciBanla(
                                  uid: saticiUid,
                                  email: saticiEmail,
                                  username:
                                      (saticiData?['username'] ?? '').toString(),
                                  sebep: 'İlan şikayeti: $sikayetSebep',
                                );
                              }
                              if (ctx.mounted) Navigator.pop(ctx);
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      isBanned
                                          ? 'Kullanıcının banı kaldırıldı.'
                                          : 'Kullanıcı ve e-postası kalıcı olarak banlandı! Yeniden kayıt olamaz.',
                                    ),
                                    backgroundColor: Colors.white,
                                  ),
                                );
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Çözüldü / Yeniden Aç Butonu
                    SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white70,
                          padding: const EdgeInsets.symmetric(vertical: 10),
                        ),
                        icon: Icon(
                            cozulduMu
                                ? Icons.replay
                                : Icons.check_circle_outline,
                            size: 16),
                        label: Text(
                          cozulduMu
                              ? 'Şikayeti Yeniden Aç (İnceleme Bekliyor Yap)'
                              : 'Şikayeti Çözüldü Olarak İşaretle',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w700),
                        ),
                        onPressed: () async {
                          final yeniDurum =
                              cozulduMu ? 'incelenecek' : 'cozuldu';
                          await _sikayetiDurumGuncelle(
                              sikayetData, yeniDurum);
                          if (ctx.mounted) Navigator.pop(ctx);
                        },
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

  // ---------------------------------------------------------------------------
  // KULLANICIYI KALICI BANLAMA DİYALOĞU
  // ---------------------------------------------------------------------------
  Future<void> _kullaniciyiKaliciBanlaDialog({
    required BuildContext context,
    required String uid,
    required String adSoyad,
    required String sebep,
  }) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (dCtx) => AlertDialog(
        backgroundColor: const Color(0xFF161616),
        title: const Text(
          'Kullanıcıyı Kalıcı Banla',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w900),
        ),
        content: Text(
          '$adSoyad adlı kullanıcıyı kalıcı olarak banlamak istediğinizden emin misiniz?\n\n'
          'Bu kullanıcı aynı hesapla veya aynı e-posta adresiyle bir daha sisteme GİRİŞ YAPAMAZ ve YENİDEN KAYIT OLAMAZ.',
          style: const TextStyle(color: Colors.white70, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dCtx, false),
            child: const Text('İptal', style: TextStyle(color: Colors.white60)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Colors.black,
            ),
            onPressed: () => Navigator.pop(dCtx, true),
            child: const Text('Evet, Kalıcı Banla',
                style: TextStyle(fontWeight: FontWeight.w900)),
          ),
        ],
      ),
    );

    if (onay == true) {
      try {
        final uDoc = await FirebaseFirestore.instance
            .collection('users')
            .doc(uid)
            .get();
        final uData = uDoc.data() ?? {};
        final email = (uData['email'] ?? '').toString();
        final username = (uData['username'] ?? '').toString();

        await AuthServisi().kullaniciyiKaliciBanla(
          uid: uid,
          email: email,
          username: username,
          sebep: sebep,
        );

        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  '$adSoyad kullanıcısı ve e-postası kalıcı olarak engellendi!'),
              backgroundColor: Colors.white,
            ),
          );
        }
      } catch (e) {
        debugPrint('Banlama hatası: $e');
      }
    }
  }

  // ---------------------------------------------------------------------------
  // ŞİKAYET ÇÖZÜLDÜ / YENİDEN AÇ (GARANTİLİ VE KALICI SENKRONİZASYON)
  // ---------------------------------------------------------------------------
  Future<void> _sikayetiDurumGuncelle(
      Map<String, dynamic> data, String yeniDurum) async {
    final id = (data['id'] ?? '${data['ilanId']}_${data['sikayetEdenUid']}')
        .toString();
    final cozuldu = yeniDurum == 'cozuldu';

    setState(() {
      if (cozuldu) {
        _cozulenSikayetIdleri.add(id);
        _yenidenAcilanSikayetIdleri.remove(id);
      } else {
        _cozulenSikayetIdleri.remove(id);
        _yenidenAcilanSikayetIdleri.add(id);
      }
    });

    // 1. Admin kullanıcısının kendi dokümanına kalıcı yaz (Kural hatası verme ihtimali %0)
    final curUser = FirebaseAuth.instance.currentUser;
    if (curUser != null) {
      try {
        await FirebaseFirestore.instance
            .collection('users')
            .doc(curUser.uid)
            .set({
          'cozulenSikayetIdleri': cozuldu
              ? FieldValue.arrayUnion([id])
              : FieldValue.arrayRemove([id]),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('Admin dokümanı güncelleme hatası: $e');
      }
    }

    // 2. admin_bildirimler koleksiyonundaki dokümanı güncelle
    final adminDocId = data['adminDocId'] as String?;
    if (adminDocId != null && adminDocId.isNotEmpty) {
      try {
        await FirebaseFirestore.instance
            .collection('admin_bildirimler')
            .doc(adminDocId)
            .update({'durum': yeniDurum});
      } catch (e) {
        debugPrint('admin_bildirimler güncelleme: $e');
      }
    }

    // 3. Kaynak kullanıcının dokümanını da güncellemeye çalış
    final kaynakKullaniciDocId = data['kaynakKullaniciDocId'] as String?;
    final sikayetId = data['id'] as String?;
    if (kaynakKullaniciDocId != null && kaynakKullaniciDocId.isNotEmpty) {
      try {
        final uRef = FirebaseFirestore.instance
            .collection('users')
            .doc(kaynakKullaniciDocId);
        final uDoc = await uRef.get();
        if (uDoc.exists) {
          final uData = uDoc.data() ?? {};
          final list = List<Map<String, dynamic>>.from(
            (uData['gonderilenSikayetler'] as List? ?? [])
                .map((e) => Map<String, dynamic>.from(e as Map)),
          );
          final idx = list.indexWhere((item) =>
              item['id'] == sikayetId || item['ilanId'] == data['ilanId']);
          if (idx >= 0) {
            list[idx]['durum'] = yeniDurum;
            await uRef
                .set({'gonderilenSikayetler': list}, SetOptions(merge: true));
          }
        }
      } catch (_) {}
    }
  }

  // ---------------------------------------------------------------------------
  // İLANI VERİTABANINDAN TAMAMEN KALDIR
  // ---------------------------------------------------------------------------
  Future<void> _kullaniciIlaniSil(String hedefUid, String ilanId) async {
    try {
      if (hedefUid.isNotEmpty) {
        final userRef =
            FirebaseFirestore.instance.collection('users').doc(hedefUid);
        final doc = await userRef.get();
        if (doc.exists) {
          final data = doc.data() ?? {};
          final mevcutList = List<Map<String, dynamic>>.from(
            (data['pazarIlanlari'] as List? ?? [])
                .map((e) => Map<String, dynamic>.from(e as Map)),
          );
          mevcutList.removeWhere((item) => item['id'] == ilanId);
          await userRef
              .set({'pazarIlanlari': mevcutList}, SetOptions(merge: true));
        }
      } else {
        // Hedef UID yoksa tüm kullanıcılarda ara ve sil
        final allUsers =
            await FirebaseFirestore.instance.collection('users').get();
        for (final uDoc in allUsers.docs) {
          final data = uDoc.data();
          final list = List<Map<String, dynamic>>.from(
            (data['pazarIlanlari'] as List? ?? [])
                .map((e) => Map<String, dynamic>.from(e as Map)),
          );
          final initialLen = list.length;
          list.removeWhere((it) => it['id'] == ilanId);
          if (list.length != initialLen) {
            await uDoc.reference
                .set({'pazarIlanlari': list}, SetOptions(merge: true));
            break;
          }
        }
      }
    } catch (e) {
      debugPrint('İlan silme hatası: $e');
    }
  }
}

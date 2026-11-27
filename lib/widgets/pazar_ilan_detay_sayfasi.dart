import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/kullanici_saha_profili.dart';
import '../pazar_foto_servisi.dart';
import '../tema_ayarlari.dart';
import 'glass_surface.dart';

/// Sahibinden.com ilhamlı, uygulamanın Liquid Glass tasarım diliyle
/// hazırlanmış tam sayfa İlan Detay ekranı.
class PazarIlanDetaySayfasi extends StatefulWidget {
  final SantiyePazarIlani ilan;
  final bool benimIlanim;
  final bool initialFavori;
  final bool mevcutAnlasmaVar;
  final ValueChanged<bool> onFavoriToggle;
  final void Function(BuildContext detailContext)? onMesajVeyaTeklifTap;
  final void Function(BuildContext detailContext)? onSikayetTap;
  final void Function(BuildContext detailContext)? onEngelleTap;

  const PazarIlanDetaySayfasi({
    super.key,
    required this.ilan,
    required this.benimIlanim,
    required this.initialFavori,
    required this.mevcutAnlasmaVar,
    required this.onFavoriToggle,
    this.onMesajVeyaTeklifTap,
    this.onSikayetTap,
    this.onEngelleTap,
  });

  @override
  State<PazarIlanDetaySayfasi> createState() => _PazarIlanDetaySayfasiState();
}

class _PazarIlanDetaySayfasiState extends State<PazarIlanDetaySayfasi> {
  int _seciliSekme = 0; // 0: Genel, 1: Açıklama, 2: Firma, 3: Konum
  int _aktifFotoIndex = 0;
  late bool _favori;
  final PageController _fotoPageController = PageController();

  @override
  void initState() {
    super.initState();
    _favori = widget.initialFavori;
  }

  @override
  void dispose() {
    _fotoPageController.dispose();
    super.dispose();
  }

  Future<void> _telefonAra(String telefon) async {
    final clean = telefon.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return;
    final uri = Uri.parse('tel:$clean');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    }
  }

  Future<void> _whatsappAc(String telefon, String baslik) async {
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

  Future<void> _haritadaAc(String sehir, String ilce, String? santiye) async {
    final query = [
      if (santiye != null && santiye.trim().isNotEmpty) santiye.trim(),
      if (ilce.trim().isNotEmpty) ilce.trim(),
      if (sehir.trim().isNotEmpty) sehir.trim(),
      'Türkiye',
    ].join(', ');
    final uri = Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _fotografBuyut(String url) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.all(14),
        child: Stack(
          alignment: Alignment.center,
          children: [
            InteractiveViewer(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18),
                child: PazarGorselYardimcisi.buildGorsel(
                  url,
                  fit: BoxFit.contain,
                ),
              ),
            ),
            Positioned(
              top: 8,
              right: 8,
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

  String _ilanTuruMetni(SantiyePazarIlani ilan) {
    if (ilan.ilanKategorisi == 'usta_ekip' || ilan.ilanKategorisi == 'normal_isci') {
      return ilan.arananSeviye == 'ekip' ? 'Ekip İlanı' : 'Usta / İşçi İlanı';
    }
    if (ilan.ilanKategorisi == 'sirket_vitrini') {
      return 'Şirket / Tedarik';
    }
    return 'İş İlanı';
  }

  String _odemePeriyoduMetni(String kod) {
    switch (kod) {
      case 'gunluk':
        return 'Günlük Ödeme';
      case 'haftalik':
        return 'Haftalık Ödeme';
      case 'iki_haftada':
        return '15 Günde Bir';
      case 'aylik':
        return 'Aylık / Hakediş';
      case 'is_bitimi':
        return 'İş Bitimi';
      default:
        return kod.isEmpty ? 'Görüşülür' : kod;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ilan = widget.ilan;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppTheme.primary(context);
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? Colors.white70 : const Color(0xFF475569);
    final katAdi = InsaatKategorileri.kategoriAdi(ilan.kategoriKodu);
    final katIkon = InsaatKategorileri.kategoriIkonu(ilan.kategoriKodu);
    final tarihStr = DateFormat('dd.MM.yyyy • HH:mm', 'tr_TR').format(ilan.tarih);
    final kisaIlanNo = ilan.id.length > 8
        ? ilan.id.substring(ilan.id.length - 8).toUpperCase()
        : ilan.id.toUpperCase();

    return Scaffold(
      extendBody: true,
      backgroundColor: Colors.transparent,
      body: GlassPageSurface(
        preferSoftLightBackground: true,
        child: Stack(
          children: [
            CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                // 1. HERO / FOTOĞRAF GALERİSİ
                SliverToBoxAdapter(
                  child: _buildHeroGaleri(
                    context: context,
                    ilan: ilan,
                    isDark: isDark,
                    primary: primary,
                    katAdi: katAdi,
                    katIkon: katIkon,
                  ),
                ),

                // 2. İLK BAKIŞTA ÖNE ÇIKAN FİYAT + BAŞLIK + HIZLI ÖZET
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 120),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Rozetler & İlan No
                        Row(
                          children: [
                            _miniRozet(
                              label: _ilanTuruMetni(ilan),
                              color: primary,
                              isDark: isDark,
                            ),
                            if (ilan.acilMi) ...[
                              const SizedBox(width: 6),
                              _miniRozet(
                                label: 'ACİL',
                                color: Colors.redAccent,
                                isDark: isDark,
                                icon: Icons.bolt_rounded,
                              ),
                            ],
                            if (ilan.oneCikarildiMi) ...[
                              const SizedBox(width: 6),
                              _miniRozet(
                                label: 'VİTRİN',
                                color: Colors.amber.shade700,
                                isDark: isDark,
                                icon: Icons.star_rounded,
                              ),
                            ],
                            const Spacer(),
                            Text(
                              '#$kisaIlanNo',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                                color: textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // İlan Başlığı
                        Text(
                          ilan.baslik,
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                            height: 1.25,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),

                        // Fiyat & Konum Vurgu Kartı
                        PanelGlassWidgets.buildCard(
                          context: context,
                          padding: const EdgeInsets.all(14),
                          borderAccent: primary.withValues(alpha: 0.45),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Text(
                                          'Ücret',
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w600,
                                            color: textSecondary,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: primary.withValues(
                                              alpha: isDark ? 0.22 : 0.12,
                                            ),
                                            borderRadius: BorderRadius.circular(6),
                                          ),
                                          child: Text(
                                            ilan.ucretTuruKisa,
                                            style: TextStyle(
                                              fontSize: 10,
                                              fontWeight: FontWeight.w700,
                                              color: primary,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      ilan.fiyatVurgusu,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 23,
                                        fontWeight: FontWeight.w900,
                                        color: primary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 10),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.location_on_rounded,
                                        size: 14,
                                        color: primary,
                                      ),
                                      const SizedBox(width: 3),
                                      ConstrainedBox(
                                        constraints: const BoxConstraints(maxWidth: 140),
                                        child: Text(
                                          '${ilan.sehir}${ilan.ilce.isNotEmpty ? ' / ${ilan.ilce}' : ''}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w700,
                                            color: textPrimary,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${ilan.goruntulenmeSayisi} görüntülenme • ${ilan.favoriSayisi} favori',
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 10),

                        // İlk Bakışta 3 Hızlı Özet Kutusu
                        Row(
                          children: [
                            Expanded(
                              child: _hizliOzetKutusu(
                                context: context,
                                isDark: isDark,
                                ikon: katIkon,
                                baslik: 'Branş',
                                deger: ilan.brans.isNotEmpty ? ilan.brans : katAdi,
                                primary: primary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _hizliOzetKutusu(
                                context: context,
                                isDark: isDark,
                                ikon: Icons.groups_rounded,
                                baslik: 'Kapasite',
                                deger: ilan.ekipKisiSayisi > 0
                                    ? '${ilan.ekipKisiSayisi} Kişi'
                                    : (ilan.tahminiMetrajVeyaGun.isNotEmpty
                                        ? ilan.tahminiMetrajVeyaGun
                                        : ilan.seviye),
                                primary: primary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _hizliOzetKutusu(
                                context: context,
                                isDark: isDark,
                                ikon: Icons.payments_outlined,
                                baslik: 'Ödeme',
                                deger: _odemePeriyoduMetni(ilan.odemePeriyodu),
                                primary: primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // 3. SAHİBİNDEN TARZI 4'LÜ SWITCH: GENEL | AÇIKLAMA | FİRMA | KONUM
                        PanelGlassWidgets.buildCard(
                          context: context,
                          padding: const EdgeInsets.all(4),
                          child: Row(
                            children: [
                              _sekmeButonu(0, 'Genel', primary, isDark),
                              _sekmeButonu(1, 'Açıklama', primary, isDark),
                              _sekmeButonu(2, 'Firma', primary, isDark),
                              _sekmeButonu(3, 'Konum', primary, isDark),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),

                        // 4. SEÇİLİ SEKME İÇERİĞİ
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 200),
                          child: KeyedSubtree(
                            key: ValueKey<int>(_seciliSekme),
                            child: _buildSekmeIcerigi(
                              context: context,
                              ilan: ilan,
                              isDark: isDark,
                              primary: primary,
                              textPrimary: textPrimary,
                              textSecondary: textSecondary,
                              katAdi: katAdi,
                              tarihStr: tarihStr,
                              kisaIlanNo: kisaIlanNo,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),

            // 5. SABİT ALT AKSİYON ÇUBUĞU (Buzlu Cam)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: ClipRRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: Container(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      12,
                      16,
                      MediaQuery.paddingOf(context).bottom + 12,
                    ),
                    decoration: BoxDecoration(
                      color: isDark
                          ? const Color(0xFF0B1220).withValues(alpha: 0.86)
                          : Colors.white.withValues(alpha: 0.90),
                      border: Border(
                        top: BorderSide(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.12)
                              : Colors.black.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                    child: widget.benimIlanim
                        ? Row(
                            children: [
                              Icon(Icons.verified_rounded, color: primary, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Bu ilan size ait. Düzenleme işlemlerini Profilim & İlanlarım sekmesinden yapabilirsiniz.',
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                    color: textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : Row(
                            children: [
                              if (ilan.telefon.trim().isNotEmpty) ...[
                                _altKucukButon(
                                  ikon: Icons.call_rounded,
                                  renk: const Color(0xFF0EA5E9),
                                  onTap: () => _telefonAra(ilan.telefon),
                                  tooltip: 'Ara',
                                ),
                                const SizedBox(width: 8),
                                _altKucukButon(
                                  ikon: Icons.chat_rounded,
                                  renk: const Color(0xFF16A34A),
                                  onTap: () => _whatsappAc(ilan.telefon, ilan.baslik),
                                  tooltip: 'WhatsApp',
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    widget.onMesajVeyaTeklifTap?.call(context);
                                  },
                                  icon: const Icon(Icons.send_rounded, size: 18),
                                  label: Text(
                                    widget.mevcutAnlasmaVar
                                        ? 'Sohbeti Aç'
                                        : 'Mesaj & Teklif Gönder',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 14,
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: primary,
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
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
          ],
        ),
      ),
    );
  }

  Widget _buildHeroGaleri({
    required BuildContext context,
    required SantiyePazarIlani ilan,
    required bool isDark,
    required Color primary,
    required String katAdi,
    required IconData katIkon,
  }) {
    final hasPhotos = ilan.fotograflar.isNotEmpty;
    final topPad = MediaQuery.paddingOf(context).top;

    return SizedBox(
      height: hasPhotos ? 265 + topPad : 175 + topPad,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (hasPhotos)
            PageView.builder(
              controller: _fotoPageController,
              itemCount: ilan.fotograflar.length,
              onPageChanged: (i) => setState(() => _aktifFotoIndex = i),
              itemBuilder: (_, idx) {
                final url = ilan.fotograflar[idx];
                return GestureDetector(
                  onTap: () => _fotografBuyut(url),
                  child: PazarGorselYardimcisi.buildGorsel(
                    url,
                    fit: BoxFit.cover,
                  ),
                );
              },
            )
          else
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    primary.withValues(alpha: isDark ? 0.45 : 0.22),
                    const Color(0xFF0E7490).withValues(alpha: isDark ? 0.30 : 0.12),
                  ],
                ),
              ),
              child: Center(
                child: Padding(
                  padding: EdgeInsets.only(top: topPad + 20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.18),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(katIkon, size: 38, color: primary),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        katAdi,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: isDark ? Colors.white70 : const Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // Üst okunaklılık gradyanı
          IgnorePointer(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [
                    Colors.black.withValues(alpha: hasPhotos ? 0.55 : 0.18),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // Üst kontrol butonları (Geri, Paylaş, Favori, Menü)
          Positioned(
            top: topPad + 8,
            left: 14,
            right: 14,
            child: Row(
              children: [
                _heroBtn(
                  icon: Icons.arrow_back_ios_new_rounded,
                  onTap: () => Navigator.pop(context),
                ),
                const Spacer(),
                _heroBtn(
                  icon: Icons.share_rounded,
                  onTap: () {
                    final ilanLinki = Uri.https('emrcore.com', '/ilan', {
                      'id': ilan.id,
                      if (ilan.olusturanUid.isNotEmpty) 'uid': ilan.olusturanUid,
                    }).toString();
                    Share.share(
                      '🏗️ ${ilan.baslik}\n'
                      '💰 ${ilan.ucretEtiketi}\n'
                      '📍 ${ilan.sehir}${ilan.ilce.isNotEmpty ? ' / ${ilan.ilce}' : ''}\n\n'
                      'İlanı Şantiye Puantaj Defteri uygulamasında görüntülemek için dokunun:\n'
                      '$ilanLinki',
                      subject: ilan.baslik,
                    );
                  },
                ),
                const SizedBox(width: 8),
                _heroBtn(
                  icon: _favori ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                  iconColor: _favori ? Colors.redAccent : Colors.white,
                  onTap: () {
                    final yeni = !_favori;
                    setState(() => _favori = yeni);
                    widget.onFavoriToggle(yeni);
                  },
                ),
                if (!widget.benimIlanim) ...[
                  const SizedBox(width: 8),
                  ClipOval(
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
                      child: Container(
                        color: Colors.black.withValues(alpha: 0.42),
                        child: PopupMenuButton<String>(
                          icon: const Icon(Icons.more_vert_rounded, color: Colors.white, size: 20),
                          onSelected: (val) {
                            if (val == 'sikayet') widget.onSikayetTap?.call(context);
                            if (val == 'engelle') widget.onEngelleTap?.call(context);
                          },
                          itemBuilder: (_) => const [
                            PopupMenuItem(
                              value: 'sikayet',
                              child: Row(
                                children: [
                                  Icon(Icons.flag_outlined, color: Colors.redAccent, size: 18),
                                  SizedBox(width: 8),
                                  Text('İlanı Şikayet Et'),
                                ],
                              ),
                            ),
                            PopupMenuItem(
                              value: 'engelle',
                              child: Row(
                                children: [
                                  Icon(Icons.block_rounded, color: Colors.orange, size: 18),
                                  SizedBox(width: 8),
                                  Text('Kullanıcıyı Engelle'),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),

          // Fotoğraf sayacı (sağ alt)
          if (hasPhotos && ilan.fotograflar.length > 1)
            Positioned(
              right: 14,
              bottom: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.65),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${_aktifFotoIndex + 1} / ${ilan.fotograflar.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _sekmeButonu(int index, String label, Color primary, bool isDark) {
    final secili = _seciliSekme == index;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _seciliSekme = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
          decoration: BoxDecoration(
            color: secili ? primary : Colors.transparent,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w700,
              color: secili
                  ? Colors.white
                  : (isDark ? Colors.white70 : const Color(0xFF475569)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSekmeIcerigi({
    required BuildContext context,
    required SantiyePazarIlani ilan,
    required bool isDark,
    required Color primary,
    required Color textPrimary,
    required Color textSecondary,
    required String katAdi,
    required String tarihStr,
    required String kisaIlanNo,
  }) {
    // 0: GENEL (Sahibinden tarzı özellik tablosu)
    if (_seciliSekme == 0) {
      final satirlar = <MapEntry<String, String>>[
        MapEntry('İlan No', '#$kisaIlanNo'),
        MapEntry('İlan Tarihi', tarihStr),
        MapEntry('İlan Türü', _ilanTuruMetni(ilan)),
        MapEntry('Kategori / Branş', ilan.brans.isNotEmpty ? ilan.brans : katAdi),
        if (ilan.seviye.isNotEmpty) MapEntry('Pozisyon / Seviye', ilan.seviye),
        if (ilan.ucretEtiketi.isNotEmpty) MapEntry('Ücret / Bütçe', ilan.ucretEtiketi),
        MapEntry('Ödeme Periyodu', _odemePeriyoduMetni(ilan.odemePeriyodu)),
        if (ilan.tahminiMetrajVeyaGun.isNotEmpty)
          MapEntry('Tahmini Metraj / Süre', ilan.tahminiMetrajVeyaGun),
        if (ilan.isSuresi.isNotEmpty) MapEntry('İş Süresi', ilan.isSuresi),
        if (ilan.ekipKisiSayisi > 0)
          MapEntry('Ekip Kişi Sayısı', '${ilan.ekipKisiSayisi} Kişi'),
        if (ilan.yapiDetayi.isNotEmpty) MapEntry('Yapı Detayı', ilan.yapiDetayi),
      ];

      final imkanlar = <String>[
        if (ilan.konaklamaVarMi) 'Konaklama',
        if (ilan.yemekVarMi) 'Yemek',
        if (ilan.ulasimServisVarMi) 'Servis / Ulaşım',
        if (ilan.isgKkdSaglanacakMi) 'İSG & KKD',
        if (ilan.avansImkaniVarMi) 'Avans İmkanı',
        if (ilan.fazlaMesaiVarMi) 'Fazla Mesai',
      ];

      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PanelGlassWidgets.buildCard(
            context: context,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
            child: Column(
              children: List.generate(satirlar.length, (i) {
                final item = satirlar[i];
                return Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Row(
                        children: [
                          Expanded(
                            flex: 4,
                            child: Text(
                              item.key,
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            flex: 5,
                            child: Text(
                              item.value,
                              textAlign: TextAlign.end,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i < satirlar.length - 1)
                      Divider(
                        height: 1,
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.06),
                      ),
                  ],
                );
              }),
            ),
          ),
          if (imkanlar.isNotEmpty) ...[
            const SizedBox(height: 12),
            PanelGlassWidgets.buildCard(
              context: context,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sağlanan İmkanlar',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: imkanlar
                        .map(
                          (imk) => _miniRozet(
                            label: imk,
                            color: const Color(0xFF10B981),
                            isDark: isDark,
                            icon: Icons.check_circle_outline_rounded,
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
            ),
          ],
          if (ilan.sertifikalar.isNotEmpty || ilan.ekipmanListesi.isNotEmpty) ...[
            const SizedBox(height: 12),
            PanelGlassWidgets.buildCard(
              context: context,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Sertifika & Ekipmanlar',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ...ilan.sertifikalar.map(
                        (s) => _miniRozet(
                          label: s,
                          color: const Color(0xFF0EA5E9),
                          isDark: isDark,
                          icon: Icons.verified_rounded,
                        ),
                      ),
                      ...ilan.ekipmanListesi.map(
                        (e) => _miniRozet(
                          label: e,
                          color: primary,
                          isDark: isDark,
                          icon: Icons.handyman_rounded,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      );
    }

    // 1: AÇIKLAMA
    if (_seciliSekme == 1) {
      return PanelGlassWidgets.buildCard(
        context: context,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.description_outlined, size: 18, color: primary),
                const SizedBox(width: 8),
                Text(
                  'İlan Açıklaması',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              ilan.aciklama.trim().isNotEmpty
                  ? ilan.aciklama
                  : 'Bu ilan için detaylı açıklama eklenmemiştir.',
              style: TextStyle(
                fontSize: 14,
                height: 1.55,
                color: isDark ? Colors.white.withValues(alpha: 0.90) : const Color(0xFF1E293B),
              ),
            ),
            if (ilan.ekipKadroDetayi.trim().isNotEmpty) ...[
              const SizedBox(height: 14),
              Divider(color: isDark ? Colors.white12 : Colors.black12),
              const SizedBox(height: 10),
              Text(
                'Kadro Detayı',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                ilan.ekipKadroDetayi,
                style: TextStyle(fontSize: 13.5, height: 1.45, color: textSecondary),
              ),
            ],
          ],
        ),
      );
    }

    // 2: FİRMA / İLAN SAHİBİ
    if (_seciliSekme == 2) {
      final firmaAdi = ilan.sirketAdi.trim().isNotEmpty
          ? ilan.sirketAdi
          : ilan.olusturanAd;
      return PanelGlassWidgets.buildCard(
        context: context,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: primary,
                  child: Text(
                    firmaAdi.isNotEmpty ? firmaAdi[0].toUpperCase() : '?',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        firmaAdi,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: textPrimary,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${KullaniciRolu.rolBasligi(ilan.kullaniciTipi)} • ${ilan.sehir}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: primary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (ilan.sirketAdi.trim().isNotEmpty &&
                ilan.olusturanAd.trim().isNotEmpty &&
                ilan.sirketAdi.trim() != ilan.olusturanAd.trim()) ...[
              const SizedBox(height: 12),
              Text(
                'Yetkili: ${ilan.olusturanAd}',
                style: TextStyle(fontSize: 13, color: textSecondary, fontWeight: FontWeight.w600),
              ),
            ],
            if (ilan.webSitesi.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () => _webSitesiAc(ilan.webSitesi),
                icon: Icon(Icons.language_rounded, size: 18, color: primary),
                label: Text(
                  ilan.webSitesi,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
            if (ilan.telefon.trim().isNotEmpty && !widget.benimIlanim) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _telefonAra(ilan.telefon),
                      icon: const Icon(Icons.call_rounded, size: 17, color: Color(0xFF0EA5E9)),
                      label: const Text('Telefonla Ara'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: () => _whatsappAc(ilan.telefon, ilan.baslik),
                      icon: const Icon(Icons.chat_rounded, size: 17),
                      label: const Text('WhatsApp'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      );
    }

    // 3: KONUM
    return PanelGlassWidgets.buildCard(
      context: context,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 120,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  primary.withValues(alpha: isDark ? 0.28 : 0.14),
                  const Color(0xFF0EA5E9).withValues(alpha: isDark ? 0.20 : 0.10),
                ],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: primary.withValues(alpha: 0.30)),
            ),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.location_on_rounded, size: 36, color: primary),
                  const SizedBox(height: 6),
                  Text(
                    '${ilan.sehir}${ilan.ilce.isNotEmpty ? ' / ${ilan.ilce}' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      color: textPrimary,
                    ),
                  ),
                  if (ilan.bagliSantiyeAdi.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      ilan.bagliSantiyeAdi,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 12.5, color: textSecondary),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton.icon(
            onPressed: () => _haritadaAc(
              ilan.sehir,
              ilan.ilce,
              ilan.bagliSantiyeAdi,
            ),
            icon: const Icon(Icons.map_rounded, size: 18),
            label: const Text(
              'Haritada Göster',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 13),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _heroBtn({
    required IconData icon,
    required VoidCallback onTap,
    Color iconColor = Colors.white,
  }) {
    return ClipOval(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Material(
          color: Colors.black.withValues(alpha: 0.42),
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Icon(icon, color: iconColor, size: 20),
            ),
          ),
        ),
      ),
    );
  }

  Widget _altKucukButon({
    required IconData ikon,
    required Color renk,
    required VoidCallback onTap,
    required String tooltip,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: renk.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: renk.withValues(alpha: 0.35)),
            ),
            child: Icon(ikon, color: renk, size: 21),
          ),
        ),
      ),
    );
  }

  Widget _hizliOzetKutusu({
    required BuildContext context,
    required bool isDark,
    required IconData ikon,
    required String baslik,
    required String deger,
    required Color primary,
  }) {
    return PanelGlassWidgets.buildCard(
      context: context,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(ikon, size: 14, color: primary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  baslik,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white60 : const Color(0xFF64748B),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            deger.isNotEmpty ? deger : '-',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : const Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }

  Widget _miniRozet({
    required String label,
    required Color color,
    required bool isDark,
    IconData? icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.20 : 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

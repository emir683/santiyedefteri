import 'dart:ui';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../models/kullanici_saha_profili.dart';
import '../tema_ayarlari.dart';

/// QR kod ve davet bağlantısı türleri
enum QrIcerikTuru { profil, ekipDavet, bilinmeyen }

class QrCozumSonucu {
  final QrIcerikTuru tur;
  final String? uid;
  final String? username;
  final String? ekipId;
  final String? ekipAdi;
  final String? sifre;
  final String hamMetin;

  const QrCozumSonucu({
    required this.tur,
    required this.hamMetin,
    this.uid,
    this.username,
    this.ekipId,
    this.ekipAdi,
    this.sifre,
  });
}

class QrBaglantiYardimcisi {
  /// Kullanıcının kişisel profil QR / paylaşım linkini üretir
  static String profilLinkiUret({required String uid, String? username}) {
    final params = <String, String>{'uid': uid.trim()};
    if (username != null && username.trim().isNotEmpty) {
      params['u'] = username.trim();
    }
    return Uri.https('emrcore.com', '/profil', params).toString();
  }

  /// Ekip katılım QR / paylaşım linkini üretir (DeepLinkService ile %100 uyumlu)
  static String ekipDavetLinkiUret({
    required String ekipId,
    required String ekipAdi,
    bool isciDaveti = false,
  }) {
    final params = <String, String>{
      'ad': ekipAdi.trim(),
      'id': ekipId.trim(),
      if (isciDaveti) 'rol': 'isci',
    };
    return Uri.https('emrcore.com', '/katil', params).toString();
  }

  /// Okutulan herhangi bir QR metnini güvenli şekilde ayrıştırır
  static QrCozumSonucu cozumle(String ham) {
    final trimmed = ham.trim();
    if (trimmed.isEmpty) {
      return const QrCozumSonucu(tur: QrIcerikTuru.bilinmeyen, hamMetin: '');
    }

    final uri = Uri.tryParse(trimmed);
    if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http' || uri.scheme == 'santiyeapp')) {
      final path = uri.path.toLowerCase();
      final host = uri.host.toLowerCase();

      // 1. Profil QR / Linki
      final isProfil =
          (host == 'emrcore.com' && path.startsWith('/profil')) ||
          (uri.scheme == 'santiyeapp' && host == 'profil');
      if (isProfil) {
        final uid = (uri.queryParameters['uid'] ?? uri.queryParameters['id'] ?? '').trim();
        final u = (uri.queryParameters['u'] ?? uri.queryParameters['username'] ?? '').trim();
        if (uid.isNotEmpty || u.isNotEmpty) {
          return QrCozumSonucu(
            tur: QrIcerikTuru.profil,
            hamMetin: trimmed,
            uid: uid.isEmpty ? null : uid,
            username: u.isEmpty ? null : u,
          );
        }
      }

      // 2. Ekip Davet QR / Linki
      final isEkip =
          (host == 'emrcore.com' && path.startsWith('/katil')) ||
          (uri.scheme == 'santiyeapp' && host == 'katil');
      if (isEkip) {
        final ekipAdi = (uri.queryParameters['ad'] ?? '').trim();
        final ekipId = (uri.queryParameters['id'] ?? uri.queryParameters['ekipId'] ?? '').trim();
        final sifre = (uri.queryParameters['sifre'] ?? '').trim();
        if (ekipId.isNotEmpty || (ekipAdi.isNotEmpty && sifre.isNotEmpty)) {
          return QrCozumSonucu(
            tur: QrIcerikTuru.ekipDavet,
            hamMetin: trimmed,
            ekipId: ekipId.isEmpty ? null : ekipId,
            ekipAdi: ekipAdi.isEmpty ? null : ekipAdi,
            sifre: sifre.isEmpty ? null : sifre,
          );
        }
      }
    }

    // 3. @kullaniciadi formatı
    if (trimmed.startsWith('@') && trimmed.length > 2 && !trimmed.contains(' ')) {
      return QrCozumSonucu(
        tur: QrIcerikTuru.profil,
        hamMetin: trimmed,
        username: trimmed.substring(1),
      );
    }

    return QrCozumSonucu(tur: QrIcerikTuru.bilinmeyen, hamMetin: trimmed);
  }
}

/// Tam ekran, overflow-free, koyu/açık tema uyumlu modern QR Tarayıcı ekranı
class QrTarayiciEkrani extends StatefulWidget {
  final String baslik;
  final String altAciklama;
  final List<String> yonergeler;

  const QrTarayiciEkrani({
    super.key,
    this.baslik = 'QR Kod Okut',
    this.altAciklama = 'QR kodu tarama çerçevesinin içine hizalayın',
    this.yonergeler = const [
      'Kamerayı QR koda 15-25 cm mesafeden tutun.',
      'Ortam karanlıksa üstteki flaş butonunu açabilirsiniz.',
    ],
  });

  static Future<String?> tara(
    BuildContext context, {
    String baslik = 'QR Kod Okut',
    String altAciklama = 'QR kodu tarama çerçevesinin içine hizalayın',
    List<String> yonergeler = const [
      'Kamerayı QR koda 15-25 cm mesafeden tutun.',
      'Ortam karanlıksa üstteki flaş butonunu açabilirsiniz.',
    ],
  }) {
    return Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => QrTarayiciEkrani(
          baslik: baslik,
          altAciklama: altAciklama,
          yonergeler: yonergeler,
        ),
      ),
    );
  }

  @override
  State<QrTarayiciEkrani> createState() => _QrTarayiciEkraniState();
}

class _QrTarayiciEkraniState extends State<QrTarayiciEkrani> {
  final MobileScannerController _scannerController = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
  );
  bool _tamamlandi = false;
  bool _flasAcik = false;

  @override
  void dispose() {
    _scannerController.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_tamamlandi) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim();
      if (raw != null && raw.isNotEmpty) {
        _tamamlandi = true;
        HapticFeedback.mediumImpact();
        if (mounted) {
          Navigator.of(context).pop(raw);
        }
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.primary(context);
    final size = MediaQuery.sizeOf(context);
    final frameSize = (size.width * 0.68).clamp(210.0, 290.0);

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        fit: StackFit.expand,
        children: [
          MobileScanner(
            controller: _scannerController,
            onDetect: _onDetect,
            errorBuilder: (context, error) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.videocam_off_rounded,
                        color: Colors.redAccent,
                        size: 48,
                      ),
                      const SizedBox(height: 14),
                      const Text(
                        'Kamera erişimi başlatılamadı',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Lütfen uygulama ayarlarından kamera izni verip tekrar deneyin.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.7),
                          fontSize: 13.5,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          // Karanlık kenarlık + ortada şeffaf pencere görünümü
          IgnorePointer(
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(
                Colors.black.withValues(alpha: 0.56),
                BlendMode.srcOut,
              ),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: const BoxDecoration(
                      color: Colors.black,
                      backgroundBlendMode: BlendMode.dstOut,
                    ),
                  ),
                  Center(
                    child: Container(
                      width: frameSize,
                      height: frameSize,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Parlak tarama çerçevesi
          IgnorePointer(
            child: Center(
              child: Container(
                width: frameSize,
                height: frameSize,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(color: accent, width: 3),
                ),
              ),
            ),
          ),

          // Üst kontrol çubuğu
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                child: Row(
                  children: [
                    _camActionBtn(
                      icon: Icons.arrow_back_ios_new_rounded,
                      onTap: () => Navigator.of(context).pop(),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        widget.baslik,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    _camActionBtn(
                      icon: _flasAcik ? Icons.flash_on_rounded : Icons.flash_off_rounded,
                      active: _flasAcik,
                      accent: accent,
                      onTap: () async {
                        await _scannerController.toggleTorch();
                        if (mounted) {
                          setState(() => _flasAcik = !_flasAcik);
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    _camActionBtn(
                      icon: Icons.cameraswitch_rounded,
                      onTap: () => _scannerController.switchCamera(),
                    ),
                  ],
                ),
              ),
            ),
          ),

          // Alt buzlu cam yönerge kartı
          Positioned(
            left: 16,
            right: 16,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(22),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0B1220).withValues(alpha: 0.78),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.22),
                          width: 1.1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.qr_code_scanner_rounded, color: accent, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  widget.altAciklama,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 13.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (widget.yonergeler.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            ...widget.yonergeler.map(
                              (y) => Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '• ',
                                      style: TextStyle(
                                        color: accent,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    Expanded(
                                      child: Text(
                                        y,
                                        style: TextStyle(
                                          color: Colors.white.withValues(alpha: 0.90),
                                          fontSize: 12.2,
                                          height: 1.38,
                                        ),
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
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _camActionBtn({
    required IconData icon,
    required VoidCallback onTap,
    bool active = false,
    Color? accent,
  }) {
    return Material(
      color: active
          ? (accent ?? const Color(0xFF10B981)).withValues(alpha: 0.9)
          : Colors.black.withValues(alpha: 0.55),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

/// Profil veya Ekip QR Kodunu yönergelerle birlikte gösteren cam modal
class QrKodGosterModal {
  static Future<void> goster({
    required BuildContext context,
    required String baslik,
    required String altBaslik,
    required String qrVerisi,
    required String paylasimMetni,
    required List<String> yonergeler,
    IconData ikon = Icons.qr_code_2_rounded,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppTheme.primary(context);

    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return SafeArea(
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
                  ),
                  child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black26,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: primary.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(ikon, color: primary, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              baslik,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: isDark ? Colors.white : const Color(0xFF102A43),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              altBaslik,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12.5,
                                color: isDark ? Colors.white70 : const Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(ctx),
                        icon: Icon(
                          Icons.close_rounded,
                          color: isDark ? Colors.white60 : Colors.black54,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),

                  // QR Kod Alanı (Yüksek kontrast için her zaman beyaz zemin)
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: [
                        BoxShadow(
                          color: primary.withValues(alpha: isDark ? 0.25 : 0.14),
                          blurRadius: 20,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: QrImageView(
                      data: qrVerisi,
                      version: QrVersions.auto,
                      size: 210,
                      eyeStyle: const QrEyeStyle(
                        eyeShape: QrEyeShape.square,
                        color: Color(0xFF0F172A),
                      ),
                      dataModuleStyle: const QrDataModuleStyle(
                        dataModuleShape: QrDataModuleShape.square,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Buzlu cam yönerge kutusu
                  if (yonergeler.isNotEmpty)
                    ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: BackdropFilter(
                        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF0F172A).withValues(alpha: 0.76)
                                : Colors.white.withValues(alpha: 0.86),
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: primary.withValues(alpha: isDark ? 0.38 : 0.28),
                              width: 1.1,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: isDark ? 0.24 : 0.06),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.info_outline_rounded, size: 16, color: primary),
                                  const SizedBox(width: 6),
                                  Text(
                                    'Nasıl Kullanılır?',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              ...yonergeler.asMap().entries.map(
                                (entry) => Padding(
                                  padding: const EdgeInsets.only(bottom: 5),
                                  child: Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${entry.key + 1}. ',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w800,
                                          color: primary,
                                        ),
                                      ),
                                      Expanded(
                                        child: Text(
                                          entry.value,
                                          style: TextStyle(
                                            fontSize: 12.5,
                                            height: 1.38,
                                            color: isDark
                                                ? Colors.white.withValues(alpha: 0.90)
                                                : const Color(0xFF1E293B),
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
                    ),
                  const SizedBox(height: 16),

                  // Kopyala & Paylaş butonları
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: qrVerisi));
                            ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                              SnackBar(
                                content: const Text('Bağlantı panoya kopyalandı.'),
                                backgroundColor: primary,
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy_rounded, size: 18),
                          label: const Text(
                            'Bağlantıyı Kopyala',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Share.share(paylasimMetni);
                          },
                          icon: const Icon(Icons.share_rounded, size: 18),
                          label: const Text(
                            'Paylaş',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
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
            ),
          ),
        );
      },
    );
  }
}

/// QR okutulduğunda veya profil bağlantısı açıldığında kullanıcı profilini gösteren alt sayfa
class KullaniciProfilOnizlemeSheet {
  static Future<void> goster({
    required BuildContext context,
    String? uid,
    String? username,
    VoidCallback? onIsciOlarakEkle,
    String? aksiyonButonMetni,
  }) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primary = AppTheme.primary(context);

    // Kullanıcı verisini Firestore'dan çek
    Map<String, dynamic>? userData;
    String? resolvedUid = uid;

    try {
      if (uid != null && uid.trim().isNotEmpty) {
        final doc = await FirebaseFirestore.instance.collection('users').doc(uid.trim()).get();
        if (doc.exists) {
          userData = doc.data();
          resolvedUid = doc.id;
        }
      } else if (username != null && username.trim().isNotEmpty) {
        final q = await FirebaseFirestore.instance
            .collection('users')
            .where('username_lowercase', isEqualTo: username.trim().toLowerCase())
            .limit(1)
            .get();
        if (q.docs.isNotEmpty) {
          userData = q.docs.first.data();
          resolvedUid = q.docs.first.id;
        }
      }
    } catch (_) {}

    if (!context.mounted) return;

    if (userData == null || resolvedUid == null) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('Bu QR koda ait kullanıcı profili bulunamadı.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final adSoyad = (userData['adSoyad'] ?? userData['username'] ?? 'İsimsiz Kullanıcı').toString();
    final uname = (userData['username'] ?? '').toString();
    final sahaProfili = KullaniciSahaProfili.fromUserDoc(userData);
    final profilLinki = QrBaglantiYardimcisi.profilLinkiUret(
      uid: resolvedUid,
      username: uname,
    );

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return SafeArea(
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
                  ),
                  child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 42,
                    height: 4,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white24 : Colors.black26,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                  const SizedBox(height: 16),
                  CircleAvatar(
                    radius: 36,
                    backgroundColor: primary,
                    child: Text(
                      adSoyad.isNotEmpty ? adSoyad[0].toUpperCase() : '?',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    adSoyad,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: isDark ? Colors.white : const Color(0xFF102A43),
                    ),
                  ),
                  if (uname.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      '@$uname',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w600,
                        color: primary,
                      ),
                    ),
                  ],
                  if (sahaProfili.tamamlandiMi) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        _rozet(
                          context,
                          KullaniciRolu.rolBasligi(sahaProfili.kullaniciTipi),
                          KullaniciRolu.rolIkonu(sahaProfili.kullaniciTipi),
                          primary,
                        ),
                        if (sahaProfili.brans.isNotEmpty)
                          _rozet(context, sahaProfili.brans, Icons.construction_rounded, primary),
                        if (sahaProfili.sehir.isNotEmpty)
                          _rozet(context, sahaProfili.sehir, Icons.location_on_rounded, primary),
                      ],
                    ),
                  ],
                  const SizedBox(height: 16),
                  PanelGlassWidgets.buildCard(
                    context: context,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: QrImageView(
                            data: profilLinki,
                            version: QrVersions.auto,
                            size: 64,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Kayıtlı Uygulama Profili',
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: isDark ? Colors.white : const Color(0xFF102A43),
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                'Bu kullanıcıyı işçi olarak eklediğinizde yevmiye ve puantaj kayıtları kendi hesabıyla eşleşir.',
                                style: TextStyle(
                                  fontSize: 12,
                                  height: 1.35,
                                  color: isDark ? Colors.white70 : const Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text('Kapat'),
                        ),
                      ),
                      if (onIsciOlarakEkle != null) ...[
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () {
                              Navigator.pop(ctx);
                              onIsciOlarakEkle();
                            },
                            icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                            label: Text(
                              aksiyonButonMetni ?? 'İşçi Olarak Ekle',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: primary,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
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
        );
      },
    );
  }

  static Widget _rozet(BuildContext context, String text, IconData icon, Color color) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: isDark ? Colors.white : const Color(0xFF102A43),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

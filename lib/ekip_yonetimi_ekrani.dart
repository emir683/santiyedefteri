import 'dart:io' show Platform;
import 'dart:ui';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'user_model.dart';
import 'firestore_servisi.dart';
import 'team_gate.dart';
import 'animasyon_yardimcisi.dart';
import 'widgets/glass_surface.dart';
import 'widgets/floating_liquid_app_bar.dart';
import 'tema_ayarlari.dart';
import 'join_team_page.dart';
import 'widgets/qr_islemleri_widgets.dart';

class EkipYonetimiEkrani extends StatefulWidget {
  final String teamId;
  const EkipYonetimiEkrani({super.key, required this.teamId});

  @override
  State<EkipYonetimiEkrani> createState() => _EkipYonetimiEkraniState();
}

class _EkipYonetimiEkraniState extends State<EkipYonetimiEkrani> {
  Color get _themePrimary => AppTheme.primary(context);
  Color get _themeAccent => AppTheme.accent(context);
  Color get _themeContrastIcon => AppTheme.contrastIcon(context);
  bool _uyelerListesiAcik = false;
  // --- 1. EKİP ADI DEĞİŞTİRME ---
  void _isimDegistirDialog(FirestoreServisi servisi, String mevcutAd) {
    final controller = TextEditingController(text: mevcutAd);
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
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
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
                    colors: [
                      const Color(0xFF0C0E14).withValues(alpha: 0.90),
                      const Color(0xFF040508).withValues(alpha: 0.95),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.6),
                      blurRadius: 30,
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        "Ekip Adını Değiştir",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Standart Input (Şifre olmadığı için direkt TextField kullanıyoruz ama modern stil)
                      TextField(
                        controller: controller,
                        style: const TextStyle(color: Colors.white),
                        decoration: InputDecoration(
                          hintText: "Yeni Ekip Adı",
                          hintStyle: TextStyle(color: Colors.grey[400]),
                          prefixIcon: const Icon(
                            Icons.groups,
                            color: Colors.grey,
                          ),
                          filled: true,
                          fillColor: Colors.white.withValues(alpha: 0.05),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide.none,
                          ),
                        ),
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
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                if (controller.text.trim().isNotEmpty) {
                                  final messenger = ScaffoldMessenger.of(
                                    context,
                                  );
                                  await servisi.ekipAdiniGuncelle(
                                    widget.teamId,
                                    controller.text.trim(),
                                  );
                                  if (mounted && ctx.mounted) {
                                    Navigator.pop(ctx);
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: const Text("Ekip adı güncellendi."),
                                        backgroundColor: _themePrimary,
                                      ),
                                    );
                                  }
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _themePrimary,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: const Text(
                                "Kaydet",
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

  // --- 2. EKİP PAROLASI DEĞİŞTİRME (GÖZ İKONLU) ---
  void _parolaDegistirDialog(
    FirestoreServisi servisi,
    String gercekMevcutParola,
  ) {
    final eskiParolaCtrl = TextEditingController();
    final yeniParolaCtrl = TextEditingController();
    final yeniParolaTekrarCtrl = TextEditingController();
    String hataMesaji = "";

    showGeneralDialog(
      context: context,
      barrierDismissible: true,
      barrierLabel: "Kapat",
      barrierColor: Colors.black.withValues(alpha: 0.65),
      transitionDuration: const Duration(milliseconds: 240),
      transitionBuilder: AnimasyonluDialog.gecisYapici,
      pageBuilder: (ctx, anim1, anim2) {
        return StatefulBuilder(
          builder:
              (context, setDialogState) => Stack(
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
                        color: const Color(0xFF1E1E1E).withValues(alpha: 0.95),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.1),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 20,
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: SingleChildScrollView(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                "Parolayı Değiştir",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 24),

                              // YENİ WIDGET KULLANIMI: GÖZ İKONLU INPUTLAR
                              _BlurryPasswordInput(
                                controller: eskiParolaCtrl,
                                hint: "Mevcut Parola",
                                icon: Icons.lock_outline,
                              ),
                              const SizedBox(height: 12),
                              _BlurryPasswordInput(
                                controller: yeniParolaCtrl,
                                hint: "Yeni Parola",
                                icon: Icons.lock,
                              ),
                              const SizedBox(height: 12),
                              _BlurryPasswordInput(
                                controller: yeniParolaTekrarCtrl,
                                hint: "Yeni Parola (Tekrar)",
                                icon: Icons.lock_reset,
                              ),

                              if (hataMesaji.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 12.0),
                                  child: Text(
                                    hataMesaji,
                                    style: const TextStyle(
                                      color: Colors.redAccent,
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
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
                                  Expanded(
                                    child: ElevatedButton(
                                      onPressed: () async {
                                        if (eskiParolaCtrl.text !=
                                            gercekMevcutParola) {
                                          setDialogState(
                                            () =>
                                                hataMesaji =
                                                    "Mevcut parola yanlış!",
                                          );
                                          return;
                                        }
                                        if (yeniParolaCtrl.text.length < 6) {
                                          setDialogState(
                                            () =>
                                                hataMesaji =
                                                    "Yeni parola en az 6 karakter olmalı.",
                                          );
                                          return;
                                        }
                                        if (yeniParolaCtrl.text !=
                                            yeniParolaTekrarCtrl.text) {
                                          setDialogState(
                                            () =>
                                                hataMesaji =
                                                    "Yeni parolalar uyuşmuyor!",
                                          );
                                          return;
                                        }

                                        final messenger = ScaffoldMessenger.of(
                                          context,
                                        );
                                        await servisi.ekipParolasiniGuncelle(
                                          widget.teamId,
                                          yeniParolaCtrl.text.trim(),
                                        );
                                        if (mounted && ctx.mounted) {
                                          Navigator.pop(ctx);
                                          messenger.showSnackBar(
                                            SnackBar(
                                              content: const Text(
                                                "Ekip parolası başarıyla değiştirildi.",
                                              ),
                                              backgroundColor: _themePrimary,
                                            ),
                                          );
                                        }
                                      },
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: _themePrimary,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 14,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      child: const Text(
                                        "Güncelle",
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
                  ),
                ],
              ),
        );
      },
    );
  }

  // --- BAĞLANTI PAYLAŞMA ---
  Future<void> _baglantiPaylas(
    String ekipAdi,
    String ekipSifresi,
    String ekipId,
  ) async {
    final String deepLink =
        Uri(
          scheme: 'https',
          host: 'emrcore.com',
          path: '/katil',
          queryParameters: {'ad': ekipAdi, 'id': ekipId},
        ).toString();
    final bool isIOS = !kIsWeb && Platform.isIOS;
    final String storeLinks = isIOS
        ? "• App Store: https://apps.apple.com/app/santiye-puantaj-defteri/id6741753947"
        : "• iPhone (App Store): https://apps.apple.com/app/santiye-puantaj-defteri/id6741753947\n"
          "• Android (Google Play): https://play.google.com/store/apps/details?id=com.emircf.santiyepuantaj";
    final String mesaj =
        "🏗️ Şantiye Puantaj Defteri\n\n“$ekipAdi” ekibine katılmak için bağlantıya dokunun:\n$deepLink\n\nUygulama henüz telefonunuzda yüklü değilse:\n$storeLinks";

    Rect? sharePositionOrigin;
    try {
      final box = context.findRenderObject() as RenderBox?;
      if (box != null && box.hasSize) {
        sharePositionOrigin = box.localToGlobal(Offset.zero) & box.size;
      }
    } catch (_) {}

    try {
      await Share.share(
        mesaj,
        subject: "“$ekipAdi” Ekip Daveti",
        sharePositionOrigin: sharePositionOrigin,
      );
    } catch (e) {
      debugPrint("Paylaşım hatası: $e");
    }
  }

  Future<bool> _onayDialoguGoster({
    required String baslik,
    required String mesaj,
    required String onayMetni,
    Color? onayRengi,
  }) async {
    final sonuc = await showGeneralDialog<bool>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Kapat',
      barrierColor: Colors.black.withValues(alpha: 0.8),
      transitionDuration: const Duration(milliseconds: 200),
      pageBuilder: (ctx, anim1, anim2) {
        return Stack(
          children: [
            BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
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
                    colors: [
                      const Color(0xFF0C0E14).withValues(alpha: 0.90),
                      const Color(0xFF040508).withValues(alpha: 0.95),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: Colors.white.withValues(alpha: 0.14),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.6),
                      blurRadius: 30,
                    ),
                  ],
                ),
                child: Material(
                  color: Colors.transparent,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        baslik,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        mesaj,
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.82),
                          fontSize: 15,
                          height: 1.45,
                        ),
                      ),
                      const SizedBox(height: 24),
                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.pop(ctx, false),
                              child: const Text(
                                'İptal',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => Navigator.pop(ctx, true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: onayRengi ?? _themePrimary,
                                padding: const EdgeInsets.symmetric(
                                  vertical: 14,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                              child: Text(
                                onayMetni,
                                style: const TextStyle(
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

    return sonuc ?? false;
  }

  // --- ANA EKRAN YAPISI ---
  @override
  Widget build(BuildContext context) {
    final user = Provider.of<UserModel?>(context, listen: false);
    final firestoreServisi = FirestoreServisi(kullaniciId: user?.uid ?? '');
    final bool isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      backgroundColor:
          isDark ? const Color(0xFF0C1219) : const Color(0xFFF0F7FA),
      appBar: const FloatingLiquidAppBar(
        title: "Ekip Yönetimi",
        showPrivacyButton: false,
      ),
      body: GlassPageSurface(
        preferSoftLightBackground: true,
        child: StreamBuilder<DocumentSnapshot>(
          stream:
              FirebaseFirestore.instance
                  .collection('teams')
                  .doc(widget.teamId)
                  .snapshots(),
          builder: (context, teamSnapshot) {
            if (teamSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (!teamSnapshot.hasData || !teamSnapshot.data!.exists) {
              return const Center(child: Text("Ekip bilgileri bulunamadı."));
            }

            final teamData = teamSnapshot.data!.data() as Map<String, dynamic>;
            final String ekipAdi = teamData['ad'] ?? 'İsimsiz Ekip';
            final String ekipParolasi = teamData['sifre'] ?? 'Yok';
            final String kurucuUid = teamData['kurucu'] ?? '';
            final List<String> yoneticiUidleri = List<String>.from(
              teamData['yoneticiler'] ?? const <String>[],
            );
            final bool isKurucu = user?.uid == kurucuUid;

            return ListView(
              padding: EdgeInsets.fromLTRB(
                16.0,
                FloatingLiquidAppBar.topPadding(context, extra: 4),
                16.0,
                16.0,
              ),
              children: [
                // 1. EKİP BİLGİLERİ KARTI
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppTheme.cardGradient(isDark),
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.cardBorder(isDark), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Ekip Bilgileriniz",
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Divider(),
                        ),
                        _buildEditableRow(
                          context,
                          label: "Ekip Adı:",
                          value: ekipAdi,
                          icon: Icons.groups,
                          canEdit: isKurucu,
                          onEdit:
                              () => _isimDegistirDialog(
                                firestoreServisi,
                                ekipAdi,
                              ),
                          onCopy: () => _copyToClipboard(ekipAdi),
                          isDark: isDark,
                        ),
                        const SizedBox(height: 20),
                        _buildEditableRow(
                          context,
                          label: "Ekip Parolası:",
                          value: ekipParolasi,
                          icon: Icons.lock,
                          canEdit: isKurucu,
                          isPassword: true,
                          onEdit:
                              () => _parolaDegistirDialog(
                                firestoreServisi,
                                ekipParolasi,
                              ),
                          onCopy: () => _copyToClipboard(ekipParolasi),
                          isDark: isDark,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                // 2. PAYLAŞIM KARTI (EKİP DAVETİ)
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppTheme.cardGradient(isDark),
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.cardBorder(isDark),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(20),
                    onTap:
                        () => _baglantiPaylas(
                          ekipAdi,
                          ekipParolasi,
                          widget.teamId,
                        ),
                    child: Padding(
                      padding: const EdgeInsets.all(20.0),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: _themePrimary.withValues(alpha: isDark ? 0.22 : 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.share_rounded,
                              color: _themePrimary,
                              size: 26,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "Ekip Bağlantısını Paylaş",
                                  style: TextStyle(
                                    color: isDark ? Colors.white : const Color(0xFF102A43),
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  "Çalışanları davet et",
                                  style: TextStyle(
                                    color: isDark ? Colors.white70 : const Color(0xFF64748B),
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Icon(
                            Icons.arrow_forward_ios_rounded,
                            color: isDark ? Colors.white60 : Colors.black45,
                            size: 16,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                // 2B. EKİP QR KODU VE QR İLE KATILIM KARTI
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppTheme.cardGradient(isDark),
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: AppTheme.cardBorder(isDark),
                      width: 1.2,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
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
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: _themePrimary.withValues(alpha: isDark ? 0.22 : 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              Icons.qr_code_2_rounded,
                              color: _themePrimary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  "QR ile Hızlı Ekip İşlemleri",
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isDark ? Colors.white : const Color(0xFF102A43),
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  "QR kodu göstererek üye alın veya başka ekibin QR kodunu okutarak katılın.",
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: isDark ? Colors.white70 : const Color(0xFF64748B),
                                    fontSize: 12.5,
                                    height: 1.35,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                final qrLink = QrBaglantiYardimcisi.ekipDavetLinkiUret(
                                  ekipId: widget.teamId,
                                  ekipAdi: ekipAdi,
                                );
                                QrKodGosterModal.goster(
                                  context: context,
                                  baslik: 'Ekip Katılım QR Kodu',
                                  altBaslik: '“$ekipAdi” ekibine anında katılın',
                                  qrVerisi: qrLink,
                                  paylasimMetni:
                                      '🏗️ Şantiye Puantaj Defteri\n\n“$ekipAdi” ekibine katılmak için bağlantıya dokunun:\n$qrLink',
                                  ikon: Icons.groups_rounded,
                                  yonergeler: [
                                    'Katılacak kişi telefonundan Ekip Yönetimi veya Ekibe Katıl ekranında "QR Okut" butonuna dokunur.',
                                    'Bu QR kodu okuttuğunda şifre yazmadan doğrudan “$ekipAdi” ekibine katılım onay ekranı açılır.',
                                    'Onay verdiğinde ekibin şantiye ve puantaj alanına anında dahil olur.',
                                  ],
                                );
                              },
                              icon: Icon(Icons.qr_code_rounded, size: 18, color: _themePrimary),
                              label: const Text(
                                "Ekip QR Göster",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
                                side: BorderSide(color: _themePrimary.withValues(alpha: 0.45)),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () async {
                                final raw = await QrTarayiciEkrani.tara(
                                  context,
                                  baslik: 'Ekip QR Kodu Okut',
                                  altAciklama: 'Katılmak istediğiniz ekibin QR kodunu okutun',
                                  yonergeler: const [
                                    'Ekip yöneticisinin telefonundaki "Ekip QR Göster" ekranındaki kodu okutun.',
                                    'Bir kullanıcının profil QR kodunu okutursanız profil kartı açılır.',
                                  ],
                                );
                                if (raw == null || !mounted || !context.mounted) return;
                                final sonuc = QrBaglantiYardimcisi.cozumle(raw);
                                if (sonuc.tur == QrIcerikTuru.ekipDavet) {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => JoinTeamPage(
                                        ekipAdi: sonuc.ekipAdi ?? 'Ekip Daveti',
                                        ekipId: sonuc.ekipId,
                                        sifre: sonuc.sifre,
                                      ),
                                    ),
                                  );
                                } else if (sonuc.tur == QrIcerikTuru.profil) {
                                  await KullaniciProfilOnizlemeSheet.goster(
                                    context: context,
                                    uid: sonuc.uid,
                                    username: sonuc.username,
                                  );
                                } else {
                                  ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                                    const SnackBar(
                                      content: Text('Geçerli bir ekip veya profil QR kodu okutulmadı.'),
                                      backgroundColor: Colors.orange,
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
                              label: const Text(
                                "QR ile Katıl",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _themePrimary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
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
                const SizedBox(height: 24),
                // 3. ÜYELER KARTI
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: AppTheme.cardGradient(isDark),
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppTheme.cardBorder(isDark), width: 1.2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.05),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(20.0),
                    child: StreamBuilder<List<Map<String, dynamic>>>(
                      stream: firestoreServisi.getEkipUyeleriStream(
                        widget.teamId,
                      ),
                      builder: (_, uyeSnapshot) {
                        final bool yukleniyor = !uyeSnapshot.hasData;
                        final List<Map<String, dynamic>> uyeler =
                            uyeSnapshot.data ?? const <Map<String, dynamic>>[];
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () {
                                setState(() {
                                  _uyelerListesiAcik = !_uyelerListesiAcik;
                                });
                              },
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          "Ekip Üyeleri",
                                          style: Theme.of(
                                            context,
                                          ).textTheme.titleLarge?.copyWith(
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          yukleniyor
                                              ? "Üyeler yükleniyor..."
                                              : "${uyeler.length} kişi",
                                          style: TextStyle(
                                            fontSize: 13,
                                            color:
                                                isDark
                                                    ? Colors.white60
                                                    : Colors.black54,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 6,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          isDark
                                              ? Colors.white.withValues(
                                                alpha: 0.05,
                                              )
                                              : Colors.grey.shade100,
                                      borderRadius: BorderRadius.circular(999),
                                      border: Border.all(
                                        color: Colors.grey.withValues(
                                          alpha: 0.12,
                                        ),
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          _uyelerListesiAcik
                                              ? "Gizle"
                                              : "Göster",
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: _themeContrastIcon,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        AnimatedRotation(
                                          turns: _uyelerListesiAcik ? 0.5 : 0.0,
                                          duration: const Duration(
                                            milliseconds: 220,
                                          ),
                                          curve: Curves.easeOutCubic,
                                          child: Icon(
                                            Icons.keyboard_arrow_down,
                                            color: _themeContrastIcon,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            AnimatedSize(
                              duration: const Duration(milliseconds: 220),
                              curve: Curves.easeOutCubic,
                              alignment: Alignment.topCenter,
                              child:
                                  _uyelerListesiAcik
                                      ? Padding(
                                        padding: const EdgeInsets.only(top: 12),
                                        child:
                                            yukleniyor
                                                ? const Center(
                                                  child:
                                                      CircularProgressIndicator(),
                                                )
                                                : Column(
                                                  children:
                                                      uyeler.map((uye) {
                                                        final bool
                                                        isCurrentUser =
                                                            user?.uid ==
                                                            uye['uid'];
                                                        final bool
                                                        isMemberKurucu =
                                                            uye['uid'] ==
                                                            kurucuUid;
                                                        final bool
                                                        isMemberYonetici =
                                                            yoneticiUidleri
                                                                .contains(
                                                                  uye['uid'],
                                                                );
                                                        return Container(
                                                          margin:
                                                              const EdgeInsets.only(
                                                                bottom: 10,
                                                              ),
                                                          padding:
                                                              const EdgeInsets.all(
                                                                8,
                                                              ),
                                                          decoration: BoxDecoration(
                                                            gradient: LinearGradient(
                                                              begin: Alignment.topLeft,
                                                              end: Alignment.bottomRight,
                                                              colors: AppTheme.cardInsetGradient(isDark),
                                                            ),
                                                            borderRadius:
                                                                BorderRadius.circular(
                                                                  14,
                                                                ),
                                                            border: Border.all(
                                                              color: AppTheme.cardInsetBorder(isDark),
                                                            ),
                                                          ),
                                                          child: ListTile(
                                                            contentPadding:
                                                                const EdgeInsets.symmetric(
                                                                  horizontal: 8,
                                                                ),
                                                            leading: CircleAvatar(
                                                              backgroundColor:
                                                                  _themePrimary,
                                                              child: Text(
                                                                uye['username']
                                                                        .isNotEmpty
                                                                    ? uye['username'][0]
                                                                        .toUpperCase()
                                                                    : '?',
                                                              ),
                                                            ),
                                                            title: Text(
                                                              uye['username'],
                                                              style: const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .bold,
                                                              ),
                                                            ),
                                                            subtitle: Column(
                                                              mainAxisSize:
                                                                  MainAxisSize
                                                                      .min,
                                                              crossAxisAlignment:
                                                                  CrossAxisAlignment
                                                                      .start,
                                                              children: [
                                                                Text(
                                                                  uye['email'],
                                                                  style: TextStyle(
                                                                    fontSize:
                                                                        12,
                                                                    color:
                                                                        Colors
                                                                            .grey[600],
                                                                  ),
                                                                ),
                                                                const SizedBox(
                                                                  height: 6,
                                                                ),
                                                                _buildRoleChip(
                                                                  isDark:
                                                                      isDark,
                                                                  label:
                                                                      isMemberKurucu
                                                                          ? 'Kurucu'
                                                                          : (isMemberYonetici
                                                                              ? 'Yönetici'
                                                                              : 'Üye'),
                                                                  color:
                                                                      isMemberKurucu
                                                                          ? const Color(
                                                                            0xFFF59E0B,
                                                                          )
                                                                          : (isMemberYonetici
                                                                              ? _themeContrastIcon
                                                                              : Colors.grey),
                                                                ),
                                                              ],
                                                            ),
                                                            trailing:
                                                                (isKurucu &&
                                                                        !isCurrentUser)
                                                                    ? Row(
                                                                      mainAxisSize:
                                                                          MainAxisSize
                                                                              .min,
                                                                      children: [
                                                                        if (!isMemberKurucu)
                                                                          IconButton(
                                                                            tooltip:
                                                                                isMemberYonetici
                                                                                    ? 'Yöneticilikten çıkar'
                                                                                    : 'Yönetici yap',
                                                                            icon: Icon(
                                                                              isMemberYonetici
                                                                                  ? Icons.shield_outlined
                                                                                  : Icons.shield_moon_outlined,
                                                                              color:
                                                                                  isMemberYonetici
                                                                                      ? const Color(
                                                                                        0xFFF59E0B,
                                                                                      )
                                                                                      : _themeContrastIcon,
                                                                            ),
                                                                            onPressed: () async {
                                                                              final bool
                                                                              onaylandi = await _onayDialoguGoster(
                                                                                baslik:
                                                                                    isMemberYonetici
                                                                                        ? 'Yöneticilik kaldırılsın mı?'
                                                                                        : 'Yönetici yapılsın mı?',
                                                                                mesaj:
                                                                                    isMemberYonetici
                                                                                        ? "${uye['username']} artık finansal verilere erişemeyen normal üye rolüne dönecek."
                                                                                        : "${uye['username']} ekipte yönetici olacak ve finansal verilere erişebilecek.",
                                                                                onayMetni:
                                                                                    isMemberYonetici
                                                                                        ? 'Kaldır'
                                                                                        : 'Yap',
                                                                                onayRengi:
                                                                                    isMemberYonetici
                                                                                        ? const Color(
                                                                                          0xFFF59E0B,
                                                                                        )
                                                                                        : _themeContrastIcon,
                                                                              );
                                                                              if (!onaylandi) {
                                                                                return;
                                                                              }
                                                                              if (isMemberYonetici) {
                                                                                await firestoreServisi.yoneticiliktenCikar(
                                                                                  widget.teamId,
                                                                                  uye['uid'],
                                                                                );
                                                                                if (mounted) {
                                                                                  ScaffoldMessenger.of(
                                                                                    context,
                                                                                  ).showSnackBar(
                                                                                    SnackBar(
                                                                                      content: Text(
                                                                                        "${uye['username']} artık üye rolünde.",
                                                                                      ),
                                                                                      backgroundColor:
                                                                                          _themePrimary,
                                                                                    ),
                                                                                  );
                                                                                }
                                                                              } else {
                                                                                await firestoreServisi.yoneticiYap(
                                                                                  widget.teamId,
                                                                                  uye['uid'],
                                                                                );
                                                                                if (mounted) {
                                                                                  ScaffoldMessenger.of(
                                                                                    context,
                                                                                  ).showSnackBar(
                                                                                    SnackBar(
                                                                                      content: Text(
                                                                                        "${uye['username']} yönetici yapıldı.",
                                                                                      ),
                                                                                      backgroundColor:
                                                                                          _themePrimary,
                                                                                    ),
                                                                                  );
                                                                                }
                                                                              }
                                                                            },
                                                                          ),
                                                                        if (!isMemberKurucu)
                                                                          IconButton(
                                                                            tooltip:
                                                                                'Üyeyi ekipten çıkar',
                                                                            icon: const Icon(
                                                                              Icons.person_remove_outlined,
                                                                              color:
                                                                                  Colors.redAccent,
                                                                            ),
                                                                            onPressed: () async {
                                                                              final bool
                                                                              onaylandi = await _onayDialoguGoster(
                                                                                baslik:
                                                                                    'Üye ekipten çıkarılsın mı?',
                                                                                mesaj:
                                                                                    "${uye['username']} ekipten kaldırılacak. Bu işlemden sonra ekip verilerine erişemeyecek.",
                                                                                onayMetni:
                                                                                    'Çıkar',
                                                                                onayRengi:
                                                                                    Colors.redAccent,
                                                                              );
                                                                              if (!onaylandi) {
                                                                                return;
                                                                              }
                                                                              await firestoreServisi.uyeyiEkiptenSil(
                                                                                widget.teamId,
                                                                                uye['uid'],
                                                                              );
                                                                              if (mounted) {
                                                                                ScaffoldMessenger.of(
                                                                                  context,
                                                                                ).showSnackBar(
                                                                                  SnackBar(
                                                                                    content: Text(
                                                                                      "${uye['username']} ekipten çıkarıldı.",
                                                                                    ),
                                                                                    backgroundColor:
                                                                                        Colors.redAccent,
                                                                                  ),
                                                                                );
                                                                              }
                                                                            },
                                                                          ),
                                                                      ],
                                                                    )
                                                                    : null,
                                                          ),
                                                        );
                                                      }).toList(),
                                                ),
                                      )
                                      : const SizedBox.shrink(),
                            ),
                          ],
                        );
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 32),

                // Başka Ekibe Geç Butonu
                OutlinedButton.icon(
                  icon: const Icon(Icons.swap_horiz),
                  label: const Text("Başka Ekibe Geç"),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _themePrimary,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    side: BorderSide(color: _themePrimary),
                  ),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const TeamGate()),
                    );
                  },
                ),
                const SizedBox(height: 12),

                if (!isKurucu)
                  ElevatedButton.icon(
                    icon: const Icon(Icons.exit_to_app),
                    label: const Text("Ekipten Ayrıl"),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.red,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () async {
                      await firestoreServisi.ekiptenAyril(
                        widget.teamId,
                        user!.uid,
                      );
                      if (mounted && context.mounted) {
                        Navigator.of(
                          context,
                          rootNavigator: true,
                        ).popUntil((route) => route.isFirst);
                      }
                    },
                  ),
                const SizedBox(height: 20),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildRoleChip({
    required bool isDark,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: isDark ? 0.18 : 0.10),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: color.withValues(alpha: isDark ? 0.26 : 0.16),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }

  Widget _buildEditableRow(
    BuildContext context, {
    required String label,
    required String value,
    required IconData icon,
    required bool canEdit,
    VoidCallback? onEdit,
    VoidCallback? onCopy,
    bool isPassword = false,
    required bool isDark,
  }) {
    return Row(
      children: [
        Icon(icon, color: _themeContrastIcon, size: 28),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(color: Colors.grey, fontSize: 12),
              ),
              Text(
                value,
                style: TextStyle(
                  color: isDark ? Colors.white : Colors.black87,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
        if (canEdit)
          IconButton(
            icon: Icon(Icons.edit, color: _themeContrastIcon),
            onPressed: onEdit,
          ),
        IconButton(
          icon: const Icon(Icons.copy, color: Colors.grey),
          onPressed: onCopy,
        ),
      ],
    );
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text("'$text' kopyalandı.")));
  }
}

// --- YARDIMCI WIDGET: BLUR & GÖZ İKONLU PAROLA GİRİŞİ ---
class _BlurryPasswordInput extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final IconData icon;

  const _BlurryPasswordInput({
    required this.controller,
    required this.hint,
    required this.icon,
  });

  @override
  State<_BlurryPasswordInput> createState() => _BlurryPasswordInputState();
}

class _BlurryPasswordInputState extends State<_BlurryPasswordInput> {
  bool _isObscured = true;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: widget.controller,
      obscureText: _isObscured,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        labelText: widget.hint,
        labelStyle: TextStyle(color: Colors.grey[400]),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        prefixIcon: Icon(widget.icon, color: Colors.grey),
        // GÖZ İKONU BURADA
        suffixIcon: IconButton(
          icon: Icon(
            _isObscured ? Icons.visibility_off : Icons.visibility,
            color: Colors.grey,
          ),
          onPressed: () {
            setState(() {
              _isObscured = !_isObscured;
            });
          },
        ),
      ),
    );
  }
}

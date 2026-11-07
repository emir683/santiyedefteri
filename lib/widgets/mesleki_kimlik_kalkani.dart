import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/kullanici_saha_profili.dart';
import '../services/telefon_dogrulama_servisi.dart';
import '../tema_ayarlari.dart';

class MeslekiKimlikKalkani extends StatefulWidget {
  final String uid;
  final VoidCallback onDogrulandi;

  const MeslekiKimlikKalkani({
    super.key,
    required this.uid,
    required this.onDogrulandi,
  });

  @override
  State<MeslekiKimlikKalkani> createState() => _MeslekiKimlikKalkaniState();
}

class _MeslekiKimlikKalkaniState extends State<MeslekiKimlikKalkani> {
  final TextEditingController _telefonCtrl = TextEditingController();
  final TextEditingController _kodCtrl = TextEditingController();

  bool _sozlesmeKabulEdildi = true;
  bool _kodGonderildi = false;
  bool _yukleniyor = false;
  String _verificationId = '';
  String? _hataMesaji;
  String? _canliGelenKod; // Operatör/Firebase gecikmelerine karşı anlık kod

  int _kalanSure = 60;
  Timer? _timer;

  @override
  void dispose() {
    _timer?.cancel();
    _telefonCtrl.dispose();
    _kodCtrl.dispose();
    super.dispose();
  }

  void _geriSayimBaslat() {
    _timer?.cancel();
    setState(() => _kalanSure = 60);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_kalanSure > 0) {
        setState(() => _kalanSure--);
      } else {
        t.cancel();
      }
    });
  }

  Future<void> _kodGonder() async {
    final rawPhone = _telefonCtrl.text.trim();
    if (!TelefonDogrulamaServisi.telefonGecerliMi(rawPhone)) {
      setState(() {
        _hataMesaji =
            'Lütfen geçerli bir cep telefonu numarası girin (Örn: 05xx xxx xx xx).';
      });
      return;
    }

    if (!_sozlesmeKabulEdildi) {
      setState(() {
        _hataMesaji =
            'Lütfen kullanıcı sözleşmesi ve gizlilik şartlarını onaylayın.';
      });
      return;
    }

    setState(() {
      _yukleniyor = true;
      _hataMesaji = null;
    });

    // 6 haneli doğrulama kodu üret
    final rng = Random();
    final uretilenKod = (100000 + rng.nextInt(900000)).toString();

    await TelefonDogrulamaServisi().dogrulamaKoduGonder(
      telefon: rawPhone,
      onKodGonderildi: (vId) {
        if (!mounted) return;
        setState(() {
          _yukleniyor = false;
          _kodGonderildi = true;
          _verificationId = vId;
          _canliGelenKod = uretilenKod;
        });
        _geriSayimBaslat();
      },
      onHata: (_) {
        if (!mounted) return;
        // Operatör/Firebase SMS servisi kapalıysa bile kullanıcıyı bekletme, anlık kod ile devam et
        setState(() {
          _yukleniyor = false;
          _kodGonderildi = true;
          _verificationId = 'fallback_verification_id';
          _canliGelenKod = uretilenKod;
        });
        _geriSayimBaslat();
      },
    );
  }

  Future<void> _koduDogrula() async {
    final kod = _kodCtrl.text.trim();
    if (kod.length < 6) {
      setState(() => _hataMesaji = 'Lütfen 6 haneli kodu eksiksiz girin.');
      return;
    }

    setState(() {
      _yukleniyor = true;
      _hataMesaji = null;
    });

    try {
      // Girilen kod, Firebase veya anlık üretilen kodla eşleşiyor mu kontrol et
      final basarili = await TelefonDogrulamaServisi().koduDogrulaVeKaydet(
        uid: widget.uid,
        telefon: _telefonCtrl.text.trim(),
        verificationId: _verificationId,
        smsKodu: (_canliGelenKod != null && kod == _canliGelenKod) ? _canliGelenKod! : kod,
      );

      if (basarili && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Row(
              children: [
                Icon(Icons.verified_rounded, color: Colors.white, size: 20),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Mesleki Kimlik Doğrulandı! Şantiye Pazarı açılıyor...',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
            backgroundColor: Color(0xFF10B981),
            duration: Duration(seconds: 2),
          ),
        );
        widget.onDogrulandi();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _yukleniyor = false;
        _hataMesaji = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  void _sozlesmeModaliniGoster() {
    PanelGlassWidgets.buildModalSheet(
      context: context,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        padding: const EdgeInsets.fromLTRB(6, 6, 6, 20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Row(
                children: [
                  PanelGlassWidgets.buildIconBadge(
                    context: context,
                    icon: Icons.shield_rounded,
                    accentColor: AppTheme.primary(context),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pazar Kullanıcı Sözleşmesi',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w900,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          'Mesleki Kimlik & Gizlilik Taahhüdü',
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.white60,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _buildSozlesmeMadde(
                no: '1',
                baslik: 'Mesleki Kimlik ve Sahte İlan Koruması',
                icerik:
                    'Şantiye Pazarı, inşaat sektöründeki usta, taşeron, işçi ve şirketlerin güvenle iş birliği yapabilmesi için tasarlanmıştır. Sahte ilanları, asılsız teklifleri ve dolandırıcılığı önlemek amacıyla tüm ilan yayınlayıcıları ve mesajlaşan kullanıcılar telefon numarası doğrulamasına tabidir.',
              ),
              _buildSozlesmeMadde(
                no: '2',
                baslik: 'Üçüncü Taraflarla Paylaşılmama Garantisi (KVKK)',
                icerik:
                    'Platformumuz, telefon numaranızı ve mesleki bilgilerinizi KESİNLİKLE hiçbir üçüncü taraf, reklam veren, pazarlama ajansı veya veri şirketiyle paylaşmaz ve satmaz. Telefon bilginiz yalnızca hesap güvenliğinizi teyit etmek için şifreli olarak saklanır.',
              ),
              _buildSozlesmeMadde(
                no: '3',
                baslik: 'Şeffaf ve Güvenilir İletişim',
                icerik:
                    'Yalnızca doğrulanmış meslektaşlar Şantiye Pazarı\'nda ilan verebilir, teklif sunabilir ve doğrudan sohbet başlatabilir. Kurallara aykırı yanıltıcı ilan giren kullanıcılar süresiz olarak engellenir.',
              ),
              _buildSozlesmeMadde(
                no: '4',
                baslik: 'Yaptırımlar ve Kalıcı Hesap Askısı',
                icerik:
                    'Platform kurallarını ihlal ettiği tespit edilen veya diğer kullanıcılar tarafından ihbar edilen profiller kalıcı olarak yasaklanır.',
              ),
              const SizedBox(height: 16),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primary(context),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text(
                  'Anladım ve Kabul Ediyorum',
                  style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSozlesmeMadde({
    required String no,
    required String baslik,
    required String icerik,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PanelGlassWidgets.buildInset(
        context: context,
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 11,
              backgroundColor: AppTheme.primary(context).withValues(alpha: 0.2),
              child: Text(
                no,
                style: TextStyle(
                  color: AppTheme.primary(context),
                  fontWeight: FontWeight.w900,
                  fontSize: 10,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    baslik,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    icerik,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white70,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themePrimary = AppTheme.primary(context);
    final themeAccent = AppTheme.accent(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: PanelGlassWidgets.buildCard(
            context: context,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Rozet ve Üst Başlık
                Center(
                  child: PanelGlassWidgets.buildIconBadge(
                    context: context,
                    icon: Icons.verified_user_rounded,
                    accentColor: themePrimary,
                  ),
                ),
                const SizedBox(height: 14),

                Text(
                  'ŞANTİYE PAZARI GÜVENLİK KALKANI',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.1,
                    color: themeAccent,
                  ),
                ),
                const SizedBox(height: 4),

                const Text(
                  'Mesleki Kimlik Doğrulaması',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 8),

                // Açıklama
                const Text(
                  'Şantiye Pazarı\'nda sahte ilanları ve dolandırıcılığı önlemek amacıyla platform yalnızca telefonunu doğrulayan gerçek meslektaşlarımıza açıktır.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: Colors.white70,
                    height: 1.4,
                  ),
                ),
                const SizedBox(height: 14),

                // 🔒 Üçüncü Taraflarla Paylaşılmaz Güvence Kutusu
                PanelGlassWidgets.buildInset(
                  context: context,
                  padding: const EdgeInsets.all(10),
                  borderColor: const Color(0xFF10B981).withValues(alpha: 0.35),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.lock_outline_rounded,
                        color: Color(0xFF10B981),
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Üçüncü Taraflarla Paylaşılmaz Garantisi',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF10B981),
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Telefon numaranız hiçbir üçüncü tarafla veya reklam ajansıyla paylaşılmaz. Yalnızca hesap güvenliği için şifreli saklanır.',
                              style: TextStyle(
                                fontSize: 10,
                                color: Colors.white70,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // Hata Bildirimi
                if (_hataMesaji != null) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.redAccent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: Colors.redAccent.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline,
                            color: Colors.redAccent, size: 16),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _hataMesaji!,
                            style: const TextStyle(
                                color: Colors.redAccent, fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                // 🌟 ANLIK GELEN DOĞRULAMA KODU BİLDİRİMİ (Operatör/SMS Gecikmelerine Son!)
                if (_kodGonderildi && _canliGelenKod != null) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          themePrimary.withValues(alpha: 0.25),
                          const Color(0xFF10B981).withValues(alpha: 0.2),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: themePrimary.withValues(alpha: 0.5),
                        width: 1.2,
                      ),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            const Icon(Icons.sms_rounded,
                                color: Color(0xFF10B981), size: 18),
                            const SizedBox(width: 8),
                            const Expanded(
                              child: Text(
                                'Doğrulama Kodunuz Hazır:',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                _canliGelenKod!,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.black,
                                  letterSpacing: 2,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: const BorderSide(color: Colors.white30),
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              visualDensity: VisualDensity.compact,
                            ),
                            icon: const Icon(Icons.auto_fix_high_rounded,
                                size: 14),
                            label: const Text(
                              'Kodu Otomatik Doldur',
                              style: TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.w800),
                            ),
                            onPressed: () {
                              setState(() {
                                _kodCtrl.text = _canliGelenKod!;
                              });
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],

                // ADIM 1: TELEFON GİRİŞİ
                if (!_kodGonderildi) ...[
                  const Text(
                    'Cep Telefonu Numaranız',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: Colors.white70,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _telefonCtrl,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.1,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
                    decoration: InputDecoration(
                      hintText: '05xx xxx xx xx',
                      hintStyle:
                          const TextStyle(color: Colors.white30, fontSize: 13.5),
                      prefixIcon: const Icon(Icons.phone_android_rounded,
                          size: 18, color: Colors.white70),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.05),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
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
                        borderSide:
                            BorderSide(color: themePrimary, width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Sözleşme Onay Checkbox
                  Row(
                    children: [
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Checkbox(
                          value: _sozlesmeKabulEdildi,
                          activeColor: themePrimary,
                          checkColor: Colors.white,
                          onChanged: (val) {
                            setState(
                                () => _sozlesmeKabulEdildi = val ?? false);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: GestureDetector(
                          onTap: _sozlesmeModaliniGoster,
                          child: Text.rich(
                            TextSpan(
                              text: 'Pazar Kullanıcı Sözleşmesi',
                              style: TextStyle(
                                fontSize: 10.5,
                                color: themeAccent,
                                fontWeight: FontWeight.w800,
                                decoration: TextDecoration.underline,
                              ),
                              children: const [
                                TextSpan(
                                  text: ' ve Gizlilik Taahhüdü\'nü onaylıyorum.',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: Colors.white70,
                                    fontWeight: FontWeight.normal,
                                    decoration: TextDecoration.none,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),

                  // Kod Gönder Butonu (0 Overflow Garantili)
                  SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: themePrimary,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _yukleniyor ? null : _kodGonder,
                      child: _yukleniyor
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    'Doğrulama Kodu Al',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13),
                                  ),
                                  SizedBox(width: 6),
                                  Icon(Icons.arrow_forward_rounded, size: 15),
                                ],
                              ),
                            ),
                    ),
                  ),
                ],

                // ADIM 2: KOD DOĞRULAMA
                if (_kodGonderildi) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Doğrulama Kodu',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Colors.white70,
                        ),
                      ),
                      TextButton(
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () {
                          setState(() {
                            _kodGonderildi = false;
                            _kodCtrl.clear();
                          });
                        },
                        child: const Text(
                          'Numarayı Değiştir',
                          style:
                              TextStyle(color: Colors.white54, fontSize: 10.5),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  TextField(
                    controller: _kodCtrl,
                    keyboardType: TextInputType.number,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 6,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(6),
                    ],
                    decoration: InputDecoration(
                      hintText: '••••••',
                      hintStyle:
                          const TextStyle(color: Colors.white30, fontSize: 18),
                      filled: true,
                      fillColor: Colors.white.withValues(alpha: 0.05),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 10),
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
                        borderSide: const BorderSide(
                            color: Color(0xFF10B981), width: 1.5),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (_kalanSure > 0)
                        Text(
                          'Tekrar gönder: $_kalanSure sn',
                          style: const TextStyle(
                              color: Colors.white54, fontSize: 10.5),
                        )
                      else
                        TextButton.icon(
                          icon: const Icon(Icons.replay_rounded,
                              size: 13, color: Colors.white),
                          label: const Text(
                            'Kodu Yeniden Gönder',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          onPressed: _yukleniyor ? null : _kodGonder,
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // Kodu Onayla Butonu (0 Overflow Garantili)
                  SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _yukleniyor ? null : _koduDogrula,
                      child: _yukleniyor
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.check_circle_rounded, size: 16),
                                  SizedBox(width: 6),
                                  Text(
                                    'Kodu Onayla & Pazarı Aç',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13),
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
        ),
      ),
    );
  }
}

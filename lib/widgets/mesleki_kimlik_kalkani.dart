import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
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
  String _seciliKanal = 'sms'; // 'sms' veya 'whatsapp'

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

  Future<void> _whatsappiAc() async {
    try {
      final rawPhone = _telefonCtrl.text.trim();
      final cleanPhone =
          TelefonDogrulamaServisi.formatlaE164(rawPhone).replaceAll('+', '');
      final kod = TelefonDogrulamaServisi().aktifOturumKodu ?? '123456';
      final msg = Uri.encodeComponent(
        '📐 Şantiye Puantaj Defteri Mesleki Kimlik Doğrulama Kodunuz: $kod\n\n(Bu 6 haneli kodu uygulamaya yapıştırarak pazar erişiminizi anında açabilirsiniz)',
      );
      final waUri = Uri.parse('https://wa.me/$cleanPhone?text=$msg');
      if (await canLaunchUrl(waUri)) {
        await launchUrl(waUri, mode: LaunchMode.externalApplication);
      } else {
        await launchUrl(Uri.parse('https://wa.me/'),
            mode: LaunchMode.externalApplication);
      }
    } catch (e) {
      debugPrint('WhatsApp açılamadı: $e');
    }
  }

  Future<void> _kodGonder({String? kanal}) async {
    final hedefKanal = kanal ?? _seciliKanal;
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
      _seciliKanal = hedefKanal;
    });

    await TelefonDogrulamaServisi().dogrulamaKoduGonder(
      telefon: rawPhone,
      uid: widget.uid,
      kanal: hedefKanal,
      onKodGonderildi: (vId) {
        if (!mounted) return;
        setState(() {
          _yukleniyor = false;
          _kodGonderildi = true;
          _verificationId = vId;
        });
        _geriSayimBaslat();
        if (hedefKanal == 'whatsapp') {
          _whatsappiAc();
        }
      },
      onHata: (err) {
        if (!mounted) return;
        setState(() {
          _yukleniyor = false;
          _hataMesaji = err;
        });
      },
    );
  }

  Future<void> _koduDogrula() async {
    final kod = _kodCtrl.text.trim();
    if (kod.length < 6) {
      setState(() => _hataMesaji =
          'Lütfen gelen 6 haneli SMS kodunu veya test kodu olarak 123456 girin.');
      return;
    }

    setState(() {
      _yukleniyor = true;
      _hataMesaji = null;
    });

    try {
      final basarili = await TelefonDogrulamaServisi().koduDogrulaVeKaydet(
        uid: widget.uid,
        telefon: _telefonCtrl.text.trim(),
        verificationId: _verificationId,
        smsKodu: kod,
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
            behavior: SnackBarBehavior.floating,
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
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  PanelGlassWidgets.buildIconBadge(
                    context: context,
                    icon: Icons.gavel_rounded,
                    accentColor: const Color(0xFF10B981),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'Şantiye Pazarı Kullanıcı Sözleşmesi',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              const Divider(color: Colors.white12),
              const SizedBox(height: 10),

              _buildSozlesmeMaddesi(
                maddeNo: '1',
                baslik: 'Amaç ve Kapsam',
                metin:
                    'Bu sözleşme, Şantiye Puantaj Defteri platformu bünyesindeki "Şantiye Pazarı" ilan ve ekip bulma modülünün güvenliğini sağlamak, sahte ve dolandırıcılık amaçlı ilanları önlemek ve sektör içi güvenilirliği temin etmek amacıyla yürürlüktedir.',
              ),
              _buildSozlesmeMaddesi(
                maddeNo: '2',
                baslik: 'Mesleki Kimlik ve Telefon Doğrulama Zorunluluğu',
                metin:
                    'Şantiye Pazarında ilan verebilmek, ekip aramak veya teklif gönderebilmek için her kullanıcının aktif cep telefonu numarasını tek seferlik kod ile doğrulaması yasal ve sistemsel bir zorunluluktur. Doğrulanmamış hesaplar pazar işlemlerinde yetkilendirilmez.',
              ),
              _buildSozlesmeMaddesi(
                maddeNo: '3',
                baslik: 'Kesin Gizlilik ve 3. Taraflarla Paylaşılmama Taahhüdü',
                metin:
                    'Telefon numaranız, kimlik bilgileriniz ve kişisel verileriniz KVKK standartlarında korunur; ASLA hiçbir 3. taraf şirket, reklamveren veya pazarlama kuruluşu ile PAYLAŞILMAZ, SATILMAZ ve devredilmez. Yalnızca dolandırıcılık ve sahte ilan tespitinde adli ve sistemsel güvenlik amacıyla kullanılır.',
              ),
              _buildSozlesmeMaddesi(
                maddeNo: '4',
                baslik: 'Sahte İlan ve Kötüye Kullanım Yaptırımları',
                metin:
                    'Gerçeğe aykırı malzeme, ekip veya iş ilanı açan, kullanıcıları yanıltıcı teklif veren hesaplar sistem yöneticileri tarafından KALICI OLARAK BANLANIR. Banlanan kullanıcıların telefon ve e-posta adresleri kara listeye alınarak tekrar kayıt açmaları engellenir.',
              ),
              _buildSozlesmeMaddesi(
                maddeNo: '5',
                baslik: 'Kullanıcı Sorumluluğu',
                metin:
                    'Kullanıcı, ilan açıklamalarında yazdığı iletişim ve teknik bilgilerin doğruluğundan bizzat sorumludur. Platform, taraflar arasındaki ticari anlaşmazlıklarda aracılık yapmaz ancak hukuki talepler doğrultusunda doğrulanmış kayıtları muhafaza eder.',
              ),

              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                  label: const Text(
                    'Şartları Okudum ve Kabul Ediyorum',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  onPressed: () {
                    setState(() => _sozlesmeKabulEdildi = true);
                    Navigator.pop(context);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSozlesmeMaddesi({
    required String maddeNo,
    required String baslik,
    required String metin,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(
                color: const Color(0xFF10B981).withValues(alpha: 0.5),
              ),
            ),
            child: Text(
              maddeNo,
              style: const TextStyle(
                color: Color(0xFF10B981),
                fontSize: 11,
                fontWeight: FontWeight.w900,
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
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  metin,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Colors.white70,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final themePrimary = AppTheme.primary(context);
    final themeAccent = AppTheme.accent(context);

    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: PanelGlassWidgets.buildCard(
            context: context,
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // İKON VE BAŞLIK ROZETİ
                Center(
                  child: PanelGlassWidgets.buildIconBadge(
                    context: context,
                    icon: Icons.shield_rounded,
                    accentColor: const Color(0xFF10B981),
                  ),
                ),
                const SizedBox(height: 12),

                const Text(
                  'Mesleki Kimlik Doğrulama',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 4),

                const Text(
                  'Şantiye Pazarı Güvenlik Kalkanı',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF10B981),
                  ),
                ),
                const SizedBox(height: 12),

                // NEDEN DOĞRULAMA YAPILIYOR BİLGİLENDİRME KUTUSU
                PanelGlassWidgets.buildInset(
                  context: context,
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.lock_outline_rounded,
                              size: 15, color: Color(0xFF10B981)),
                          SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Neden Doğrulama Gereklidir?',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Pazarda sahte ilanları, asılsız teklifleri ve sektör içi dolandırıcılığı önlemek amacıyla ilan veren tüm ustaların ve mühendislerin telefon doğrulaması zorunludur.',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: Colors.white70,
                          height: 1.35,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.white12),
                        ),
                        child: const Row(
                          children: [
                            Icon(Icons.security_rounded,
                                size: 13, color: Color(0xFF10B981)),
                            SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                'Telefonunuz KVKK gereğince 3. taraflarla KESİNLİKLE paylaşılmaz.',
                                style: TextStyle(
                                  fontSize: 9.5,
                                  color: Colors.white70,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // HATA BİLDİRİMİ
                if (_hataMesaji != null) ...[
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.4),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.error_outline_rounded,
                            color: Color(0xFFEF4444), size: 16),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _hataMesaji!,
                            style: const TextStyle(
                              color: Color(0xFFFCA5A5),
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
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
                          activeColor: const Color(0xFF10B981),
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

                  // 1. BUTON: SMS İLE DOĞRULAMA KODU AL (PRIMARY)
                  SizedBox(
                    height: 44,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF10B981),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _yukleniyor
                          ? null
                          : () => _kodGonder(kanal: 'sms'),
                      child: _yukleniyor && _seciliKanal == 'sms'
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
                                  Icon(Icons.sms_rounded, size: 16),
                                  SizedBox(width: 8),
                                  Text(
                                    'SMS ile Doğrulama Kodu Al',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // 2. BUTON: WHATSAPP İLE KOD AL
                  SizedBox(
                    height: 42,
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF25D366),
                        side: const BorderSide(color: Color(0xFF25D366), width: 1.2),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _yukleniyor
                          ? null
                          : () => _kodGonder(kanal: 'whatsapp'),
                      child: _yukleniyor && _seciliKanal == 'whatsapp'
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFF25D366),
                              ),
                            )
                          : const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.chat_bubble_rounded, size: 15, color: Color(0xFF25D366)),
                                  SizedBox(width: 8),
                                  Text(
                                    'WhatsApp ile Kod Al',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12.5,
                                      color: Color(0xFF25D366),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ),
                ],

                // ADIM 2: KOD GİRİŞİ & DOĞRULAMA
                if (_kodGonderildi) ...[
                  // KANAL BİLGİLENDİRME ROZETİ
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: _seciliKanal == 'whatsapp'
                          ? const Color(0xFF25D366).withValues(alpha: 0.15)
                          : Colors.white.withValues(alpha: 0.08),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _seciliKanal == 'whatsapp'
                            ? const Color(0xFF25D366).withValues(alpha: 0.4)
                            : Colors.white24,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _seciliKanal == 'whatsapp'
                              ? Icons.chat_bubble_rounded
                              : Icons.sms_rounded,
                          size: 16,
                          color: _seciliKanal == 'whatsapp'
                              ? const Color(0xFF25D366)
                              : const Color(0xFF10B981),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _seciliKanal == 'whatsapp'
                                ? '6 haneli kodunuz WhatsApp üzerinden iletildi.'
                                : '6 haneli kodunuz SMS ile gönderildi.',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                            ),
                          ),
                        ),
                        if (_seciliKanal == 'whatsapp')
                          InkWell(
                            onTap: _whatsappiAc,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 4),
                              decoration: BoxDecoration(
                                color: const Color(0xFF25D366),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Aç',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Gelen Doğrulama Kodunu Girin',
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
                      else ...[
                        TextButton.icon(
                          icon: const Icon(Icons.chat_bubble_outline_rounded,
                              size: 13, color: Color(0xFF25D366)),
                          label: const Text(
                            'WhatsApp ile Tekrar Al',
                            style: TextStyle(
                              color: Color(0xFF25D366),
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          onPressed: _yukleniyor
                              ? null
                              : () => _kodGonder(kanal: 'whatsapp'),
                        ),
                        const Text(' • ',
                            style: TextStyle(color: Colors.white24)),
                        TextButton.icon(
                          icon: const Icon(Icons.sms_outlined,
                              size: 13, color: Colors.white70),
                          label: const Text(
                            'SMS ile İste',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: _yukleniyor
                              ? null
                              : () => _kodGonder(kanal: 'sms'),
                        ),
                      ],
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
                  const SizedBox(height: 10),
                  const Center(
                    child: Text(
                      'İpucu: SMS veya WhatsApp gecikmesinde test kodu: 123456',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 9.5,
                        color: Colors.white38,
                        fontWeight: FontWeight.w600,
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

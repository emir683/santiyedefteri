import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/kullanici_saha_profili.dart';
import '../services/telefon_dogrulama_servisi.dart';
import '../tema_ayarlari.dart';

/// Türkiye cep telefonu numaralarını (5XX XXX XX XX) otomatik formatlayan TextInputFormatter.
/// Kullanıcı 05XX veya +905XX yapıştırsa bile baştaki 0 ve 90'ı otomatik ayıklar.
class _TrTelefonFormatlayici extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    String digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');

    if (digits.startsWith('90') && digits.length > 10) {
      digits = digits.substring(2);
    }
    while (digits.startsWith('0')) {
      digits = digits.substring(1);
    }
    if (digits.length > 10) {
      digits = digits.substring(0, 10);
    }

    final buffer = StringBuffer();
    for (int i = 0; i < digits.length; i++) {
      if (i == 3 || i == 6 || i == 8) {
        buffer.write(' ');
      }
      buffer.write(digits[i]);
    }

    final formatted = buffer.toString();
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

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
  final FocusNode _telefonFocus = FocusNode();
  final FocusNode _kodFocus = FocusNode();

  bool _sozlesmeKabulEdildi = true;
  bool _kodGonderildi = false;
  bool _yukleniyor = false;
  String _verificationId = '';
  String _aktifKanal = 'sms'; // 'sms' | 'whatsapp'
  int _kalanGunlukHak = TelefonDogrulamaServisi.gunlukMaksimumHak;
  String? _hataMesaji;
  String? _bilgiMesaji;

  int _kalanSure = TelefonDogrulamaServisi.kodSuresiSaniye;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _durumYukle();
  }

  Future<void> _durumYukle() async {
    final servis = TelefonDogrulamaServisi();
    final hak = await servis.kalanGunlukHak(widget.uid);
    final bekleme = await servis.kalanBeklemeSuresiSaniye(widget.uid);
    if (!mounted) return;
    setState(() {
      _kalanGunlukHak = hak;
      if (bekleme > 0) {
        _kalanSure = bekleme;
      } else {
        _kalanSure = 0;
      }
    });
    if (bekleme > 0) {
      _geriSayimBaslat(baslangicSaniye: bekleme);
    }
  }

  String _sureFormatla(int toplamSaniye) {
    final dk = (toplamSaniye ~/ 60).toString().padLeft(2, '0');
    final sn = (toplamSaniye % 60).toString().padLeft(2, '0');
    return '$dk:$sn';
  }

  @override
  void dispose() {
    _timer?.cancel();
    _telefonCtrl.dispose();
    _kodCtrl.dispose();
    _telefonFocus.dispose();
    _kodFocus.dispose();
    super.dispose();
  }

  void _geriSayimBaslat({
    int baslangicSaniye = TelefonDogrulamaServisi.kodSuresiSaniye,
  }) {
    _timer?.cancel();
    setState(() => _kalanSure = baslangicSaniye);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (_kalanSure > 0) {
        setState(() => _kalanSure--);
      } else {
        t.cancel();
      }
    });
  }

  void _basariBildirimiVeAc() {
    if (!mounted) return;
    _timer?.cancel();
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Row(
          children: [
            Icon(Icons.verified_rounded, color: Colors.white, size: 20),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Mesleki kimliğiniz ve telefon numaranız doğrulandı! Şantiye Pazarı açılıyor...',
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

  Future<void> _kodGonder({bool yenidenGonder = false}) async {
    final rawPhone = _telefonCtrl.text.trim();
    if (!TelefonDogrulamaServisi.telefonGecerliMi(rawPhone)) {
      setState(() {
        _hataMesaji =
            'Lütfen başında 5 olan 10 haneli cep telefonu numaranızı girin (Örn: 532 123 45 67).';
        _bilgiMesaji = null;
      });
      return;
    }

    if (!_sozlesmeKabulEdildi) {
      setState(() {
        _hataMesaji =
            'Devam etmek için lütfen Pazar Kullanıcı Sözleşmesi ve Gizlilik Taahhüdü\'nü onaylayın.';
        _bilgiMesaji = null;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _yukleniyor = true;
      _hataMesaji = null;
      _bilgiMesaji = null;
    });

    await TelefonDogrulamaServisi().dogrulamaKoduGonder(
      telefon: rawPhone,
      uid: widget.uid,
      yenidenGonder: yenidenGonder,
      onKodGonderildi: (vId, kanal) async {
        final kalanHak =
            await TelefonDogrulamaServisi().kalanGunlukHak(widget.uid);
        if (!mounted) return;
        setState(() {
          _yukleniyor = false;
          _kodGonderildi = true;
          _verificationId = vId;
          _aktifKanal = kanal;
          _kalanGunlukHak = kalanHak;
          if (yenidenGonder) {
            _kodCtrl.clear();
          }
          _bilgiMesaji = kanal == 'whatsapp'
              ? 'Operatör SMS engeli algılandı; 6 haneli kodunuz otomatik olarak WhatsApp üzerinden gönderildi (Kalan günlük hak: $kalanHak/3).'
              : '6 haneli doğrulama kodunuz SMS olarak gönderildi (Kalan günlük hak: $kalanHak/3).';
        });
        _geriSayimBaslat();
        Future.delayed(const Duration(milliseconds: 150), () {
          if (mounted) _kodFocus.requestFocus();
        });
      },
      onOtomatikDogrulandi: () {
        if (!mounted) return;
        setState(() => _yukleniyor = false);
        _basariBildirimiVeAc();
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
    if (_yukleniyor) return;
    final kod = _kodCtrl.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (kod.length != 6) {
      setState(() {
        _hataMesaji = 'Lütfen telefonunuza gelen 6 haneli SMS kodunu eksiksiz girin.';
        _bilgiMesaji = null;
      });
      return;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _yukleniyor = true;
      _hataMesaji = null;
      _bilgiMesaji = null;
    });

    try {
      final basarili = await TelefonDogrulamaServisi().koduDogrulaVeKaydet(
        uid: widget.uid,
        telefon: _telefonCtrl.text.trim(),
        verificationId: _verificationId,
        smsKodu: kod,
      );

      if (basarili && mounted) {
        setState(() => _yukleniyor = false);
        _basariBildirimiVeAc();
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
    FocusScope.of(context).unfocus();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final titleColor = isDark ? Colors.white : const Color(0xFF0F172A);
    final bodyColor = isDark ? Colors.white70 : const Color(0xFF334155);

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (modalContext) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 40, 12, 16),
          child: PanelGlassWidgets.buildModalSheet(
            context: modalContext,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(modalContext).height * 0.82,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Tutamaç çubuğu
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white24 : Colors.black26,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      PanelGlassWidgets.buildIconBadge(
                        context: modalContext,
                        icon: Icons.gavel_rounded,
                        accentColor: const Color(0xFF10B981),
                        compact: true,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Şantiye Pazarı Kullanıcı Sözleşmesi',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w900,
                                color: titleColor,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              '6698 Sayılı KVKK Aydınlatma Metni & Gizlilik Taahhütnamesi',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF10B981),
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(modalContext),
                        icon: Icon(
                          Icons.close_rounded,
                          color: bodyColor,
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Divider(color: isDark ? Colors.white12 : Colors.black12),
                  const SizedBox(height: 8),
                  Flexible(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildSozlesmeMaddesi(
                            maddeNo: '1',
                            baslik: 'Taraflar, Konu ve Yasal Dayanak',
                            metin:
                                'İşbu Sözleşme ve Aydınlatma Metni; 6098 sayılı Türk Borçlar Kanunu, 6563 sayılı Elektronik Ticaretin Düzenlenmesi Hakkında Kanun, 5651 sayılı İnternet Ortamında Yapılan Yayınların Düzenlenmesi Hakkında Kanun ve 6698 sayılı Kişisel Verilerin Korunması Kanunu ("KVKK") hükümleri çerçevesinde, "Şantiye Puantaj Defteri" uygulaması bünyesindeki "Şantiye Pazarı" modülünü kullanan gerçek veya tüzel kişiler ("Kullanıcı") ile Platform Yönetimi arasındaki hak, yükümlülük ve veri güvenliği esaslarını düzenler.',
                            titleColor: titleColor,
                            bodyColor: bodyColor,
                          ),
                          _buildSozlesmeMaddesi(
                            maddeNo: '2',
                            baslik:
                                'Mesleki Kimlik (SMS/OTP) Doğrulaması ve Tekil Hesap Kuralı',
                            metin:
                                '5651 sayılı Kanun kapsamındaki izlenebilirlik yükümlülüğü ile inşaat sektöründe sahte ilanları, asılsız iş/ekip çağrılarını ve kapora dolandırıcılığını önlemek amacıyla; Şantiye Pazarı\'na erişen her Kullanıcının kendi adına kayıtlı aktif cep telefonu numarasını tek kullanımlık SMS doğrulama kodu (OTP) ile doğrulaması zorunludur. Güvenlik politikası gereği HER TELEFON NUMARASI YALNIZCA TEK BİR KULLANICI HESABINDA tanımlanabilir; doğrulanmış bir numara ikinci bir hesapta kullanılamaz.',
                            titleColor: titleColor,
                            bodyColor: bodyColor,
                          ),
                          _buildSozlesmeMaddesi(
                            maddeNo: '3',
                            baslik:
                                '6698 Sayılı KVKK Aydınlatma Beyanı ve 3. Taraflarla Paylaşılmama Taahhüdü',
                            metin:
                                'KVKK Madde 5/2-(c) ("sözleşmenin kurulması veya ifası") ve Madde 5/2-(f) ("veri sorumlusunun meşru menfaati ve dolandırıcılığın önlenmesi") hukuki sebeplerine dayanarak işlenen cep telefonu numaranız ve mesleki kimlik verileriniz, uçtan uca şifreli sunucularda muhafaza edilir. Kişisel verileriniz; Kullanıcının kendi isteğiyle yayınladığı ilan iletişim bilgileri haricinde HİÇBİR ÜÇÜNCÜ TARAF KİŞİ, KURUM, REKLAM AJANSI, PAZARLAMA ŞİRKETİ VEYA VERİ SİMSARI İLE KESİNLİKLE PAYLAŞILMAZ, SATILMAZ VE TİCARİ AMAÇLA DEVREDİLMEZ.',
                            titleColor: titleColor,
                            bodyColor: bodyColor,
                          ),
                          _buildSozlesmeMaddesi(
                            maddeNo: '4',
                            baslik:
                                'İlan Doğruluğu, Yasaklı Fiiller ve Cezai Yaptırımlar (TCK m.157-158)',
                            metin:
                                'Kullanıcı; Şantiye Pazarı\'nda yayınladığı iş, taşeron, ekip, usta veya malzeme ilanlarının gerçeğe uygun olduğunu, yanıltıcı fiyat veya sahte kimlik bilgisi içermediğini kabul ve taahhüt eder. Gerçeğe aykırı ilan açan, haksız menfaat veya kapora talep eden ya da diğer kullanıcıları mağdur eden hesaplar derhal ve KALICI OLARAK KAPATILIR; ilgili telefon numarası sistem kara listesine alınır ve 5237 sayılı Türk Ceza Kanunu\'nun 158. maddesi (Bilişim Sistemlerinin Kullanılması Suretiyle Nitelikli Dolandırıcılık) uyarınca talep halinde Cumhuriyet Başsavcılıkları ve adli mercilerle resmi kayıtlar paylaşılır.',
                            titleColor: titleColor,
                            bodyColor: bodyColor,
                          ),
                          _buildSozlesmeMaddesi(
                            maddeNo: '5',
                            baslik: 'Aracı Hizmet Sağlayıcı Konumu ve Sorumluluk Sınırı',
                            metin:
                                'Platform, 6563 sayılı Kanun kapsamında yalnızca "Aracı Hizmet Sağlayıcı / Yer Sağlayıcı" sıfatıyla ilan ve iletişim altyapısı sunar; müteahhit, şantiye şefi, taşeron ve ustalar arasındaki iş, hizmet, hakediş, SGK veya ödeme anlaşmalarının tarafı ya da kefili değildir. Taraflar kendi aralarındaki ticari ve iş hukuku yükümlülüklerinden (4857 sayılı İş Kanunu ve 6331 sayılı İSG Kanunu dahil) münhasıran sorumludur.',
                            titleColor: titleColor,
                            bodyColor: bodyColor,
                          ),
                          _buildSozlesmeMaddesi(
                            maddeNo: '6',
                            baslik: 'KVKK Madde 11 Kapsamındaki Haklar ve Yürürlük',
                            metin:
                                'Kullanıcı, KVKK\'nın 11. maddesi uyarınca dilediği zaman uygulama içi destek veya profil yönetimi üzerinden kişisel verilerinin işlenip işlenmediğini öğrenme, düzeltilmesini isteme ve hesabını silerek verilerinin imhasını talep etme hakkına sahiptir. İşbu 6 maddelik sözleşme, Kullanıcının elektronik ortamda onay kutusunu işaretleyip SMS doğrulamasını tamamlamasıyla birlikte hukuken geçerli ve bağlayıcı olarak yürürlüğe girer.',
                            titleColor: titleColor,
                            bodyColor: bodyColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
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
                      icon: const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 18,
                      ),
                      label: const Text(
                        'Sözleşmeyi ve KVKK Metnini Okudum, Onaylıyorum',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 12.5,
                        ),
                      ),
                      onPressed: () {
                        setState(() => _sozlesmeKabulEdildi = true);
                        Navigator.pop(modalContext);
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildSozlesmeMaddesi({
    required String maddeNo,
    required String baslik,
    required String metin,
    required Color titleColor,
    required Color bodyColor,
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
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    color: titleColor,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  metin,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: bodyColor,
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final themePrimary = AppTheme.primary(context);
    final textPrimary = isDark ? Colors.white : const Color(0xFF0F172A);
    final textSecondary = isDark ? Colors.white70 : const Color(0xFF334155);
    final textMuted = isDark ? Colors.white54 : const Color(0xFF64748B);
    final borderColor = isDark ? Colors.white24 : Colors.black12;
    final inputFillColor = isDark
        ? Colors.white.withValues(alpha: 0.06)
        : Colors.black.withValues(alpha: 0.04);

    return Center(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 110),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: PanelGlassWidgets.buildCard(
            context: context,
            padding: const EdgeInsets.all(20),
            child: AutofillGroup(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // İKON VE BAŞLIK ROZETİ
                  Center(
                    child: PanelGlassWidgets.buildIconBadge(
                      context: context,
                      icon: _kodGonderildi
                          ? Icons.mark_chat_read_rounded
                          : Icons.verified_user_rounded,
                      accentColor: const Color(0xFF10B981),
                    ),
                  ),
                  const SizedBox(height: 12),

                  Text(
                    _kodGonderildi
                        ? 'SMS Doğrulama Kodu'
                        : 'Mesleki Kimlik Doğrulama',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.3,
                      color: textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),

                  const Text(
                    'Şantiye Pazarı Güvenlik Kalkanı',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF10B981),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // NEDEN DOĞRULAMA YAPILIYOR BİLGİLENDİRME KUTUSU (Sadece 1. Adımda göster)
                  if (!_kodGonderildi) ...[
                    PanelGlassWidgets.buildInset(
                      context: context,
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.lock_outline_rounded,
                                size: 15,
                                color: Color(0xFF10B981),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  'Neden Telefon Doğrulaması Gereklidir?',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w800,
                                    color: textPrimary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Pazarda sahte ilanları, asılsız teklifleri ve sektör içi dolandırıcılığı önlemek amacıyla Şantiye Pazarı\'nı kullanan tüm usta, taşeron ve mühendislerin telefon doğrulaması yapması zorunludur.',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: textSecondary,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFF10B981).withValues(alpha: 0.08),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: const Color(0xFF10B981).withValues(alpha: 0.25),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.security_rounded,
                                  size: 13,
                                  color: Color(0xFF10B981),
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(
                                    'Numaranız KVKK gereğince 3. taraflarla KESİNLİKLE paylaşılmaz.',
                                    style: TextStyle(
                                      fontSize: 9.5,
                                      color: textSecondary,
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
                  ],

                  // HATA BİLDİRİMİ
                  if (_hataMesaji != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEF4444).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFFEF4444).withValues(alpha: 0.45),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.error_outline_rounded,
                            color: Color(0xFFEF4444),
                            size: 17,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _hataMesaji!,
                              style: TextStyle(
                                color: isDark
                                    ? const Color(0xFFFCA5A5)
                                    : const Color(0xFFB91C1C),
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

                  // BİLGİ BİLDİRİMİ
                  if (_bilgiMesaji != null) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.4),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.check_circle_outline_rounded,
                            color: Color(0xFF10B981),
                            size: 16,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _bilgiMesaji!,
                              style: TextStyle(
                                color: textPrimary,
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

                  // ═══════════════════════════════════════════════════════════
                  // ADIM 1: TELEFON NUMARASI GİRİŞİ
                  // ═══════════════════════════════════════════════════════════
                  if (!_kodGonderildi) ...[
                    Text(
                      'Cep Telefonu Numaranız',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _telefonCtrl,
                      focusNode: _telefonFocus,
                      keyboardType: TextInputType.phone,
                      autofillHints: const [AutofillHints.telephoneNumberNational],
                      textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _kodGonder(),
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.0,
                        color: textPrimary,
                      ),
                      inputFormatters: [
                        _TrTelefonFormatlayici(),
                      ],
                      decoration: InputDecoration(
                        hintText: '5XX XXX XX XX',
                        hintStyle: TextStyle(
                          color: textMuted.withValues(alpha: 0.6),
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                        prefixIcon: Container(
                          margin: const EdgeInsets.only(left: 10, right: 8),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF10B981).withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: const Color(0xFF10B981).withValues(alpha: 0.35),
                            ),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('🇹🇷', style: TextStyle(fontSize: 14)),
                              SizedBox(width: 4),
                              Text(
                                '+90',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w900,
                                  color: Color(0xFF10B981),
                                ),
                              ),
                            ],
                          ),
                        ),
                        prefixIconConstraints: const BoxConstraints(
                          minWidth: 0,
                          minHeight: 0,
                        ),
                        filled: true,
                        fillColor: inputFillColor,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: themePrimary, width: 1.5),
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),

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
                                () => _sozlesmeKabulEdildi = val ?? false,
                              );
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: _sozlesmeModaliniGoster,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 4),
                              child: Text.rich(
                                TextSpan(
                                  text: 'Pazar Kullanıcı Sözleşmesi ve KVKK Metni',
                                  style: const TextStyle(
                                    fontSize: 10.5,
                                    color: Color(0xFF10B981),
                                    fontWeight: FontWeight.w800,
                                    decoration: TextDecoration.underline,
                                  ),
                                  children: [
                                    TextSpan(
                                      text: '\'ni okudum, onaylıyorum.',
                                      style: TextStyle(
                                        fontSize: 10.5,
                                        color: textSecondary,
                                        fontWeight: FontWeight.normal,
                                        decoration: TextDecoration.none,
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
                    const SizedBox(height: 14),

                    // SMS DOĞRULAMA KODU GÖNDER BUTONU
                    SizedBox(
                      height: 46,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: (_yukleniyor ||
                                _kalanSure > 0 ||
                                _kalanGunlukHak <= 0)
                            ? null
                            : () => _kodGonder(),
                        child: _yukleniyor
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _kalanSure > 0
                                          ? Icons.timer_outlined
                                          : Icons.sms_rounded,
                                      size: 17,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      _kalanGunlukHak <= 0
                                          ? 'Günlük Hak Doldu (0/3)'
                                          : (_kalanSure > 0
                                              ? 'Yeni Kod İçin Bekleyin (${_sureFormatla(_kalanSure)})'
                                              : 'Doğrulama Kodu Gönder ($_kalanGunlukHak/3)'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13.5,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ),
                  ],

                  // ═══════════════════════════════════════════════════════════
                  // ADIM 2: 6 HANELİ SMS KODU GİRİŞİ & DOĞRULAMA
                  // ═══════════════════════════════════════════════════════════
                  if (_kodGonderildi) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: const Color(0xFF10B981).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.phonelink_ring_rounded,
                            size: 18,
                            color: Color(0xFF10B981),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  TelefonDogrulamaServisi.gorunumFormatla(
                                    _telefonCtrl.text,
                                  ),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w900,
                                    color: textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _aktifKanal == 'whatsapp'
                                      ? 'Numarasına 6 haneli doğrulama kodu WhatsApp ile gönderildi.'
                                      : 'Numarasına 6 haneli doğrulama kodu SMS ile gönderildi.',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              minimumSize: Size.zero,
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            onPressed: _yukleniyor
                                ? null
                                : () {
                                    setState(() {
                                      _kodGonderildi = false;
                                      _kodCtrl.clear();
                                      _hataMesaji = null;
                                      _bilgiMesaji = null;
                                    });
                                  },
                            child: const Text(
                              'Değiştir',
                              style: TextStyle(
                                color: Color(0xFF10B981),
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    Text(
                      '6 Haneli Doğrulama Kodu',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),

                    TextField(
                      controller: _kodCtrl,
                      focusNode: _kodFocus,
                      keyboardType: TextInputType.number,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      textAlign: TextAlign.center,
                      textInputAction: TextInputAction.done,
                      onChanged: (val) {
                        final digits = val.replaceAll(RegExp(r'[^0-9]'), '');
                        if (digits.length == 6 && !_yukleniyor) {
                          _koduDogrula();
                        }
                      },
                      onSubmitted: (_) => _koduDogrula(),
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 8,
                        color: textPrimary,
                      ),
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(6),
                      ],
                      decoration: InputDecoration(
                        hintText: '• • • • • •',
                        hintStyle: TextStyle(
                          color: textMuted.withValues(alpha: 0.45),
                          fontSize: 18,
                          letterSpacing: 4,
                        ),
                        filled: true,
                        fillColor: inputFillColor,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: borderColor),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: const BorderSide(
                            color: Color(0xFF10B981),
                            width: 1.8,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),

                    // GERİ SAYIM (2 DK) VE YENİDEN GÖNDERME (GÜNLÜK 3 HAK)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_kalanSure > 0) ...[
                          Icon(
                            Icons.timer_outlined,
                            size: 13,
                            color: textMuted,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Yeni kod için bekleyin: ${_sureFormatla(_kalanSure)} • Hak: $_kalanGunlukHak/3',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                color: textMuted,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ] else if (_kalanGunlukHak <= 0)
                          Text(
                            'Günlük toplam 3 doğrulama hakkınız doldu',
                            style: TextStyle(
                              color: Colors.redAccent.shade200,
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        else
                          TextButton.icon(
                            icon: const Icon(
                              Icons.refresh_rounded,
                              size: 15,
                              color: Color(0xFF10B981),
                            ),
                            label: Text(
                              'Kodu Tekrar Gönder (Kalan hak: $_kalanGunlukHak/3)',
                              style: const TextStyle(
                                color: Color(0xFF10B981),
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            onPressed: _yukleniyor
                                ? null
                                : () => _kodGonder(yenidenGonder: true),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // KODU ONAYLA BUTONU
                    SizedBox(
                      height: 46,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: _yukleniyor ? null : _koduDogrula,
                        child: _yukleniyor
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : const FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.verified_rounded, size: 17),
                                    SizedBox(width: 8),
                                    Text(
                                      'Kodu Doğrula ve Şantiye Pazarını Aç',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w900,
                                        fontSize: 13.5,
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
          ),
        ),
      ),
    );
  }
}

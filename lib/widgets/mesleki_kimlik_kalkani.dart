import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/telefon_dogrulama_servisi.dart';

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
        _hataMesaji = 'Lütfen kullanıcı sözleşmesi ve gizlilik şartlarını onaylayın.';
      });
      return;
    }

    setState(() {
      _yukleniyor = true;
      _hataMesaji = null;
    });

    await TelefonDogrulamaServisi().dogrulamaKoduGonder(
      telefon: rawPhone,
      onKodGonderildi: (vId) {
        if (!mounted) return;
        setState(() {
          _yukleniyor = false;
          _kodGonderildi = true;
          _verificationId = vId;
        });
        _geriSayimBaslat();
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
      setState(() => _hataMesaji = 'Lütfen 6 haneli doğrulama kodunu eksiksiz girin.');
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
                    'Mesleki Kimlik Başarıyla Doğrulandı! Şantiye Pazarı açılıyor...',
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
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
        decoration: const BoxDecoration(
          color: Color(0xFF0F172A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          border: Border(top: BorderSide(color: Colors.white24, width: 1.5)),
        ),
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
              const Row(
                children: [
                  Icon(Icons.security_rounded, color: Color(0xFFF59E0B), size: 22),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Pazar Kullanıcı Sözleşmesi & Gizlilik Taahhüdü',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],
              ),
              const Divider(color: Colors.white12, height: 24),
              _buildSozlesmeMadde(
                no: '1',
                baslik: 'Mesleki Kimlik ve Sahte İlan Koruması',
                icerik:
                    'Şantiye Pazarı, inşaat sektöründeki usta, taşeron, işçi ve şirketlerin güvenle iş birliği yapabilmesi için tasarlanmıştır. Sahte ilanları, asılsız teklifleri ve kötü niyetli istismarları önlemek amacıyla tüm ilan yayınlayıcıları ve mesajlaşan kullanıcılar telefon numarası doğrulamasına tabidir.',
              ),
              _buildSozlesmeMadde(
                no: '2',
                baslik: 'Üçüncü Taraflarla Paylaşılmama Garantisi (KVKK Güvencesi)',
                icerik:
                    'Platformumuz, telefon numaranızı ve mesleki bilgilerinizi KESİNLİKLE hiçbir üçüncü taraf, reklam veren, pazarlama ajansı veya veri simsarı ile paylaşmaz ve satmaz. Telefon bilginiz yalnızca hesap güvenliğinizi teyit etmek ve kötüye kullanımı engellemek için uçtan uca şifrelenmiş sunucularımızda saklanır.',
              ),
              _buildSozlesmeMadde(
                no: '3',
                baslik: 'Şeffaf ve Güvenilir İletişim',
                icerik:
                    'Yalnızca doğrulanmış meslektaşlar Şantiye Pazarı\'nda ilan verebilir, teklif sunabilir ve doğrudan sohbet başlatabilir. Kurallara aykırı yanıltıcı ilan giren veya hakarette bulunan kullanıcılar süresiz olarak engellenir.',
              ),
              _buildSozlesmeMadde(
                no: '4',
                baslik: 'Yaptırımlar ve Kalıcı Hesap Askısı',
                icerik:
                    'Platform kurallarını ihlal ettiği tespit edilen veya diğer kullanıcılar tarafından haklı gerekçeyle ihbar edilen profiller sistem yöneticisi tarafından incelenir ve kalıcı olarak yasaklanır.',
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text(
                    'Anladım ve Kabul Ediyorum',
                    style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                  ),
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
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Text(
              no,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w900,
                fontSize: 11,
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
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  icerik,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11.5,
                    height: 1.45,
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
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 440),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.35),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Güvenlik Rozeti
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.12),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withValues(alpha: 0.4),
                      width: 2,
                    ),
                  ),
                  child: const Icon(
                    Icons.verified_user_rounded,
                    size: 38,
                    color: Color(0xFFF59E0B),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              const Text(
                'ŞANTİYE PAZARI GÜVENLİK KALKANI',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.2,
                  color: Color(0xFFF59E0B),
                ),
              ),
              const SizedBox(height: 4),

              const Text(
                'Mesleki Kimlik Doğrulaması',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w900,
                  color: Colors.white,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 10),

              // Açıklama & Sahte İlan Koruma Amacı
              const Text(
                'Şantiye Pazarı\'nda sahte ilanları, asılsız teklifleri ve dolandırıcılığı önlemek, usta ve işveren meslektaşlarımızın haklarını korumak amacıyla platformumuz yalnızca cep telefonunu SMS koduyla doğrulayan kullanıcılara açıktır.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.white70,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 16),

              // 🔒 Üçüncü Taraflarla Paylaşılmaz Garantisi Kutusu
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.3),
                  ),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      color: Color(0xFF10B981),
                      size: 20,
                    ),
                    SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Üçüncü Taraflarla Paylaşılmaz Garantisi',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF10B981),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Telefon numaranız hiçbir üçüncü tarafla, reklam ajansıyla veya veri şirketiyle kesinlikle paylaşılmaz. Yalnızca hesap ve ilan güvenliği için şifreli olarak saklanır.',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Colors.white70,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Hata Mesajı Varsa
              if (_hataMesaji != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: Colors.redAccent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.redAccent.withValues(alpha: 0.4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, color: Colors.redAccent, size: 16),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _hataMesaji!,
                          style: const TextStyle(color: Colors.redAccent, fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],

              // ADIM 1: TELEFON NUMARASI GİRİŞİ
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
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 1.1,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(11),
                  ],
                  decoration: InputDecoration(
                    hintText: '05xx xxx xx xx',
                    hintStyle: const TextStyle(color: Colors.white30, fontSize: 14),
                    prefixIcon: const Icon(Icons.phone_android_rounded,
                        color: Colors.white70, size: 20),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.05),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                          const BorderSide(color: Color(0xFFF59E0B), width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Sözleşme Onay Kutusu
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Checkbox(
                      value: _sozlesmeKabulEdildi,
                      activeColor: const Color(0xFFF59E0B),
                      checkColor: Colors.black,
                      onChanged: (val) {
                        setState(() => _sozlesmeKabulEdildi = val ?? false);
                      },
                    ),
                    Expanded(
                      child: GestureDetector(
                        onTap: _sozlesmeModaliniGoster,
                        child: const Text.rich(
                          TextSpan(
                            text: 'Pazar Kullanıcı Sözleşmesi',
                            style: TextStyle(
                              fontSize: 11,
                              color: Color(0xFFF59E0B),
                              fontWeight: FontWeight.w800,
                              decoration: TextDecoration.underline,
                            ),
                            children: [
                              TextSpan(
                                text: ' ve Gizlilik Taahhüdü\'nü kabul ediyorum.',
                                style: TextStyle(
                                  fontSize: 11,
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

                // Kod Gönder Butonu
                SizedBox(
                  height: 46,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: Colors.black,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _yukleniyor ? null : _kodGonder,
                    child: _yukleniyor
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.black,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                'SMS Doğrulama Kodu Gönder',
                                style: TextStyle(
                                    fontWeight: FontWeight.w900, fontSize: 13),
                              ),
                              SizedBox(width: 8),
                              Icon(Icons.arrow_forward_rounded, size: 16),
                            ],
                          ),
                  ),
                ),
              ],

              // ADIM 2: SMS KODU ONAYLAMA
              if (_kodGonderildi) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'SMS Doğrulama Kodu (6 Hane)',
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
                        style: TextStyle(color: Colors.white54, fontSize: 10.5),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _kodCtrl,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 8,
                    color: Colors.white,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  decoration: InputDecoration(
                    hintText: '••••••',
                    hintStyle: const TextStyle(color: Colors.white30, fontSize: 20),
                    filled: true,
                    fillColor: Colors.white.withValues(alpha: 0.05),
                    contentPadding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                          const BorderSide(color: Color(0xFF10B981), width: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 8),

                // Tekrar Gönder Sayacı
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_kalanSure > 0)
                      Text(
                        'Tekrar kod gönder: $_kalanSure sn',
                        style: const TextStyle(color: Colors.white54, fontSize: 11),
                      )
                    else
                      TextButton.icon(
                        icon: const Icon(Icons.replay_rounded,
                            size: 14, color: Colors.white),
                        label: const Text(
                          'Tekrar Kod Gönder',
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
                const SizedBox(height: 12),

                // Kodu Onayla Butonu
                SizedBox(
                  height: 46,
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
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.check_circle_rounded, size: 18),
                              SizedBox(width: 8),
                              Text(
                                'Kodu Onayla & Şantiye Pazarını Aç',
                                style: TextStyle(
                                    fontWeight: FontWeight.w900, fontSize: 13),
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
    );
  }
}


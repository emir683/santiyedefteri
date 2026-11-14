import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class TelefonDogrulamaServisi {
  static const int kodSuresiSaniye = 120; // 2 dakika
  static const int gunlukMaksimumHak = 3; // SMS + WhatsApp toplam günlük 3 hak
  static const String _whatsappOtpGonderUrl =
      'https://europe-west1-santiye-yonetim-app.cloudfunctions.net/whatsappOtpGonder';
  static const String _whatsappOtpDogrulaUrl =
      'https://europe-west1-santiye-yonetim-app.cloudfunctions.net/whatsappOtpDogrula';

  static final TelefonDogrulamaServisi _instance =
      TelefonDogrulamaServisi._internal();
  factory TelefonDogrulamaServisi() => _instance;
  TelefonDogrulamaServisi._internal();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String? _sonVerificationId;
  int? _sonResendToken;
  String? _sonTelefonE164;

  String? get sonVerificationId => _sonVerificationId;

  /// Girilen ham telefon numarasından 10 haneli (5XX XXX XX XX) net numarayı ayıklar
  static String temizOnHane(String rawPhone) {
    String clean = rawPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.startsWith('90') && clean.length >= 12) {
      clean = clean.substring(2);
    }
    while (clean.startsWith('0') && clean.length > 10) {
      clean = clean.substring(1);
    }
    if (clean.startsWith('0') && clean.length == 10) {
      clean = clean.substring(1);
    }
    if (clean.length > 10 && clean.startsWith('5')) {
      clean = clean.substring(0, 10);
    }
    return clean;
  }

  /// Telefon numarasını E.164 uluslararası formata (+905XXXXXXXXX) dönüştürür
  static String formatlaE164(String rawPhone) {
    final onHane = temizOnHane(rawPhone);
    return '+90$onHane';
  }

  /// Kullanıcıya gösterilecek okunaklı format (+90 5XX XXX XX XX)
  static String gorunumFormatla(String rawPhone) {
    final onHane = temizOnHane(rawPhone);
    if (onHane.length != 10) return '+90 $onHane';
    return '+90 ${onHane.substring(0, 3)} ${onHane.substring(3, 6)} ${onHane.substring(6, 8)} ${onHane.substring(8, 10)}';
  }

  /// Telefon numarasının geçerli bir Türkiye cep telefonu (5XX XXX XX XX) olup olmadığını denetler
  static bool telefonGecerliMi(String rawPhone) {
    final onHane = temizOnHane(rawPhone);
    return onHane.length == 10 && onHane.startsWith('5');
  }

  /// Girilen telefon numarasının başka bir kullanıcı hesabında zaten doğrulanıp doğrulanmadığını kontrol eder.
  /// Her telefon numarası yalnızca tek bir hesaba tanımlanabilir.
  Future<bool> telefonBaskaHesaptaKayitliMi({
    required String rawPhone,
    required String aktifUid,
  }) async {
    final onHane = temizOnHane(rawPhone);
    if (onHane.length != 10) return false;

    final e164 = '+90$onHane';
    final sifirli = '0$onHane';
    final gorunum = gorunumFormatla(rawPhone);
    final boslukluOnHane =
        '${onHane.substring(0, 3)} ${onHane.substring(3, 6)} ${onHane.substring(6, 8)} ${onHane.substring(8, 10)}';

    final olasiFormatlar = <String>{
      e164,
      onHane,
      sifirli,
      gorunum,
      boslukluOnHane,
    }.toList();

    try {
      // 1. Üst düzey `telefon` alanında ara
      final snap1 = await _firestore
          .collection('users')
          .where('telefon', whereIn: olasiFormatlar)
          .limit(5)
          .get();

      for (final doc in snap1.docs) {
        if (doc.id != aktifUid) {
          final data = doc.data();
          final dogrulandi = data['telefonDogrulandi'] == true ||
              data['meslekiKimlikDogrulandi'] == true;
          if (dogrulandi || (data['telefon']?.toString().isNotEmpty ?? false)) {
            return true;
          }
        }
      }

      // 2. `sahaProfili.telefon` alanında ara
      final snap2 = await _firestore
          .collection('users')
          .where('sahaProfili.telefon', whereIn: olasiFormatlar)
          .limit(5)
          .get();

      for (final doc in snap2.docs) {
        if (doc.id != aktifUid) {
          final data = doc.data();
          final dogrulandi = data['telefonDogrulandi'] == true ||
              data['meslekiKimlikDogrulandi'] == true;
          if (dogrulandi) {
            return true;
          }
        }
      }
    } catch (e) {
      debugPrint('⚠️ [PhoneAuth] Benzersizlik sorgusu uyarısı: $e');
    }

    return false;
  }

  String _bugunAnahtari() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }

  /// Kullanıcının bugün kalan toplam doğrulama kodu hakkını döner (SMS + WhatsApp toplam 3)
  Future<int> kalanGunlukHak(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final keyPrefix = uid.isNotEmpty ? uid : 'anon';
    final kayitliTarih = prefs.getString('otp_hak_tarih_$keyPrefix');
    final bugun = _bugunAnahtari();
    if (kayitliTarih != bugun) {
      return gunlukMaksimumHak;
    }
    final kullanilan = prefs.getInt('otp_hak_sayac_$keyPrefix') ?? 0;
    return (gunlukMaksimumHak - kullanilan).clamp(0, gunlukMaksimumHak);
  }

  /// 2 dakikalık yeni kod bekleme süresinden kalan saniyeyi döner (0 ise yeni kod istenebilir)
  Future<int> kalanBeklemeSuresiSaniye(String uid) async {
    final prefs = await SharedPreferences.getInstance();
    final keyPrefix = uid.isNotEmpty ? uid : 'anon';
    final sonMs = prefs.getInt('otp_son_gonderim_ms_$keyPrefix') ?? 0;
    if (sonMs <= 0) return 0;
    final gecenSn = (DateTime.now().millisecondsSinceEpoch - sonMs) ~/ 1000;
    if (gecenSn >= kodSuresiSaniye) return 0;
    return kodSuresiSaniye - gecenSn;
  }

  Future<void> _hakVeSureKaydet(String uid, {int? kalanHakSunucu}) async {
    final prefs = await SharedPreferences.getInstance();
    final keyPrefix = uid.isNotEmpty ? uid : 'anon';
    final bugun = _bugunAnahtari();
    final kayitliTarih = prefs.getString('otp_hak_tarih_$keyPrefix');
    final onceki = kayitliTarih == bugun
        ? (prefs.getInt('otp_hak_sayac_$keyPrefix') ?? 0)
        : 0;
    final yeniKullanilan = kalanHakSunucu != null
        ? (gunlukMaksimumHak - kalanHakSunucu).clamp(0, gunlukMaksimumHak)
        : (onceki + 1).clamp(0, gunlukMaksimumHak);

    await prefs.setString('otp_hak_tarih_$keyPrefix', bugun);
    await prefs.setInt('otp_hak_sayac_$keyPrefix', yeniKullanilan);
    await prefs.setInt(
      'otp_son_gonderim_ms_$keyPrefix',
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  bool _whatsappYonlendirmeliHataMi(FirebaseAuthException e) {
    final msg = e.message ?? '';
    if (msg.contains('Error code:39') || msg.contains('Error code: 39')) {
      return true;
    }
    switch (e.code) {
      case 'too-many-requests':
      case 'quota-exceeded':
      case 'captcha-check-failed':
      case 'app-not-authorized':
      case 'missing-client-identifier':
      case 'operation-not-allowed':
      case 'internal-error':
        return true;
      default:
        return false;
    }
  }

  /// Firebase SMS engeline takıldığında Cloud Function üzerinden WhatsApp OTP gönderir
  Future<({bool basarili, int? kalanHak, String? hata})> _whatsappIleKodGonder({
    required String telefon,
  }) async {
    try {
      final user = _auth.currentUser;
      final idToken = await user?.getIdToken();
      if (idToken == null || idToken.isEmpty) {
        return (
          basarili: false,
          kalanHak: null,
          hata: 'Oturum jetonu alınamadı. Lütfen yeniden giriş yapın.',
        );
      }

      final res = await http
          .post(
            Uri.parse(_whatsappOtpGonderUrl),
            headers: {
              'Authorization': 'Bearer $idToken',
              'Content-Type': 'application/json',
            },
            body: jsonEncode({'telefon': formatlaE164(telefon)}),
          )
          .timeout(const Duration(seconds: 20));

      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (res.statusCode >= 200 && res.statusCode < 300 && body['ok'] == true) {
        final kalan = body['kalanHak'] is int ? body['kalanHak'] as int : null;
        return (basarili: true, kalanHak: kalan, hata: null);
      }
      return (
        basarili: false,
        kalanHak: body['kalanHak'] is int ? body['kalanHak'] as int : null,
        hata: (body['error'] ?? 'WhatsApp kodu gönderilemedi.').toString(),
      );
    } catch (e) {
      debugPrint('❌ [WhatsApp OTP] İstek hatası: $e');
      return (
        basarili: false,
        kalanHak: null,
        hata: 'WhatsApp doğrulama sunucusuna bağlanılamadı.',
      );
    }
  }

  Future<bool> _whatsappKoduDogrula({
    required String telefon,
    required String kod,
  }) async {
    final user = _auth.currentUser;
    final idToken = await user?.getIdToken();
    if (idToken == null || idToken.isEmpty) {
      throw Exception('Oturum jetonu alınamadı. Lütfen yeniden giriş yapın.');
    }

    final res = await http
        .post(
          Uri.parse(_whatsappOtpDogrulaUrl),
          headers: {
            'Authorization': 'Bearer $idToken',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'telefon': formatlaE164(telefon),
            'kod': kod,
          }),
        )
        .timeout(const Duration(seconds: 20));

    final body = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode >= 200 && res.statusCode < 300 && body['ok'] == true) {
      return true;
    }
    throw Exception((body['error'] ?? 'WhatsApp kodu doğrulanamadı.').toString());
  }

  /// Firebase Phone Auth ile SMS gönderir; operatör/Firebase engeli gelirse otomatik WhatsApp OTP'ye yönlendirir
  Future<void> dogrulamaKoduGonder({
    required String telefon,
    required String uid,
    bool yenidenGonder = false,
    required Function(String verificationId, String kanal) onKodGonderildi,
    required Function(String hataMesaji) onHata,
    required Function() onOtomatikDogrulandi,
  }) async {
    if (!telefonGecerliMi(telefon)) {
      onHata('Lütfen başında 5 olan 10 haneli geçerli bir cep telefonu numarası girin.');
      return;
    }

    final e164 = formatlaE164(telefon);
    final resolvedUid = uid.isNotEmpty ? uid : (_auth.currentUser?.uid ?? '');

    // 0a. 2 dakikalık bekleme süresi kontrolü
    final kalanBekleme = await kalanBeklemeSuresiSaniye(resolvedUid);
    if (kalanBekleme > 0) {
      onHata('Yeni kod istemeden önce $kalanBekleme saniye beklemelisiniz.');
      return;
    }

    // 0b. Günlük toplam 3 hak kontrolü (SMS + WhatsApp)
    final kalanHak = await kalanGunlukHak(resolvedUid);
    if (kalanHak <= 0) {
      onHata(
        'Günlük toplam $gunlukMaksimumHak doğrulama kodu hakkınız dolmuştur. Lütfen yarın tekrar deneyin.',
      );
      return;
    }

    // 0c. BENZERSİZLİK KONTROLÜ: Bu numara başka bir hesapta kullanılmış mı?
    if (resolvedUid.isNotEmpty) {
      final baskaHesaptaVar = await telefonBaskaHesaptaKayitliMi(
        rawPhone: telefon,
        aktifUid: resolvedUid,
      );
      if (baskaHesaptaVar) {
        onHata(
          'Bu telefon numarası başka bir kullanıcı hesabında zaten kayıtlı ve doğrulanmıştır. Güvenlik kuralları gereği her telefon numarası yalnızca tek bir hesapta kullanılabilir.',
        );
        return;
      }
    }

    // Farklı bir numaraya geçildiyse eski resend token'ı sıfırla
    if (_sonTelefonE164 != e164) {
      _sonResendToken = null;
      _sonVerificationId = null;
    }
    _sonTelefonE164 = e164;

    try {
      // SMS ve doğrulama dilini Türkçe olarak ayarla
      await _auth.setLanguageCode('tr');

      await _auth.verifyPhoneNumber(
        phoneNumber: e164,
        timeout: const Duration(seconds: kodSuresiSaniye),
        forceResendingToken: yenidenGonder ? _sonResendToken : null,

        // 1. ANDROID ANINDA DOĞRULAMA (Instant Verification) VEYA OTOMATİK SMS OKUMA (Auto-Retrieval)
        verificationCompleted: (PhoneAuthCredential credential) async {
          debugPrint('✅ [PhoneAuth] Cihaz tarafından otomatik doğrulandı.');
          try {
            await credentialIleDogrulaVeKaydet(
              uid: resolvedUid,
              telefon: telefon,
              credential: credential,
            );
            onOtomatikDogrulandi();
          } catch (e) {
            debugPrint('⚠️ [PhoneAuth] Otomatik doğrulama kayıt hatası: $e');
            onHata(e.toString().replaceAll('Exception: ', ''));
          }
        },

        // 2. DOĞRULAMA VEYA SMS GÖNDERİM HATASI -> OTOMATİK WHATSAPP YÖNLENDİRMESİ
        verificationFailed: (FirebaseAuthException e) async {
          debugPrint('❌ [PhoneAuth] Hata (${e.code}): ${e.message}');
          if (_whatsappYonlendirmeliHataMi(e)) {
            debugPrint('📲 [Hibrit Auth] Firebase SMS engeli (${e.code}), WhatsApp OTP deneniyor...');
            final waSonuc = await _whatsappIleKodGonder(telefon: telefon);
            if (waSonuc.basarili) {
              await _hakVeSureKaydet(
                resolvedUid,
                kalanHakSunucu: waSonuc.kalanHak,
              );
              _sonVerificationId = 'whatsapp_otp';
              onKodGonderildi('whatsapp_otp', 'whatsapp');
              return;
            }
            onHata(
              '${_firebaseHatasiniCevir(e)}\nWhatsApp yedek kanalı: ${waSonuc.hata ?? "Gönderilemedi"}',
            );
            return;
          }
          onHata(_firebaseHatasiniCevir(e));
        },

        // 3. SMS KODU BAŞARIYLA GÖNDERİLDİ
        codeSent: (String verificationId, int? resendToken) async {
          debugPrint('📩 [PhoneAuth] SMS kodu gönderildi: $e164');
          await _hakVeSureKaydet(resolvedUid);
          _sonVerificationId = verificationId;
          _sonResendToken = resendToken;
          onKodGonderildi(verificationId, 'sms');
        },

        // 4. OTOMATİK ALMA ZAMAN AŞIMI (Manuel kod girişi devam eder)
        codeAutoRetrievalTimeout: (String verificationId) {
          debugPrint('⏱️ [PhoneAuth] Otomatik alma süresi doldu, manuel giriş aktif.');
          _sonVerificationId = verificationId;
        },
      );
    } catch (e) {
      debugPrint('❌ [PhoneAuth] Beklenmeyen istisna: $e');
      onHata('SMS doğrulama başlatılırken bir hata oluştu. Lütfen internet bağlantınızı kontrol edip tekrar deneyin.');
    }
  }

  /// Kullanıcının manuel girdiği 6 haneli SMS kodunu doğrular ve Firestore'a kaydeder
  Future<bool> koduDogrulaVeKaydet({
    required String uid,
    required String telefon,
    required String verificationId,
    required String smsKodu,
  }) async {
    final cleanCode = smsKodu.replaceAll(RegExp(r'[^0-9]'), '');
    final resolvedUid = uid.isNotEmpty ? uid : (_auth.currentUser?.uid ?? '');
    final activeVid = verificationId.isNotEmpty
        ? verificationId
        : (_sonVerificationId ?? '');

    if (cleanCode.length != 6) {
      throw Exception('Lütfen 6 haneli doğrulama kodunu eksiksiz girin.');
    }

    // Benzersizlik kontrolünü kayıt öncesinde tekrar doğrula
    if (resolvedUid.isNotEmpty) {
      final baskaHesaptaVar = await telefonBaskaHesaptaKayitliMi(
        rawPhone: telefon,
        aktifUid: resolvedUid,
      );
      if (baskaHesaptaVar) {
        throw Exception(
          'Bu telefon numarası başka bir kullanıcı hesabında zaten kayıtlı ve doğrulanmıştır. Her telefon numarası yalnızca tek bir hesapta kullanılabilir.',
        );
      }
    }

    if (activeVid.isEmpty) {
      throw Exception('Doğrulama oturumu bulunamadı. Lütfen "Kodu Tekrar Gönder" butonuna basın.');
    }

    if (activeVid == 'whatsapp_otp') {
      return _whatsappKoduDogrula(telefon: telefon, kod: cleanCode);
    }

    // Resmi Firebase PhoneAuthCredential oluştur ve doğrula
    final credential = PhoneAuthProvider.credential(
      verificationId: activeVid,
      smsCode: cleanCode,
    );

    await credentialIleDogrulaVeKaydet(
      uid: resolvedUid,
      telefon: telefon,
      credential: credential,
    );

    return true;
  }

  /// PhoneAuthCredential nesnesini Firebase Auth üzerinden doğrular ve Firestore'a işler
  Future<void> credentialIleDogrulaVeKaydet({
    required String uid,
    required String telefon,
    required PhoneAuthCredential credential,
  }) async {
    final e164 = formatlaE164(telefon);
    final resolvedUid = uid.isNotEmpty ? uid : (_auth.currentUser?.uid ?? '');

    // Firestore benzersizlik kontrolü
    if (resolvedUid.isNotEmpty) {
      final baskaHesaptaVar = await telefonBaskaHesaptaKayitliMi(
        rawPhone: telefon,
        aktifUid: resolvedUid,
      );
      if (baskaHesaptaVar) {
        throw Exception(
          'Bu telefon numarası başka bir kullanıcı hesabında zaten doğrulanmıştır. Her telefon numarası yalnızca tek bir hesapta kullanılabilir.',
        );
      }
    }

    final user = _auth.currentUser;
    if (user != null) {
      try {
        // Kullanıcının telefon numarasını Firebase Auth üzerinde doğrula ve bu hesaba kilitle
        await user.updatePhoneNumber(credential);
      } on FirebaseAuthException catch (e) {
        debugPrint('ℹ️ [PhoneAuth] updatePhoneNumber yanıtı: ${e.code} - ${e.message}');
        if (e.code == 'invalid-verification-code') {
          throw Exception('Girdiğiniz 6 haneli doğrulama kodu hatalı. Lütfen kontrol edip tekrar deneyin.');
        }
        if (e.code == 'session-expired') {
          throw Exception('Doğrulama kodunun süresi dolmuş. Lütfen "Kodu Tekrar Gönder" butonuna basın.');
        }
        if (e.code == 'invalid-verification-id') {
          throw Exception('Geçersiz doğrulama oturumu. Lütfen yeni kod isteyin.');
        }
        if (e.code == 'too-many-requests') {
          throw Exception('Çok fazla hatalı deneme yapıldı. Lütfen biraz bekleyip tekrar deneyin.');
        }
        // Başka bir Firebase Auth hesabına bağlıysa kesinlikle engelle!
        if (e.code == 'credential-already-in-use' ||
            e.code == 'account-exists-with-different-credential') {
          throw Exception(
            'Bu telefon numarası başka bir kullanıcı hesabına bağlıdır. Güvenlik kuralları gereği aynı telefon numarası birden fazla hesapta kullanılamaz.',
          );
        }
        // Sadece 'provider-already-linked' (zaten bu kullanıcının kendi hesabına bağlı) ise devam et
        if (e.code != 'provider-already-linked') {
          throw Exception(_firebaseHatasiniCevir(e));
        }
      }
    }

    // Doğrulama başarılı: Firestore kullanıcı belgesini kalıcı olarak güncelle
    await _kullaniciDogrulamaVerisiniKaydet(
      uid: resolvedUid,
      e164: e164,
    );
  }

  /// Firestore `users/{uid}` belgesine doğrulama bilgilerini yazar
  Future<void> _kullaniciDogrulamaVerisiniKaydet({
    required String uid,
    required String e164,
  }) async {
    if (uid.isEmpty) {
      throw Exception('Kullanıcı oturumu bulunamadı. Lütfen yeniden giriş yapın.');
    }

    await _firestore.collection('users').doc(uid).set({
      'telefon': e164,
      'telefonDogrulandi': true,
      'meslekiKimlikDogrulandi': true,
      'meslekiKimlikTarihi': FieldValue.serverTimestamp(),
      'pazarKullaniciSozlesmesiOnaylandi': true,
      'sozlesmeOnayTarihi': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// FirebaseAuthException hata kodlarını anlaşılır Türkçe mesajlara çevirir
  String _firebaseHatasiniCevir(FirebaseAuthException e) {
    final msg = e.message ?? '';
    if (msg.contains('Error code:39') || msg.contains('Error code: 39')) {
      return 'Operatör güvenlik filtresi nedeniyle bu numaraya şu an SMS gönderilemedi (Kod: 39). Lütfen birkaç dakika sonra tekrar deneyin veya farklı bir hat kullanın.';
    }
    switch (e.code) {
      case 'invalid-phone-number':
        return 'Geçersiz telefon numarası formatı. Lütfen 5XX XXX XX XX şeklinde girin.';
      case 'credential-already-in-use':
      case 'account-exists-with-different-credential':
        return 'Bu telefon numarası başka bir kullanıcı hesabında zaten kayıtlıdır. Aynı numara birden fazla hesapta kullanılamaz.';
      case 'too-many-requests':
        return 'Bu numaraya çok fazla istek gönderildi. Güvenlik nedeniyle lütfen birkaç dakika bekleyip tekrar deneyin.';
      case 'quota-exceeded':
        return 'Günlük SMS gönderim kotası doldu. Lütfen daha sonra tekrar deneyin.';
      case 'operation-not-allowed':
        return 'Firebase Console üzerinde Telefon (Phone) kimlik doğrulama yöntemi etkinleştirilmemiş.';
      case 'app-not-authorized':
      case 'missing-client-identifier':
        return 'Cihaz uygulama doğrulaması (SHA-1 / Play Integrity) başarısız oldu.';
      case 'captcha-check-failed':
        return 'Güvenlik (reCAPTCHA) doğrulaması tamamlanamadı. Lütfen tekrar deneyin.';
      case 'network-request-failed':
        return 'İnternet bağlantısı kurulamadı. Lütfen bağlantınızı kontrol edin.';
      case 'user-disabled':
        return 'Bu kullanıcı hesabı askıya alınmış.';
      default:
        return e.message ?? 'SMS gönderilirken bir hata oluştu (${e.code}). Lütfen tekrar deneyin.';
    }
  }
}

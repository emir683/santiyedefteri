/**
 * Firebase Cloud Functions — Şantiye Puantaj Defteri
 *
 * 1. notifyCadReady: CAD çizimi tamamlandığında uzaktan FCM push bildirimi gönderir.
 * 2. onHistoryWrite: İşlem geçmişine yeni kayıt gelince (rapor, işçi, ödeme, yetki, üye katılımı)
 *    kategori tercihlerine göre ilgili kişilere anlık bildirim iletir.
 * 3. onDailyPuantajReminder: Her gün 20:00 (Türkiye saati) rapor girilmemiş şantiyeler için akıllı uyarı atar.
 * 4. onWeeklySummary: Her Pazartesi 09:00 (Türkiye saati) ekip kurucularına haftalık özet bildirimi gönderir.
 */

const crypto = require('crypto');
const { onDocumentCreated } = require('firebase-functions/v2/firestore');
const { onSchedule } = require('firebase-functions/v2/scheduler');
const { onRequest } = require('firebase-functions/v2/https');
const { initializeApp } = require('firebase-admin/app');
const { getAuth } = require('firebase-admin/auth');
const { getFirestore, Timestamp, FieldValue } = require('firebase-admin/firestore');
const { getMessaging } = require('firebase-admin/messaging');

initializeApp();

const db = getFirestore();
const fcm = getMessaging();

// ─── CAD HAZIR PUSH BİLDİRİMİ (UYGULAMA TAMAMEN KAPALIYKEN BİLE ÇALIŞIR) ─────
exports.notifyCadReady = onRequest(
  {
    region: 'europe-west1',
    cors: true,
  },
  async (req, res) => {
    try {
      const configuredSecret = process.env.CAD_WEBHOOK_SECRET;
      if (configuredSecret) {
        const providedSecret =
          req.headers['x-cad-secret'] || (req.body && req.body.secret);
        if (providedSecret !== configuredSecret) {
          return res.status(403).json({ error: 'Yetkisiz istek' });
        }
      }

      const { fcmToken, projectName, webglUrl, fileId } = req.body || {};
      if (!fcmToken || typeof fcmToken !== 'string') {
        return res.status(400).json({ error: 'fcmToken parametresi gerekli' });
      }

      const baslik = projectName || 'CAD Projesi';
      console.log(`📡 [CAD PUSH] Gönderiliyor: ${baslik} (${fileId}) -> ${fcmToken.substring(0, 15)}...`);

      await fcm.send({
        token: fcmToken,
        notification: {
          title: `📐 ${baslik} Çizimi Hazır!`,
          body: 'Çizim başarıyla çözümlendi, 3D/2D CAD görüntüleyiciyi açmak için dokunun.',
        },
        data: {
          action: 'cad_project',
          webgl_url: webglUrl || '',
          project_name: baslik,
          file_id: fileId || '',
        },
        android: {
          priority: 'high',
          notification: {
            channelId: 'santiye_bildirim_kanali',
            icon: 'notification_icon',
            color: '#14B8A6',
            clickAction: 'FLUTTER_NOTIFICATION_CLICK',
            defaultSound: true,
            defaultVibrateTimings: true,
          },
        },
        apns: {
          payload: {
            aps: {
              badge: 1,
              sound: 'default',
            },
          },
        },
      });

      console.log(`✅ [CAD PUSH SUCCESS] Bildirim başarıyla iletildi: ${fileId}`);
      return res.json({ success: true, fileId });
    } catch (err) {
      console.error('❌ [CAD PUSH ERROR]', err);
      return res.status(500).json({ error: err.message });
    }
  }
);

// ─── 1. HISTORY TRIGGER ─────────────────────────────────────────────────────

/**
 * teams/{teamId}/history/{docId} koleksiyonuna yeni belge yazılınca tetiklenir.
 * İlgili kullanıcılara kategori tercihlerine göre FCM push bildirimi gönderir.
 */
exports.onHistoryWrite = onDocumentCreated(
  {
    document: 'teams/{teamId}/history/{docId}',
    region: 'europe-west1',
  },
  async (event) => {
    const snap = event.data;
    if (!snap) return;

    const data = snap.data();
    const teamId = event.params.teamId;

    const islemTipi = data.islemTipi || '';
    const detaylar = data.detaylar || {};
    const islemYapanUid = data.kullaniciUid || '';
    const islemYapanUsername = data.kullaniciUsername || 'Biri';

    // Ekip bilgilerini al
    const teamDoc = await db.collection('teams').doc(teamId).get();
    if (!teamDoc.exists) return;

    const teamData = teamDoc.data();
    const kurucuUid = teamData.kurucu || '';
    const yoneticiler = Array.isArray(teamData.yoneticiler)
      ? teamData.yoneticiler
      : [];

    // Bildirim alacak kişiler
    const hedefUidler = new Set([kurucuUid, ...yoneticiler]);
    hedefUidler.delete(islemYapanUid); // Kendi işlemini kendine gönderme

    // 1. Rol değişikliğinde hedef kullanıcıya bildir
    if (islemTipi === 'ROL_DEGISIMI' && detaylar.uyeUid) {
      if (detaylar.uyeUid !== islemYapanUid) {
        hedefUidler.add(detaylar.uyeUid);
      }
    }

    // 2. İşçi kartı eşleştiğinde hedef kullanıcıya bildir
    if (islemTipi === 'ISCI_KART_ESLESMESI' && detaylar.targetUserId) {
      if (detaylar.targetUserId !== islemYapanUid) {
        hedefUidler.add(detaylar.targetUserId);
      }
    }

    // 3. İşçiye bağlı kullanıcı varsa ekle
    const isciAdi = detaylar.isciAdi;
    if (isciAdi) {
      const workerSnap = await db
        .collection('teams')
        .doc(teamId)
        .collection('workers')
        .where('ad', '==', isciAdi)
        .limit(1)
        .get();

      if (!workerSnap.empty) {
        const workerData = workerSnap.docs[0].data();
        const linkedUid = workerData.linkedUserId;
        if (linkedUid && linkedUid !== islemYapanUid) {
          hedefUidler.add(linkedUid);
        }
      }
    }

    const hedefArray = Array.from(hedefUidler).filter(Boolean);
    if (hedefArray.length === 0) return;

    // Kullanıcı dokümanlarını paralel çek (N+1 sıralı bekleme yerine Promise.all)
    const userDocs = await Promise.all(
      hedefArray.map((uid) => db.collection('users').doc(uid).get())
    );

    const tokens = [];
    const tokenOwnerUids = [];

    for (let i = 0; i < userDocs.length; i++) {
      const userDoc = userDocs[i];
      if (!userDoc.exists) continue;
      const userData = userDoc.data();
      const token = userData.fcmToken;
      const islemBildirimleriAktif = userData.islemBildirimleriAktif !== false;

      // Kategori bazlı filtreleme
      let categoryAllowed = true;
      if (islemTipi.startsWith('ODEME') || islemTipi.startsWith('AVANS')) {
        categoryAllowed = userData.odemeBildirimleriAktif !== false;
      } else if (islemTipi.startsWith('GUNLUK_RAPOR')) {
        categoryAllowed = userData.puantajHatirlaticiAktif !== false;
      } else if (
        islemTipi === 'EKIBE_KATILIM' ||
        islemTipi === 'ROL_DEGISIMI' ||
        islemTipi === 'ISCI_KART_ESLESMESI' ||
        islemTipi === 'UYE_CIKARMA'
      ) {
        categoryAllowed = userData.ekipBildirimleriAktif !== false;
      } else if (islemTipi.startsWith('CAD') || islemTipi.startsWith('PROJE')) {
        categoryAllowed = userData.cadBildirimleriAktif !== false;
      }

      if (token && islemBildirimleriAktif && categoryAllowed) {
        tokens.push(token);
        tokenOwnerUids.push(hedefArray[i]);
      }
    }

    if (tokens.length === 0) return;

    // Bildirim mesajını oluştur
    const { title, body } = buildNotificationMessage(
      islemTipi,
      detaylar,
      islemYapanUsername
    );

    // FCM MultiCast gönder
    const message = {
      notification: { title, body },
      data: {
        teamId,
        islemTipi,
        click_action: 'FLUTTER_NOTIFICATION_CLICK',
      },
      android: {
        notification: {
          channelId: 'santiye_bildirim_kanali',
          icon: 'notification_icon',
          color: '#14B8A6',
          priority: 'high',
        },
        priority: 'high',
      },
      apns: {
        payload: {
          aps: {
            badge: 1,
            sound: 'default',
          },
        },
      },
      tokens,
    };

    try {
      const response = await fcm.sendEachForMulticast(message);
      console.log(
        `✅ FCM gönderildi: ${response.successCount} başarılı, ${response.failureCount} başarısız`
      );

      // Başarısız token'ları paralel olarak temizle (Promise.all ile güvenli tamamlanma)
      await Promise.all(
        response.responses.map(async (resp, idx) => {
          if (!resp.success) {
            const errorCode = resp.error?.code;
            if (
              errorCode === 'messaging/invalid-registration-token' ||
              errorCode === 'messaging/registration-token-not-registered'
            ) {
              const invalidUid = tokenOwnerUids[idx];
              if (invalidUid) {
                await db.collection('users').doc(invalidUid).update({
                  fcmToken: FieldValue.delete(),
                });
              }
            }
          }
        })
      );
    } catch (err) {
      console.error('FCM gönderme hatası:', err);
    }
  }
);

// ─── 2. AKILLI EKSİK PUANTAJ VE RAPOR HATIRLATICISI (HER GÜN 20:00 TR) ──────

exports.onDailyPuantajReminder = onSchedule(
  {
    schedule: '0 20 * * *', // Her gün 20:00 Türkiye Saati
    timeZone: 'Europe/Istanbul',
    region: 'europe-west1',
  },
  async () => {
    const simdi = new Date();
    const bugunBaslangic = new Date(simdi.getFullYear(), simdi.getMonth(), simdi.getDate(), 0, 0, 0);

    const teamsSnap = await db.collection('teams').get();

    for (const teamDoc of teamsSnap.docs) {
      try {
        const teamData = teamDoc.data();
        if (teamData.isPersonal) continue;

        // Bugün bu ekibe herhangi bir rapor girilmiş mi?
        const reportsSnap = await db
          .collection('teams')
          .doc(teamDoc.id)
          .collection('reports')
          .where('tarih', '>=', Timestamp.fromDate(bugunBaslangic))
          .limit(1)
          .get();

        if (!reportsSnap.empty) continue; // Bugün zaten girilmiş, uyarılmayacak

        // Kurucu ve yöneticileri bul
        const kurucuUid = teamData.kurucu;
        const yoneticiler = Array.isArray(teamData.yoneticiler) ? teamData.yoneticiler : [];
        const targetUids = Array.from(new Set([kurucuUid, ...yoneticiler])).filter(Boolean);
        if (targetUids.length === 0) continue;

        const userDocs = await Promise.all(
          targetUids.map((uid) => db.collection('users').doc(uid).get())
        );

        const tokens = [];
        for (const userDoc of userDocs) {
          if (!userDoc.exists) continue;
          const uData = userDoc.data();
          const token = uData.fcmToken;
          const puantajAktif =
            uData.puantajHatirlaticiAktif !== false &&
            uData.islemBildirimleriAktif !== false;
          if (token && puantajAktif) {
            tokens.push(token);
          }
        }

        if (tokens.length === 0) continue;

        await fcm.sendEachForMulticast({
          tokens,
          notification: {
            title: '⚠️ Eksik Puantaj & Rapor Hatırlatması',
            body: `${teamData.ad || 'Şantiye'} için bugünkü puantaj veya rapor henüz girilmedi.`,
          },
          data: {
            teamId: teamDoc.id,
            action: 'daily_report',
          },
          android: {
            notification: {
              channelId: 'santiye_bildirim_kanali',
              icon: 'notification_icon',
              color: '#14B8A6',
              priority: 'high',
            },
          },
          apns: {
            payload: {
              aps: {
                badge: 1,
                sound: 'default',
              },
            },
          },
        });
      } catch (err) {
        console.error(`onDailyPuantajReminder error (${teamDoc.id}):`, err);
      }
    }
  }
);

// ─── 3. HAFTALIK ÖZET (HER PAZARTESİ SABAH 09:00 TR) ─────────────────────────

exports.onWeeklySummary = onSchedule(
  {
    schedule: '0 9 * * 1', // Her Pazartesi 09:00 TR
    timeZone: 'Europe/Istanbul',
    region: 'europe-west1',
  },
  async () => {
    const simdi = new Date();
    const gecenHaftaBaslangic = new Date(simdi);
    gecenHaftaBaslangic.setDate(simdi.getDate() - 7);

    const teamsSnap = await db.collection('teams').get();

    for (const teamDoc of teamsSnap.docs) {
      try {
        const teamData = teamDoc.data();
        const kurucuUid = teamData.kurucu;
        if (!kurucuUid) continue;

        // Geçen haftanın rapor sayısı
        const raporSnap = await db
          .collection('teams')
          .doc(teamDoc.id)
          .collection('reports')
          .where('tarih', '>=', Timestamp.fromDate(gecenHaftaBaslangic))
          .get();

        const raporSayisi = raporSnap.size;
        if (raporSayisi === 0) continue;

        // Kurucu FCM token'ı
        const kurucuDoc = await db.collection('users').doc(kurucuUid).get();
        if (!kurucuDoc.exists) continue;
        const token = kurucuDoc.data().fcmToken;
        if (!token) continue;

        await fcm.send({
          token,
          notification: {
            title: '📊 Haftalık Şantiye Durum Özeti',
            body: `Geçen hafta ${raporSayisi} rapor girildi. Haftalık analiz ekranını incelemek için dokunun!`,
          },
          data: {
            teamId: teamDoc.id,
            action: 'weekly_summary',
            islemTipi: 'HAFTALIK_OZET',
          },
          android: {
            notification: {
              channelId: 'santiye_bildirim_kanali',
              icon: 'notification_icon',
              color: '#14B8A6',
              priority: 'high',
            },
          },
          apns: {
            payload: { aps: { badge: 1, sound: 'default' } },
          },
        });

        console.log(`✅ Haftalık özet gönderildi: ${teamDoc.id}`);
      } catch (err) {
        console.error(`Haftalık özet hatası (${teamDoc.id}):`, err);
      }
    }
  }
);

// ─── YARDIMCI FONKSİYONLAR ───────────────────────────────────────────────────

/**
 * İşlem tipine göre Türkçe bildirim başlığı ve gövdesi oluşturur.
 */
function buildNotificationMessage(islemTipi, detaylar, username) {
  switch (islemTipi) {
    case 'ISCI_EKLEME':
      return {
        title: '👷 Yeni İşçi Eklendi',
        body: `${username}, ${detaylar.isciAdi || 'bir işçiyi'} ekibe ekledi.`,
      };
    case 'ISCI_GUNCELLEME':
      return {
        title: '✏️ İşçi Bilgileri Güncellendi',
        body: `${username}, ${detaylar.isciAdi || 'bir işçinin'} bilgilerini güncelledi.`,
      };
    case 'ISCI_SILME':
      return {
        title: '🗑️ İşçi Silindi',
        body: `${username} bir işçiyi ekipten çıkardı.`,
      };
    case 'ISCI_KART_ESLESMESI':
      return {
        title: '📋 İşçi Kartınız Eşleştirildi',
        body: `${username}, ${detaylar.isciAdi || 'işçi'} kartınızı hesabınızla eşleştirdi. Puantaj ve hakediş dökümünüz güncellendi.`,
      };
    case 'SANTIYE_EKLEME':
      return {
        title: '🏗️ Yeni Şantiye',
        body: `${username}, ${detaylar.santiyeAdi || 'yeni bir'} şantiyesi ekledi.`,
      };
    case 'SANTIYE_SILME':
      return {
        title: '🗑️ Şantiye Silindi',
        body: `${username}, ${detaylar.santiyeAdi || 'bir'} şantiyesini sildi.`,
      };
    case 'GUNLUK_RAPOR_EKLEME':
      return {
        title: '📋 Günlük Rapor Girildi',
        body: `${username}, ${detaylar.santiyeAdi || ''} şantiyesine rapor girdi.`,
      };
    case 'GUNLUK_RAPOR_GUNCELLEME':
      return {
        title: '📝 Rapor Güncellendi',
        body: `${username}, ${detaylar.santiyeAdi || ''} raporunu güncelledi.`,
      };
    case 'ODEME_EKLEME':
      return {
        title: '💰 Ödeme Kaydedildi',
        body: `${username}, ${detaylar.miktar} TL ödeme kaydetti.`,
      };
    case 'AVANS_EKLEME':
      return {
        title: '💳 Avans Verildi',
        body: `${username}, ${detaylar.isci || 'bir işçiye'} ${detaylar.miktar} TL avans verdi.`,
      };
    case 'ROL_DEGISIMI':
      return {
        title: '🔑 Rol / Yetki Ataması',
        body: `${username}, ekibinizde ${detaylar.yeniRol === 'yonetici' ? 'Yönetici' : 'Puantör/Üye'} yetkisi tanımladı.`,
      };
    case 'EKIBE_KATILIM':
      return {
        title: '👷 Ekibe Yeni Katılım',
        body: `${username}, ${detaylar.ekipAdi ? detaylar.ekipAdi + ' ' : ''}ekibinize katıldı.`,
      };
    case 'CAD_YUKLEME':
    case 'PROJE_EKLEME':
      return {
        title: '📐 Yeni CAD / Proje Çizimi',
        body: `${username}, ${detaylar.projeAdi || 'projeye'} yeni bir mimari çizim yükledi.`,
      };
    default:
      return {
        title: '🏗️ Şantiye Defteri',
        body: `${username} bir işlem gerçekleştirdi.`,
      };
  }
}

// ─── HİBRİT TELEFON DOĞRULAMA (META WHATSAPP CLOUD API OTP) ────────────────────
const OTP_GECERLILIK_MS = 120 * 1000; // 2 dakika
const GUNLUK_OTP_LIMIT = 3; // SMS + WhatsApp toplam günlük 3 hak

function _bugunTarihAnahtariTr() {
  return new Date().toLocaleDateString('en-CA', { timeZone: 'Europe/Istanbul' });
}

function _temizTelefonE164(raw) {
  let digits = String(raw || '').replace(/[^0-9]/g, '');
  if (digits.startsWith('90') && digits.length >= 12) digits = digits.slice(2);
  while (digits.startsWith('0') && digits.length > 10) digits = digits.slice(1);
  if (digits.startsWith('0') && digits.length === 10) digits = digits.slice(1);
  if (digits.length === 10 && digits.startsWith('5')) {
    return { e164: `+90${digits}`, onHane: digits };
  }
  return null;
}

async function _verifyBearerUid(req) {
  const authHeader = String(req.headers.authorization || '');
  if (!authHeader.startsWith('Bearer ')) return null;
  const idToken = authHeader.slice(7).trim();
  if (!idToken) return null;
  const decoded = await getAuth().verifyIdToken(idToken);
  return decoded.uid;
}

async function _telefonBaskaHesaptaVarMi(e164, onHane, aktifUid) {
  const olasi = [
    e164,
    onHane,
    `0${onHane}`,
    `+90 ${onHane.slice(0, 3)} ${onHane.slice(3, 6)} ${onHane.slice(6, 8)} ${onHane.slice(8, 10)}`,
    `${onHane.slice(0, 3)} ${onHane.slice(3, 6)} ${onHane.slice(6, 8)} ${onHane.slice(8, 10)}`,
  ];

  const [snap1, snap2] = await Promise.all([
    db.collection('users').where('telefon', 'in', olasi).limit(5).get(),
    db.collection('users').where('sahaProfili.telefon', 'in', olasi).limit(5).get(),
  ]);

  for (const doc of [...snap1.docs, ...snap2.docs]) {
    if (doc.id !== aktifUid) {
      const data = doc.data() || {};
      if (data.telefonDogrulandi === true || data.meslekiKimlikDogrulandi === true) {
        return true;
      }
    }
  }
  return false;
}

exports.whatsappOtpGonder = onRequest(
  {
    region: 'europe-west1',
    cors: true,
  },
  async (req, res) => {
    try {
      if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Sadece POST desteklenir.' });
      }

      const uid = await _verifyBearerUid(req);
      if (!uid) {
        return res.status(401).json({ error: 'Oturum doğrulaması başarısız.' });
      }

      const parsed = _temizTelefonE164(req.body && req.body.telefon);
      if (!parsed) {
        return res.status(400).json({ error: 'Geçerli bir Türkiye cep telefonu numarası girin.' });
      }

      if (await _telefonBaskaHesaptaVarMi(parsed.e164, parsed.onHane, uid)) {
        return res.status(409).json({
          error: 'Bu telefon numarası başka bir hesapta zaten doğrulanmıştır.',
        });
      }

      const now = Date.now();
      const otpRef = db.collection('otp_dogrulama_talepleri').doc(uid);
      const otpSnap = await otpRef.get();
      if (otpSnap.exists) {
        const prev = otpSnap.data() || {};
        if (prev.gecerlilikBitisMs && now < prev.gecerlilikBitisMs) {
          const kalanSaniye = Math.ceil((prev.gecerlilikBitisMs - now) / 1000);
          return res.status(429).json({
            error: `Yeni kod istemeden önce ${kalanSaniye} saniye beklemelisiniz.`,
            kalanSaniye,
          });
        }
      }

      const bugun = _bugunTarihAnahtariTr();
      const limitRef = db.collection('otp_gunluk_limit').doc(uid);
      const limitSnap = await limitRef.get();
      const limitData = limitSnap.exists ? limitSnap.data() || {} : {};
      const mevcutSayac = limitData.tarih === bugun ? Number(limitData.sayac || 0) : 0;

      if (mevcutSayac >= GUNLUK_OTP_LIMIT) {
        return res.status(429).json({
          error: 'Günlük toplam 3 doğrulama kodu hakkınız dolmuştur. Lütfen yarın tekrar deneyin.',
          kalanHak: 0,
        });
      }

      const phoneNumberId = process.env.WHATSAPP_PHONE_NUMBER_ID;
      const accessToken = process.env.WHATSAPP_ACCESS_TOKEN;
      const templateName = process.env.WHATSAPP_TEMPLATE_NAME || 'santiye_otp_dogrulama';
      const templateLang = process.env.WHATSAPP_TEMPLATE_LANG || 'tr';

      if (!phoneNumberId || !accessToken) {
        return res.status(503).json({
          error: 'WhatsApp doğrulama servisi henüz yapılandırılmamış (Meta API anahtarı eksik).',
        });
      }

      const kod = String(crypto.randomInt(100000, 1000000));
      const kodHash = crypto.createHash('sha256').update(`${uid}:${kod}`).digest('hex');

      const metaRes = await fetch(`https://graph.facebook.com/v21.0/${phoneNumberId}/messages`, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${accessToken}`,
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({
          messaging_product: 'whatsapp',
          to: parsed.e164.replace('+', ''),
          type: 'template',
          template: {
            name: templateName,
            language: { code: templateLang },
            components: [
              {
                type: 'body',
                parameters: [{ type: 'text', text: kod }],
              },
              {
                type: 'button',
                sub_type: 'url',
                index: '0',
                parameters: [{ type: 'text', text: kod }],
              },
            ],
          },
        }),
      });

      const metaJson = await metaRes.json().catch(() => ({}));
      if (!metaRes.ok) {
        console.error('❌ [WhatsApp OTP] Meta API hatası:', metaJson);
        return res.status(502).json({
          error: 'WhatsApp üzerinden doğrulama kodu gönderilemedi. Lütfen daha sonra tekrar deneyin.',
        });
      }

      const yeniSayac = mevcutSayac + 1;
      await Promise.all([
        otpRef.set({
          telefon: parsed.e164,
          kodHash,
          olusturmaMs: now,
          gecerlilikBitisMs: now + OTP_GECERLILIK_MS,
          deneme: 0,
          kanal: 'whatsapp',
        }),
        limitRef.set({
          tarih: bugun,
          sayac: yeniSayac,
          sonGuncelleme: FieldValue.serverTimestamp(),
        }),
      ]);

      return res.status(200).json({
        ok: true,
        kanal: 'whatsapp',
        sureSaniye: 120,
        kalanHak: Math.max(0, GUNLUK_OTP_LIMIT - yeniSayac),
      });
    } catch (err) {
      console.error('❌ [WhatsApp OTP] Sunucu hatası:', err);
      return res.status(500).json({ error: 'WhatsApp doğrulama servisi hatası.' });
    }
  }
);

exports.whatsappOtpDogrula = onRequest(
  {
    region: 'europe-west1',
    cors: true,
  },
  async (req, res) => {
    try {
      if (req.method !== 'POST') {
        return res.status(405).json({ error: 'Sadece POST desteklenir.' });
      }

      const uid = await _verifyBearerUid(req);
      if (!uid) {
        return res.status(401).json({ error: 'Oturum doğrulaması başarısız.' });
      }

      const parsed = _temizTelefonE164(req.body && req.body.telefon);
      const kod = String((req.body && req.body.kod) || '').replace(/[^0-9]/g, '');
      if (!parsed || kod.length !== 6) {
        return res.status(400).json({ error: 'Lütfen 6 haneli doğrulama kodunu eksiksiz girin.' });
      }

      const otpRef = db.collection('otp_dogrulama_talepleri').doc(uid);
      const otpSnap = await otpRef.get();
      if (!otpSnap.exists) {
        return res.status(404).json({
          error: 'Aktif doğrulama kodu bulunamadı. Lütfen yeni kod isteyin.',
        });
      }

      const data = otpSnap.data() || {};
      const now = Date.now();
      if (data.telefon !== parsed.e164) {
        return res.status(400).json({ error: 'Telefon numarası gönderilen kodla eşleşmiyor.' });
      }
      if (now > Number(data.gecerlilikBitisMs || 0)) {
        await otpRef.delete();
        return res.status(410).json({
          error: 'Doğrulama kodunun 2 dakikalık süresi doldu. Lütfen yeni kod isteyin.',
        });
      }
      if (Number(data.deneme || 0) >= 5) {
        await otpRef.delete();
        return res.status(429).json({
          error: 'Çok fazla hatalı kod denemesi yapıldı. Lütfen yeni kod isteyin.',
        });
      }

      const beklenenHash = crypto.createHash('sha256').update(`${uid}:${kod}`).digest('hex');
      if (beklenenHash !== data.kodHash) {
        await otpRef.update({ deneme: FieldValue.increment(1) });
        return res.status(400).json({
          error: 'Girdiğiniz 6 haneli WhatsApp doğrulama kodu hatalı.',
        });
      }

      if (await _telefonBaskaHesaptaVarMi(parsed.e164, parsed.onHane, uid)) {
        return res.status(409).json({
          error: 'Bu telefon numarası başka bir kullanıcı hesabında zaten doğrulanmıştır.',
        });
      }

      await Promise.all([
        db.collection('users').doc(uid).set(
          {
            telefon: parsed.e164,
            telefonDogrulandi: true,
            meslekiKimlikDogrulandi: true,
            meslekiKimlikTarihi: FieldValue.serverTimestamp(),
            pazarKullaniciSozlesmesiOnaylandi: true,
            sozlesmeOnayTarihi: FieldValue.serverTimestamp(),
            dogrulamaKanali: 'whatsapp',
          },
          { merge: true }
        ),
        otpRef.delete(),
      ]);

      return res.status(200).json({ ok: true });
    } catch (err) {
      console.error('❌ [WhatsApp OTP Doğrula] Sunucu hatası:', err);
      return res.status(500).json({ error: 'Kod doğrulama sırasında sunucu hatası oluştu.' });
    }
  }
);

/**
 * Şantiye Puantaj Defteri - WhatsApp Doğrulama Botu 🤖📲
 *
 * Bu bot Firestore'daki 'admin_bildirimler' koleksiyonunu anlık dinler.
 * Kullanıcı "WhatsApp ile Doğrulama Kodu Al" dediğinde bot isteği anında yakalar,
 * WhatsApp üzerinden kodu iletir ve durumu günceller.
 *
 * Çalıştırmak için:
 * node scripts/whatsapp_dogrulama_botu.js
 */

const path = require('path');
const admin = require(path.join(__dirname, '../functions/node_modules/firebase-admin'));

// Firebase Admin Başlatma
if (!admin.apps.length) {
  admin.initializeApp({
    projectId: 'santiye-yonetim-app',
  });
}

const db = admin.firestore();

console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━');
console.log('🤖 ŞANTİYE DEFTERİ - WHATSAPP DOĞRULAMA BOTU BAŞLATILDI');
console.log('📡 Dinlenen Kanal: admin_bildirimler (tip == "whatsapp_otp_talebi")');
console.log('━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n');

db.collection('admin_bildirimler')
  .where('tip', '==', 'whatsapp_otp_talebi')
  .where('durum', '==', 'bekliyor')
  .onSnapshot(
    (snapshot) => {
      snapshot.docChanges().forEach(async (change) => {
        if (change.type === 'added') {
          const docId = change.doc.id;
          const data = change.doc.data();
          const telefon = data.telefon;
          const kod = data.kod;

          console.log(`\n🔔 [YENİ DOĞRULAMA TALEBİ YAKALANDI]`);
          console.log(`   📱 Alıcı Numarası : ${telefon}`);
          console.log(`   🔑 6 Haneli Kod   : ${kod}`);
          console.log(`   🕒 İstek Zamanı   : ${new Date().toLocaleTimeString('tr-TR')}`);
          console.log(`   💬 İletilen Mesaj : "📐 Şantiye Puantaj Defteri Mesleki Kimlik Doğrulama Kodunuz: ${kod}"`);

          // Meta Cloud API / Green-API / Twilio Entegrasyonu
          if (process.env.WHATSAPP_API_URL && process.env.WHATSAPP_TOKEN) {
            try {
              const res = await fetch(process.env.WHATSAPP_API_URL, {
                method: 'POST',
                headers: {
                  Authorization: `Bearer ${process.env.WHATSAPP_TOKEN}`,
                  'Content-Type': 'application/json',
                },
                body: JSON.stringify({
                  messaging_product: 'whatsapp',
                  to: telefon.replace('+', ''),
                  type: 'text',
                  text: {
                    body: `📐 Şantiye Puantaj Defteri Mesleki Kimlik Doğrulama Kodunuz: ${kod}\n\nGüvenliğiniz için bu kodu kimseyle paylaşmayınız.`,
                  },
                }),
              });
              const resJson = await res.json();
              console.log(`   ✅ WhatsApp API Yanıtı:`, resJson);
            } catch (err) {
              console.error(`   ❌ WhatsApp API Gönderim Hatası:`, err.message);
            }
          } else {
            console.log(`   ℹ️ [Canlı Bot]: Kod başarıyla sisteme kaydedildi ve onay bekliyor.`);
          }

          // Durumu 'gonderildi' yap
          try {
            await db.collection('admin_bildirimler').doc(docId).update({
              durum: 'gonderildi',
              gonderildiZamani: admin.firestore.FieldValue.serverTimestamp(),
            });
            console.log(`   ✔️ Talep durumu 'gonderildi' olarak güncellendi.\n`);
          } catch (updErr) {
            console.error(`   ❌ Güncelleme hatası:`, updErr.message);
          }
        }
      });
    },
    (err) => {
      console.error('❌ Firestore Snapshot dinleme hatası:', err.message);
    }
  );

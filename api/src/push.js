"use strict";
// FCM HTTP v1 ile push bildirimi.
// Servis hesabi anahtari firebase-sa.json'dan okunur; ek paket gerekmez.
const { sorgu, tek } = require("./db");
const google = require("./google");

const KAPSAM = "https://www.googleapis.com/auth/firebase.messaging";
const ACIK = google.acik;
console.log(ACIK ? "[api] push acik - proje " + google.proje : "[api] push KAPALI - firebase-sa.json bulunamadi");

async function tokenlar(userId) {
  const u = await tek("SELECT push_enabled FROM users WHERE id = ?", [userId]).catch(() => null);
  if (u && u.push_enabled === 0) return [];
  return sorgu(
    "SELECT token FROM blv_fcm WHERE user_id = ? AND aktif = 1 ORDER BY created_at DESC LIMIT 20",
    [userId]
  );
}

async function tekGonder(token, baslik, govde, veri, erisim) {
  const mesaj = {
    message: {
      token,
      notification: { title: baslik, body: govde },
      data: Object.fromEntries(Object.entries(veri || {}).map(([k, v]) => [k, String(v)])),
      android: {
        priority: "high",
        notification: { channel_id: "buluvo_genel", sound: "default", default_vibrate_timings: true },
      },
      apns: {
        headers: { "apns-priority": "10" },
        payload: { aps: { sound: "default", badge: 1 } },
      },
    },
  };

  const adres = "https://fcm.googleapis.com/v1/projects/" + google.proje + "/messages:send";
  const yanit = await fetch(adres, {
    method: "POST",
    headers: { authorization: "Bearer " + erisim, "content-type": "application/json" },
    body: JSON.stringify(mesaj),
  });

  if (yanit.ok) return { ok: true };
  const metin = await yanit.text().catch(() => "");
  // Gecersiz/silinmis cihaz tokenini pasife al
  if (yanit.status === 404 || /UNREGISTERED|INVALID_ARGUMENT/i.test(metin)) {
    await sorgu("UPDATE blv_fcm SET aktif = 0 WHERE token = ?", [token]).catch(() => {});
    return { ok: false, olu: true };
  }
  console.error("[api] push basarisiz:", yanit.status, metin.slice(0, 200));
  return { ok: false };
}

// Bir kullaniciya bildirim gonder.
async function gonder(userId, baslik, govde, veri) {
  if (!ACIK || !userId) return { gonderilen: 0 };
  try {
    const erisim = await google.jeton(KAPSAM);
    if (!erisim) return { gonderilen: 0 };
    const satirlar = await tokenlar(userId);
    if (!satirlar.length) return { gonderilen: 0 };
    let adet = 0;
    for (const s of satirlar) {
      const r = await tekGonder(s.token, baslik, govde, veri, erisim);
      if (r.ok) adet++;
    }
    return { gonderilen: adet };
  } catch (e) {
    console.error("[api] push hatasi:", e && e.message);
    return { gonderilen: 0 };
  }
}

// Cagiranin beklemesine gerek yok: hata yutulur.
function arkaPlanda(userId, baslik, govde, veri) {
  gonder(userId, baslik, govde, veri).catch(() => {});
}

module.exports = { gonder, arkaPlanda, acik: ACIK };

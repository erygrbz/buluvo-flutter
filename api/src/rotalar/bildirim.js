"use strict";
const { sorgu, tek } = require("../db");
const { json, hata, govdeOku } = require("../util");

// POST /v1/bildirim/cihaz { token, platform }
// FCM cihaz tokeni kaydi. Katmanin kullandigi blv_fcm tablosuna yazar,
// boylece mevcut gonderim altyapisi oldugu gibi calisir.
async function cihazKaydet(req, res, kul) {
  const g = await govdeOku(req);
  const token = String(g.token || "").trim();
  const platform = String(g.platform || "android").slice(0, 16);
  if (token.length < 20) return hata(res, 400, "Gecersiz cihaz tokeni.");
  await sorgu(
    `INSERT INTO blv_fcm (user_id, token, platform, aktif, created_at)
     VALUES (?, ?, ?, 1, NOW(3))
     ON DUPLICATE KEY UPDATE user_id = VALUES(user_id), platform = VALUES(platform), aktif = 1`,
    [kul.id, token, platform]
  );
  await sorgu("UPDATE users SET push_enabled = 1 WHERE id = ?", [kul.id]).catch(() => {});
  return json(res, 200, { ok: true });
}

// POST /v1/bildirim/cihaz-sil { token }
async function cihazSil(req, res, kul) {
  const g = await govdeOku(req);
  const token = String(g.token || "").trim();
  if (token) {
    await sorgu("UPDATE blv_fcm SET aktif = 0 WHERE user_id = ? AND token = ?", [kul.id, token]);
  }
  return json(res, 200, { ok: true });
}

// GET /v1/okunmamis — alt menu rozetleri icin tek istek
async function okunmamis(req, res, kul) {
  const m = await tek(
    `SELECT COUNT(*) AS adet FROM messages ms
       JOIN matches mt ON mt.id = ms.match_id
      WHERE (mt.user_a_low = ? OR mt.user_b_high = ?)
        AND mt.closed_at IS NULL
        AND ms.sender_id <> ? AND ms.read_at IS NULL`,
    [kul.id, kul.id, kul.id]
  );
  const b = await tek(
    `SELECT COUNT(*) AS adet FROM swipes s
      WHERE s.target_id = ? AND s.action IN ('like','superlike')
        AND NOT EXISTS (SELECT 1 FROM swipes k
                         WHERE k.actor_id = ? AND k.target_id = s.actor_id)`,
    [kul.id, kul.id]
  );
  return json(res, 200, {
    ok: true,
    mesaj: Number(m && m.adet) || 0,
    begeni: Number(b && b.adet) || 0,
  });
}

module.exports = { cihazKaydet, cihazSil, okunmamis };

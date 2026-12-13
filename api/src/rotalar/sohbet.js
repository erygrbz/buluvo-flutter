"use strict";
const { sorgu, tek, siteAyar } = require("../db");
const { json, hata, govdeOku, uuid, yas } = require("../util");

// GET /v1/sohbetler
async function liste(req, res, kul) {
  const satirlar = await sorgu(
    `SELECT m.id, m.last_message_at, m.created_at,
            IF(m.user_a_low = ?, m.user_b_high, m.user_a_low) AS karsi_id,
            p.first_name, p.birth_year, p.city, u.is_demo,
            (SELECT ph.storage_key FROM photos ph
               WHERE ph.user_id = IF(m.user_a_low = ?, m.user_b_high, m.user_a_low)
                 AND ph.status = 'approved' ORDER BY ph.position ASC LIMIT 1) AS foto,
            (SELECT ms.body FROM messages ms WHERE ms.match_id = m.id ORDER BY ms.created_at DESC LIMIT 1) AS son_mesaj,
            (SELECT ms.sender_id FROM messages ms WHERE ms.match_id = m.id ORDER BY ms.created_at DESC LIMIT 1) AS son_gonderen,
            (SELECT COUNT(*) FROM messages ms
               WHERE ms.match_id = m.id AND ms.sender_id <> ? AND ms.read_at IS NULL) AS okunmamis
       FROM matches m
       JOIN users u ON u.id = IF(m.user_a_low = ?, m.user_b_high, m.user_a_low)
       LEFT JOIN profiles p ON p.user_id = u.id
      WHERE (m.user_a_low = ? OR m.user_b_high = ?)
        AND m.closed_at IS NULL
        AND u.deleted_at IS NULL
        AND NOT EXISTS (SELECT 1 FROM blv_sohbet_gizle g WHERE g.user_id = ? AND g.match_id = m.id)
      ORDER BY COALESCE(m.last_message_at, m.created_at) DESC
      LIMIT 100`,
    [kul.id, kul.id, kul.id, kul.id, kul.id, kul.id, kul.id]
  );
  return json(res, 200, {
    ok: true,
    sohbetler: satirlar.map((r) => ({
      id: r.id,
      kisi: { id: r.karsi_id, ad: r.first_name, yas: yas(r.birth_year), sehir: r.city, foto: r.foto, model: !!r.is_demo },
      sonMesaj: r.son_mesaj,
      benimMi: r.son_gonderen === kul.id,
      okunmamis: Number(r.okunmamis) || 0,
      zaman: r.last_message_at || r.created_at,
    })),
  });
}

async function sohbetBul(matchId, userId) {
  return tek(
    `SELECT id, user_a_low, user_b_high, closed_at FROM matches
      WHERE id = ? AND (user_a_low = ? OR user_b_high = ?)`,
    [matchId, userId, userId]
  );
}

// GET /v1/sohbet/:id/mesajlar
async function mesajlar(req, res, kul, url, matchId) {
  const m = await sohbetBul(matchId, kul.id);
  if (!m) return hata(res, 404, "Sohbet bulunamadi.");

  const satirlar = await sorgu(
    `SELECT id, sender_id, body, kind, media_id, media_status, read_at, created_at,
            DATE_FORMAT(created_at, '%H:%i') AS saat
       FROM messages
      WHERE match_id = ?
        AND NOT EXISTS (SELECT 1 FROM blv_mesaj_gizle h WHERE h.user_id = ? AND h.message_id = messages.id)
      ORDER BY created_at ASC
      LIMIT 500`,
    [matchId, kul.id]
  );

  // Karsidan gelenleri okundu isaretle
  await sorgu(
    "UPDATE messages SET read_at = NOW(3) WHERE match_id = ? AND sender_id <> ? AND read_at IS NULL",
    [matchId, kul.id]
  );

  return json(res, 200, {
    ok: true,
    mesajlar: satirlar.map((r) => ({
      id: r.id,
      benim: r.sender_id === kul.id,
      metin: r.body,
      tur: r.kind || "text",
      medya: r.media_id,
      saat: r.saat,
      zaman: r.created_at,
      okundu: !!r.read_at,
    })),
  });
}

// POST /v1/sohbet/:id/mesaj { metin }
async function gonder(req, res, kul, url, matchId) {
  const g = await govdeOku(req);
  const metin = String(g.metin || "").trim();
  if (!metin) return hata(res, 400, "Mesaj bos olamaz.");
  if (metin.length > 2000) return hata(res, 400, "Mesaj en fazla 2000 karakter olabilir.");

  const m = await sohbetBul(matchId, kul.id);
  if (!m) return hata(res, 404, "Sohbet bulunamadi.");
  if (m.closed_at) return hata(res, 409, "Bu sohbet kapatilmis.");

  const karsiId = m.user_a_low === kul.id ? m.user_b_high : m.user_a_low;
  const engel = await tek(
    "SELECT 1 AS v FROM blocks WHERE (blocker_id = ? AND blocked_id = ?) OR (blocker_id = ? AND blocked_id = ?) LIMIT 1",
    [kul.id, karsiId, karsiId, kul.id]
  );
  if (engel) return hata(res, 403, "Bu kisiyle mesajlasamazsiniz.");

  // Jeton: personel ve model hesaplari muaf
  const bedel = Number(await siteAyar("mesaj_jeton", 10)) || 0;
  if (bedel > 0 && !kul.staff && !kul.demo) {
    const c = await tek("SELECT jeton FROM credits WHERE user_id = ?", [kul.id]);
    const bakiye = (c && c.jeton) || 0;
    if (bakiye < bedel) return hata(res, 402, "Jeton bakiyesi yetersiz.", { gerekli: bedel, bakiye });
    const sonuc = await sorgu("UPDATE credits SET jeton = jeton - ?, updated_at = NOW(3) WHERE user_id = ? AND jeton >= ?", [bedel, kul.id, bedel]);
    if (!sonuc.affectedRows) return hata(res, 402, "Jeton bakiyesi yetersiz.");
    await sorgu(
      "INSERT INTO jeton_hareket (id, user_id, delta, reason, ref_id, balance_after, created_at) VALUES (?, ?, ?, 'mesaj', ?, ?, NOW(3))",
      [uuid(), kul.id, -bedel, matchId, bakiye - bedel]
    );
  }

  const mesajId = uuid();
  await sorgu(
    "INSERT INTO messages (id, match_id, sender_id, body, kind, created_at) VALUES (?, ?, ?, ?, 'text', NOW(3))",
    [mesajId, matchId, kul.id, metin]
  );
  await sorgu("UPDATE matches SET last_message_at = NOW(3) WHERE id = ?", [matchId]);

  return json(res, 200, { ok: true, id: mesajId });
}

module.exports = { liste, mesajlar, gonder };

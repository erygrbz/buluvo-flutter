"use strict";
const { sorgu, tek, siteAyar } = require("../db");
const { json, hata, govdeOku, uuid, yas } = require("../util");

// Deste suzgeci — katmandaki (k143) kurallarin birebir karsiligi:
//  - kendisi haric, silinmemis ve aktif hesaplar
//  - cinsiyet/aranan karsilikli uyar
//  - daha once BEGENILEN asla donmez
//  - GECILEN yalnizca son `deste_gec_saat` saat icinde haric tutulur
//  - eslesilen ve engelli (iki yonlu) haric
//  - en az bir ONAYLI fotograf sart
//  - gizli (hidden) profiller haric
const DESTE_SQL = `
SELECT u.id, u.is_demo,
       p.first_name, p.birth_year, p.gender, p.city, p.district, p.bio,
       p.occupation, p.height_cm, p.intent, p.zodiac, p.languages,
       (SELECT ph.storage_key FROM photos ph
          WHERE ph.user_id = u.id AND ph.status = 'approved'
          ORDER BY ph.position ASC LIMIT 1) AS foto
  FROM users u
  JOIN profiles p ON p.user_id = u.id
 WHERE u.id <> ?
   AND u.deleted_at IS NULL
   AND u.status = 'active'
   AND (p.hidden IS NULL OR p.hidden = 0)
   AND EXISTS (SELECT 1 FROM photos ph WHERE ph.user_id = u.id AND ph.status = 'approved')
   AND (? = 'herkes' OR p.gender = ?)
   AND (p.seeking IS NULL OR p.seeking = 'herkes' OR p.seeking = ?)
   AND NOT EXISTS (
         SELECT 1 FROM swipes s
          WHERE s.actor_id = ? AND s.target_id = u.id
            AND (s.action IN ('like','superlike')
                 OR (s.action = 'pass' AND s.created_at > NOW(3) - INTERVAL ? HOUR)))
   AND NOT EXISTS (
         SELECT 1 FROM matches m
          WHERE m.closed_at IS NULL
            AND ((m.user_a_low = LEAST(?, u.id) AND m.user_b_high = GREATEST(?, u.id))))
   AND NOT EXISTS (
         SELECT 1 FROM blocks b
          WHERE (b.blocker_id = ? AND b.blocked_id = u.id)
             OR (b.blocker_id = u.id AND b.blocked_id = ?))
 ORDER BY (p.boost_until IS NOT NULL AND p.boost_until > NOW(3)) DESC, u.is_demo ASC, RAND()
 LIMIT ?`;

async function benimProfil(id) {
  return tek("SELECT gender, seeking, birth_year, city, age_pool FROM profiles WHERE user_id = ?", [id]);
}

async function desteParams(kul, limit) {
  const p = (await benimProfil(kul.id)) || {};
  const gecSaat = Number(await siteAyar("deste_gec_saat", 24)) || 24;
  const aranan = p.seeking || "herkes";
  const benimCinsiyet = p.gender || "herkes";
  return [kul.id, aranan, aranan, benimCinsiyet, kul.id, gecSaat, kul.id, kul.id, kul.id, kul.id, limit];
}

// GET /v1/deste?limit=10
async function liste(req, res, kul, url) {
  const limit = Math.min(Math.max(Number(url.searchParams.get("limit")) || 10, 1), 30);
  const satirlar = await sorgu(DESTE_SQL, await desteParams(kul, limit));
  return json(res, 200, {
    ok: true,
    kartlar: satirlar.map((r) => ({
      id: r.id,
      ad: r.first_name,
      yas: yas(r.birth_year),
      cinsiyet: r.gender,
      sehir: r.city,
      ilce: r.district,
      hakkinda: r.bio,
      meslek: r.occupation,
      boy: r.height_cm,
      niyet: r.intent,
      burc: r.zodiac,
      diller: r.languages,
      foto: r.foto,
    })),
  });
}

// GET /v1/deste/kalan
// Not: LIMIT 1 ile cagrilirsa her zaman 1 doner; destenin bittigini anlamak icin
// gercek sayi gerekir (katmanda bu hata sayfanin surekli yenilenmesine yol acmisti).
async function kalan(req, res, kul) {
  const satirlar = await sorgu(DESTE_SQL, await desteParams(kul, 500));
  return json(res, 200, { ok: true, kalan: satirlar.length });
}

async function eslesmeKur(a, b, acan) {
  const dusuk = a < b ? a : b;
  const yuksek = a < b ? b : a;
  const mevcut = await tek(
    "SELECT id FROM matches WHERE user_a_low = ? AND user_b_high = ? AND closed_at IS NULL",
    [dusuk, yuksek]
  );
  if (mevcut) return mevcut.id;
  const id = uuid();
  await sorgu(
    "INSERT INTO matches (id, user_a_low, user_b_high, opened_by, created_at) VALUES (?, ?, ?, ?, NOW(3))",
    [id, dusuk, yuksek, acan]
  );
  return id;
}

async function kaydirmaYaz(aktor, hedef, eylem, kaynak) {
  // swipes.id NOT NULL ve varsayilansiz -> UUID elle verilir (k85 dersi)
  await sorgu(
    "INSERT INTO swipes (id, actor_id, target_id, action, source, created_at) VALUES (?, ?, ?, ?, ?, NOW(3))",
    [uuid(), aktor, hedef, eylem, kaynak]
  );
}

// POST /v1/deste/begen { hedef }
async function begen(req, res, kul) {
  const g = await govdeOku(req);
  const hedef = String(g.hedef || "").trim();
  if (!hedef || hedef === kul.id) return hata(res, 400, "Gecerli bir hedef gerekli.");

  const h = await tek("SELECT id, is_demo FROM users WHERE id = ? AND deleted_at IS NULL", [hedef]);
  if (!h) return hata(res, 404, "Kisi bulunamadi.");

  await kaydirmaYaz(kul.id, hedef, "like", "deck");

  // Karsi taraf daha once begenmis mi?
  const karsi = await tek(
    "SELECT 1 AS v FROM swipes WHERE actor_id = ? AND target_id = ? AND action IN ('like','superlike') LIMIT 1",
    [hedef, kul.id]
  );

  let matchId = null;
  if (karsi) {
    matchId = await eslesmeKur(kul.id, hedef, kul.id);
  } else if (h.is_demo) {
    // Oto-eslesme: model hesaplari aninda karsilik verir
    await kaydirmaYaz(hedef, kul.id, "like", "auto");
    matchId = await eslesmeKur(kul.id, hedef, kul.id);
  }
  return json(res, 200, { ok: true, eslesme: !!matchId, sohbet: matchId });
}

// POST /v1/deste/gec { hedef }
async function gec(req, res, kul) {
  const g = await govdeOku(req);
  const hedef = String(g.hedef || "").trim();
  if (!hedef || hedef === kul.id) return hata(res, 400, "Gecerli bir hedef gerekli.");
  await kaydirmaYaz(kul.id, hedef, "pass", "deck");
  return json(res, 200, { ok: true });
}

module.exports = { liste, kalan, begen, gec, eslesmeKur };

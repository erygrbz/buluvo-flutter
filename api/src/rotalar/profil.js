"use strict";
const { sorgu, tek } = require("../db");
const { json, hata, govdeOku, uuid, yas } = require("../util");

// GET /v1/profil/:id — baska bir uyenin profili
async function goster(req, res, kul, url, hedefId) {
  const engel = await tek(
    "SELECT 1 AS v FROM blocks WHERE (blocker_id=? AND blocked_id=?) OR (blocker_id=? AND blocked_id=?) LIMIT 1",
    [kul.id, hedefId, hedefId, kul.id]
  );
  if (engel) return hata(res, 403, "Bu profili goruntuleyemezsiniz.");

  const p = await tek(
    `SELECT u.id, u.is_demo, p.first_name, p.birth_year, p.gender, p.city, p.district,
            p.bio, p.occupation, p.education, p.height_cm, p.intent, p.zodiac,
            p.languages, p.marital_status, p.smoking, p.alkol, p.verified_at
       FROM users u JOIN profiles p ON p.user_id = u.id
      WHERE u.id = ? AND u.deleted_at IS NULL AND u.status = 'active'
        AND (p.hidden IS NULL OR p.hidden = 0)`,
    [hedefId]
  );
  if (!p) return hata(res, 404, "Profil bulunamadi.");

  const fotolar = await sorgu(
    "SELECT id, storage_key FROM photos WHERE user_id = ? AND status = 'approved' ORDER BY position ASC",
    [hedefId]
  );
  const ilgi = await sorgu(
    `SELECT i.key AS anahtar, i.label AS etiket FROM user_interests ui
       JOIN interests i ON i.key = ui.interest_key WHERE ui.user_id = ?`,
    [hedefId]
  );

  // Gizli gezinmiyorsa ziyaret kaydi (gunde bir kez)
  const ben = await tek("SELECT incognito FROM profiles WHERE user_id = ?", [kul.id]);
  if (!ben || !ben.incognito) {
    await sorgu(
      `INSERT INTO profile_views (id, viewer_id, viewed_id, day, created_at)
       SELECT ?, ?, ?, DATE_FORMAT(NOW(),'%Y-%m-%d'), NOW(3) FROM DUAL
        WHERE NOT EXISTS (SELECT 1 FROM profile_views v
                           WHERE v.viewer_id = ? AND v.viewed_id = ?
                             AND v.day = DATE_FORMAT(NOW(),'%Y-%m-%d'))`,
      [uuid(), kul.id, hedefId, kul.id, hedefId]
    ).catch(() => {});
  }

  return json(res, 200, {
    ok: true,
    profil: { ...p, yas: yas(p.birth_year), model: !!p.is_demo },
    fotograflar: fotolar,
    ilgiler: ilgi,
  });
}

// Uyenin kendi guncelleyebilecegi alanlar — baska hicbir kolona dokunulmaz.
const SERBEST = {
  bio: "varchar",
  occupation: "varchar",
  education: "varchar",
  city: "varchar",
  district: "varchar",
  languages: "varchar",
  height_cm: "int",
  smoking: "bool",
  has_children: "bool",
  wants_children: "bool",
  max_distance_km: "int",
  incognito: "bool",
  hidden: "bool",
  seeking: ["kadin", "erkek", "herkes"],
  intent: ["evlilik", "ciddi_iliski", "emin_degil", "kisa_sureli", "arkadaslik"],
  marital_status: ["bekar", "bosanmis", "dul"],
};

// PUT /v1/profil  { bio, occupation, ... }
async function guncelle(req, res, kul) {
  const g = await govdeOku(req);
  const alanlar = [];
  const degerler = [];

  for (const [ad, tur] of Object.entries(SERBEST)) {
    if (!(ad in g)) continue;
    let d = g[ad];
    if (d === null || d === "") {
      alanlar.push(`${ad} = NULL`);
      continue;
    }
    if (Array.isArray(tur)) {
      if (!tur.includes(String(d))) return hata(res, 400, `${ad} icin gecersiz deger.`);
      d = String(d);
    } else if (tur === "int") {
      d = Number(d);
      if (!Number.isFinite(d)) return hata(res, 400, `${ad} sayi olmali.`);
      d = Math.round(d);
    } else if (tur === "bool") {
      d = d === true || d === 1 || d === "1" ? 1 : 0;
    } else {
      d = String(d).slice(0, 400);
    }
    alanlar.push(`${ad} = ?`);
    degerler.push(d);
  }

  if (!alanlar.length) return hata(res, 400, "Guncellenecek alan yok.");
  degerler.push(kul.id);
  await sorgu(`UPDATE profiles SET ${alanlar.join(", ")}, updated_at = NOW(3) WHERE user_id = ?`, degerler);
  return json(res, 200, { ok: true, guncellenen: alanlar.length });
}

// POST /v1/engelle { hedef }
async function engelle(req, res, kul) {
  const g = await govdeOku(req);
  const hedef = String(g.hedef || "").trim();
  if (!hedef || hedef === kul.id) return hata(res, 400, "Gecerli bir hedef gerekli.");
  const var_ = await tek("SELECT 1 AS v FROM blocks WHERE blocker_id=? AND blocked_id=? LIMIT 1", [kul.id, hedef]);
  if (!var_) {
    await sorgu("INSERT INTO blocks (id, blocker_id, blocked_id, created_at) VALUES (?, ?, ?, NOW(3))",
      [uuid(), kul.id, hedef]);
  }
  // Acik sohbet varsa kapat
  await sorgu(
    `UPDATE matches SET closed_at = NOW(3), closed_by = ?, close_reason = 'engel'
      WHERE closed_at IS NULL AND user_a_low = LEAST(?, ?) AND user_b_high = GREATEST(?, ?)`,
    [kul.id, kul.id, hedef, kul.id, hedef]
  );
  return json(res, 200, { ok: true });
}

const SIKAYET_SEBEP = ["sahte_profil", "taciz", "dolandiricilik", "uygunsuz_icerik", "resit_degil", "diger"];

// POST /v1/sikayet { hedef, sebep, aciklama }
async function sikayet(req, res, kul) {
  const g = await govdeOku(req);
  const hedef = String(g.hedef || "").trim();
  const sebep = String(g.sebep || "diger");
  if (!hedef || hedef === kul.id) return hata(res, 400, "Gecerli bir hedef gerekli.");
  if (!SIKAYET_SEBEP.includes(sebep)) return hata(res, 400, "Gecersiz sikayet sebebi.");
  await sorgu(
    `INSERT INTO reports (id, reporter_id, reported_id, reason, detail, priority, created_at)
     VALUES (?, ?, ?, ?, ?, ?, NOW(3))`,
    [uuid(), kul.id, hedef, sebep, String(g.aciklama || "").slice(0, 2000),
     sebep === "resit_degil" || sebep === "dolandiricilik" ? 1 : 0]
  );
  return json(res, 200, { ok: true });
}

// POST /v1/hesap-sil { sebep }
// Play Store hesap silme sarti. Yumusak silme: veri korunur, hesap kapanir.
async function hesapSil(req, res, kul) {
  const g = await govdeOku(req);
  await sorgu(
    "INSERT INTO account_deletions (id, user_id, reason, created_at) VALUES (?, ?, ?, NOW(3))",
    [uuid(), kul.id, String(g.sebep || "").slice(0, 200)]
  ).catch(() => {});
  await sorgu("UPDATE users SET deleted_at = NOW(3), status = 'paused' WHERE id = ?", [kul.id]);
  await sorgu("UPDATE profiles SET hidden = 1, updated_at = NOW(3) WHERE user_id = ?", [kul.id]);
  await sorgu("UPDATE matches SET closed_at = NOW(3), close_reason = 'hesap_silindi' WHERE closed_at IS NULL AND (user_a_low = ? OR user_b_high = ?)", [kul.id, kul.id]);
  await sorgu("UPDATE sessions SET revoked_at = NOW(3) WHERE user_id = ? AND revoked_at IS NULL", [kul.id]);
  await sorgu("UPDATE blv_fcm SET aktif = 0 WHERE user_id = ?", [kul.id]).catch(() => {});
  return json(res, 200, { ok: true });
}

module.exports = { goster, guncelle, engelle, sikayet, hesapSil };

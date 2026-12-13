"use strict";
const { sorgu, tek } = require("../db");
const { json, hata, govdeOku, sifreDogrula, sifreUret, yas } = require("../util");
const { oturumAc, oturumKapat, tokenAl } = require("../oturum");

// POST /v1/kimlik/giris  { eposta, sifre }
async function giris(req, res) {
  const g = await govdeOku(req);
  const eposta = String(g.eposta || "").trim().toLowerCase();
  const sifre = String(g.sifre || "");
  if (!eposta || sifre.length < 6) return hata(res, 400, "E-posta ve en az 6 karakterli sifre gerekli.");

  const u = await tek(
    "SELECT id, status, deleted_at, password_hash FROM users WHERE email = ? AND deleted_at IS NULL",
    [eposta]
  );
  if (!u) return hata(res, 401, "E-posta veya sifre hatali.");
  if (u.status === "banned" || u.status === "suspended") return hata(res, 403, "Hesap kullanima kapali.");

  const kayit = await tek("SELECT hash FROM blv_sifre WHERE user_id = ?", [u.id]);
  const saklanan = (kayit && kayit.hash) || u.password_hash;

  if (!saklanan) {
    // Gecis donemi: sifresi olmayan hesapta ilk yazilan sifre kaydedilir.
    const serbest = await tek("SELECT value FROM site_settings WHERE setting_key = 'sifre_ilk_giris_serbest'");
    const acik = !serbest || serbest.value === "1" || serbest.value === "true";
    if (!acik) return hata(res, 409, "Bu hesapta sifre tanimli degil. Sifremi unuttum akisini kullanin.");
    await sorgu(
      "INSERT INTO blv_sifre (user_id, hash, updated_at) VALUES (?, ?, NOW(3)) ON DUPLICATE KEY UPDATE hash = VALUES(hash), updated_at = NOW(3)",
      [u.id, sifreUret(sifre)]
    );
  } else if (!sifreDogrula(sifre, saklanan)) {
    return hata(res, 401, "E-posta veya sifre hatali.");
  }

  const { token, bitis } = await oturumAc(u.id, req);
  return json(res, 200, { ok: true, token, bitis });
}

// POST /v1/kimlik/cikis
async function cikis(req, res) {
  await oturumKapat(tokenAl(req));
  return json(res, 200, { ok: true });
}

// GET /v1/ben
async function ben(req, res, kul) {
  const p = await tek(
    `SELECT p.first_name, p.birth_year, p.gender, p.seeking, p.city, p.district, p.bio,
            p.intent, p.height_cm, p.completeness, p.max_distance_km, p.boost_until,
            p.incognito, p.hidden, p.verified_at
       FROM profiles p WHERE p.user_id = ?`,
    [kul.id]
  );
  const c = await tek("SELECT jeton, boosts, super_likes, gifts FROM credits WHERE user_id = ?", [kul.id]);
  const foto = await sorgu(
    "SELECT id, storage_key, position, status FROM photos WHERE user_id = ? AND status = 'approved' ORDER BY position ASC",
    [kul.id]
  );
  return json(res, 200, {
    ok: true,
    kullanici: { id: kul.id, eposta: kul.email, personel: kul.staff, rol: kul.rol, durum: kul.durum },
    profil: p ? { ...p, yas: yas(p.birth_year) } : null,
    jeton: (c && c.jeton) || 0,
    krediler: c || null,
    fotograflar: foto,
  });
}

module.exports = { giris, cikis, ben };

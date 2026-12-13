"use strict";
const crypto = require("crypto");
const { sorgu, tek } = require("../db");
const { json, hata, govdeOku, sifreDogrula, sifreUret, yas, uuid } = require("../util");
const { oturumAc, oturumKapat, tokenAl, istemciIp } = require("../oturum");
const eposta_ = require("../eposta");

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

// --- E-posta kodu ile giris ---
// Uyelerin cogu sifre yerine e-posta kodu kullaniyor.
// Kod `otp_codes` tablosunda yalnizca sha256 ozetiyle saklanir.

function kodOzet(kod) {
  return crypto.createHash("sha256").update(String(kod)).digest("hex");
}

// POST /v1/kimlik/kod-iste { eposta }
async function kodIste(req, res) {
  const g = await govdeOku(req);
  const e = String(g.eposta || "").trim().toLowerCase();
  if (!e || !e.includes("@")) return hata(res, 400, "Gecerli bir e-posta yazin.");

  // Hesap sizdirmamak icin kayitli olmayan e-postada da ayni yanit doner.
  const u = await tek("SELECT id FROM users WHERE email = ? AND deleted_at IS NULL", [e]);

  // Hiz siniri: ayni e-postaya 60 saniyede bir
  const son = await tek(
    "SELECT created_at FROM otp_codes WHERE identifier = ? ORDER BY created_at DESC LIMIT 1",
    [e]
  );
  if (son && Date.now() - new Date(son.created_at).getTime() < 60000) {
    return hata(res, 429, "Yeni kod icin biraz bekleyin.");
  }

  if (u) {
    const kod = String(crypto.randomInt(100000, 1000000));
    await sorgu(
      `INSERT INTO otp_codes (id, identifier, channel, code_hash, attempts, expires_at, ip, created_at)
       VALUES (?, ?, 'email', ?, 0, NOW(3) + INTERVAL 10 MINUTE, ?, NOW(3))`,
      [uuid(), e, kodOzet(kod), istemciIp(req)]
    );
    const s = eposta_.kodSablonu(kod);
    try {
      await eposta_.gonder(e, s.konu, s.metin, s.html);
    } catch (hataMesaji) {
      console.error("[api] kod e-postasi gonderilemedi:", hataMesaji.message);
      return hata(res, 502, "Kod gonderilemedi, biraz sonra tekrar deneyin.");
    }
  }
  return json(res, 200, { ok: true });
}

// POST /v1/kimlik/kod-dogrula { eposta, kod }
async function kodDogrula(req, res) {
  const g = await govdeOku(req);
  const e = String(g.eposta || "").trim().toLowerCase();
  const kod = String(g.kod || "").trim();
  if (!e || kod.length !== 6) return hata(res, 400, "E-posta ve 6 haneli kod gerekli.");

  const kayit = await tek(
    `SELECT id, code_hash, attempts FROM otp_codes
      WHERE identifier = ? AND consumed_at IS NULL AND expires_at > NOW(3)
      ORDER BY created_at DESC LIMIT 1`,
    [e]
  );
  if (!kayit) return hata(res, 410, "Kodun suresi dolmus. Yeni kod isteyin.");
  if ((kayit.attempts || 0) >= 5) return hata(res, 429, "Cok fazla deneme. Yeni kod isteyin.");

  if (kayit.code_hash !== kodOzet(kod)) {
    await sorgu("UPDATE otp_codes SET attempts = attempts + 1 WHERE id = ?", [kayit.id]);
    return hata(res, 401, "Kod hatali.");
  }
  await sorgu("UPDATE otp_codes SET consumed_at = NOW(3) WHERE id = ?", [kayit.id]);

  const u = await tek(
    "SELECT id, status FROM users WHERE email = ? AND deleted_at IS NULL", [e]
  );
  if (!u) return hata(res, 404, "Bu e-postayla kayitli hesap yok.");
  if (u.status === "banned" || u.status === "suspended") {
    return hata(res, 403, "Hesap kullanima kapali.");
  }
  await sorgu("UPDATE users SET email_verified_at = COALESCE(email_verified_at, NOW(3)) WHERE id = ?", [u.id]);

  const { token, bitis } = await oturumAc(u.id, req);
  const p = await tek("SELECT user_id FROM profiles WHERE user_id = ?", [u.id]);
  return json(res, 200, { ok: true, token, bitis, profilVar: !!p });
}

module.exports = { giris, cikis, ben, kodIste, kodDogrula };

"use strict";
const { tek, sorgu } = require("../db");
const { json } = require("../util");
const ayar = require("../ayar");

// GET /v1/jeton — bakiye, son hareketler ve Play paketleri
async function durum(req, res, kul) {
  const c = await tek("SELECT jeton, boosts, super_likes, gifts FROM credits WHERE user_id = ?", [kul.id]);
  const hareket = await sorgu(
    `SELECT delta, reason, balance_after, created_at,
            DATE_FORMAT(created_at, '%d.%m.%Y %H:%i') AS zaman
       FROM jeton_hareket WHERE user_id = ? ORDER BY created_at DESC LIMIT 30`,
    [kul.id]
  );
  const paketler = ayar.playPaketler || {};
  return json(res, 200, {
    ok: true,
    jeton: (c && c.jeton) || 0,
    krediler: c || null,
    hareketler: hareket,
    // ayarlar.json: { "jeton_1000": 1050 } -> anahtar Play urun kimligi,
    // deger hesaba yazilacak gercek jeton sayisi (bonus dahil).
    paketler: Object.entries(paketler).map(([anahtar, deger]) => {
      const etiket = Number(String(anahtar).replace(/\D/g, "")) || null;
      const adet = typeof deger === "number" ? deger : etiket;
      return { playId: anahtar, urun: anahtar, adet, etiket, bonus: adet && etiket ? adet - etiket : 0 };
    }),
  });
}

module.exports = { durum };

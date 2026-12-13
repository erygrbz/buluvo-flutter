"use strict";
const crypto = require("crypto");

function uuid() {
  return crypto.randomUUID();
}

function json(res, kod, govde) {
  const metin = JSON.stringify(govde);
  res.writeHead(kod, {
    "content-type": "application/json; charset=utf-8",
    "cache-control": "no-store",
    "content-length": Buffer.byteLength(metin),
  });
  res.end(metin);
}

function hata(res, kod, mesaj, ek) {
  json(res, kod, { ok: false, hata: mesaj, ...(ek || {}) });
}

async function govdeOku(req, enCok = 256 * 1024) {
  return new Promise((coz, red) => {
    let veri = "";
    req.on("data", (p) => {
      veri += p;
      if (veri.length > enCok) {
        req.destroy();
        red(new Error("govde cok buyuk"));
      }
    });
    req.on("end", () => {
      if (!veri) return coz({});
      try { coz(JSON.parse(veri)); } catch (e) { red(new Error("gecersiz JSON")); }
    });
    req.on("error", red);
  });
}

// Katmanin kullandigi bicim: scrypt$<salt>$<hex>
function sifreDogrula(sifre, saklanan) {
  if (!saklanan || typeof saklanan !== "string") return false;
  const parca = saklanan.split("$");
  if (parca.length !== 3 || parca[0] !== "scrypt") return false;
  const [, salt, hex] = parca;
  const beklenen = Buffer.from(hex, "hex");
  const uretilen = crypto.scryptSync(sifre, salt, beklenen.length);
  return beklenen.length === uretilen.length && crypto.timingSafeEqual(beklenen, uretilen);
}

function sifreUret(sifre) {
  const salt = crypto.randomBytes(16).toString("hex");
  const hex = crypto.scryptSync(sifre, salt, 64).toString("hex");
  return `scrypt$${salt}$${hex}`;
}

function yas(dogumYili) {
  if (!dogumYili) return null;
  return new Date().getFullYear() - Number(dogumYili);
}

module.exports = { uuid, json, hata, govdeOku, sifreDogrula, sifreUret, yas };

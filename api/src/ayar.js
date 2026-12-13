"use strict";
const fs = require("fs");
const path = require("path");

// Yapilandirma: once ortam degiskenleri, yoksa mevcut uygulamanin ayarlar.json'u.
// Boylece API, canli sistemle ayni veritabanini hic kopyalamadan kullanir.
// NOT: ayarlar.json anahtarlari camelCase (playOdeme, siteAdresi); veritabani blogu kucuk harf.
function dosyadanOku() {
  const adaylar = [
    process.env.BLV_AYAR,
    path.join(process.env.HOME || "", "buluvo", "ayarlar.json"),
    path.join(__dirname, "..", "..", "ayarlar.json"),
  ].filter(Boolean);
  for (const p of adaylar) {
    try {
      return JSON.parse(fs.readFileSync(p, "utf8"));
    } catch (_) { /* sonrakini dene */ }
  }
  return {};
}

const dosya = dosyadanOku();
const v = dosya.veritabani || {};

const ayar = {
  port: Number(process.env.PORT || 3101),
  db: {
    host: process.env.DB_HOST || v.sunucu || "localhost",
    port: Number(process.env.DB_PORT || v.port || 3306),
    user: process.env.DB_USER || v.kullanici,
    password: process.env.DB_PASS || v.sifre,
    database: process.env.DB_NAME || v.ad,
  },
  // Oturum cerezi web tarafiyla ayni tabloyu (sessions) kullanir.
  oturumGun: Number(process.env.OTURUM_GUN || 30),
  smtp: dosya.smtp || null,
  playPaketler: ((dosya.playOdeme || dosya.playodeme) || {}).paketler || null,
  siteAdresi: process.env.SITE || dosya.siteAdresi || dosya.siteadresi || "https://buluvo.com",
};

if (!ayar.db.user || !ayar.db.database) {
  console.error("[api] Veritabani ayari bulunamadi (ayarlar.json veya DB_* ortam degiskenleri).");
}

module.exports = ayar;

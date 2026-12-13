"use strict";
const http = require("http");
const ayar = require("./ayar");
const { json, hata } = require("./util");
const { kullaniciCoz } = require("./oturum");
const kimlik = require("./rotalar/kimlik");
const deste = require("./rotalar/deste");
const sohbet = require("./rotalar/sohbet");

const SURUM = "api-0.1.0";

// [yol kalibi, yontem, islev, oturumGerekli]
const ROTALAR = [
  [/^\/v1\/saglik$/,                 "GET",  (req, res) => json(res, 200, { ok: true, surum: SURUM, zaman: new Date().toISOString() }), false],
  [/^\/v1\/kimlik\/giris$/,          "POST", kimlik.giris, false],
  [/^\/v1\/kimlik\/cikis$/,          "POST", kimlik.cikis, false],
  [/^\/v1\/ben$/,                    "GET",  kimlik.ben,   true],
  [/^\/v1\/deste$/,                  "GET",  deste.liste,  true],
  [/^\/v1\/deste\/kalan$/,           "GET",  deste.kalan,  true],
  [/^\/v1\/deste\/begen$/,           "POST", deste.begen,  true],
  [/^\/v1\/deste\/gec$/,             "POST", deste.gec,    true],
  [/^\/v1\/sohbetler$/,              "GET",  sohbet.liste, true],
  [/^\/v1\/sohbet\/([0-9a-f-]{36})\/mesajlar$/, "GET",  sohbet.mesajlar, true],
  [/^\/v1\/sohbet\/([0-9a-f-]{36})\/mesaj$/,    "POST", sohbet.gonder,   true],
];

function cors(res, origin) {
  res.setHeader("access-control-allow-origin", origin || "*");
  res.setHeader("access-control-allow-headers", "authorization, content-type");
  res.setHeader("access-control-allow-methods", "GET, POST, OPTIONS");
  res.setHeader("access-control-max-age", "600");
  res.setHeader("vary", "origin");
}

const sunucu = http.createServer(async (req, res) => {
  const url = new URL(req.url, "http://yerel");
  cors(res, req.headers.origin);
  if (req.method === "OPTIONS") { res.writeHead(204); return res.end(); }

  try {
    for (const [kalip, yontem, islev, oturumGerekli] of ROTALAR) {
      const esle = kalip.exec(url.pathname);
      if (!esle) continue;
      if (req.method !== yontem) return hata(res, 405, "Bu yol icin yontem desteklenmiyor.");

      let kul = null;
      if (oturumGerekli) {
        kul = await kullaniciCoz(req);
        if (!kul) return hata(res, 401, "Oturum gerekli.");
      }
      return await islev(req, res, kul, url, esle[1]);
    }
    return hata(res, 404, "Yol bulunamadi.");
  } catch (e) {
    console.error("[api] hata", url.pathname, e && e.message);
    return hata(res, 500, "Sunucu hatasi.");
  }
});

if (require.main === module) {
  sunucu.listen(ayar.port, () => console.log(`[api] ${SURUM} dinliyor: ${ayar.port}`));
}

module.exports = sunucu;

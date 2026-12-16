"use strict";
const http = require("http");
const ayar = require("./ayar");
const { json, hata } = require("./util");
const { kullaniciCoz } = require("./oturum");
const kimlik = require("./rotalar/kimlik");
const kayit = require("./rotalar/kayit");
const deste = require("./rotalar/deste");
const sohbet = require("./rotalar/sohbet");
const profil = require("./rotalar/profil");
const kesfet = require("./rotalar/kesfet");
const bildirim = require("./rotalar/bildirim");
const jeton = require("./rotalar/jeton");
const push = require("./push");

const SURUM = "api-0.3.0";
const UUID = "([0-9a-f-]{36})";

// [yol kalibi, yontem, islev, oturumGerekli]
const ROTALAR = [
  [/^\/v1\/saglik$/, "GET",
    (req, res) => json(res, 200, { ok: true, surum: SURUM, push: push.acik, zaman: new Date().toISOString() }), false],

  // kimlik
  [/^\/v1\/kimlik\/giris$/, "POST", kimlik.giris, false],
  [/^\/v1\/kimlik\/kod-iste$/, "POST", kimlik.kodIste, false],
  [/^\/v1\/kimlik\/kod-dogrula$/, "POST", kimlik.kodDogrula, false],
  [/^\/v1\/kimlik\/cikis$/, "POST", kimlik.cikis, false],
  [/^\/v1\/ben$/, "GET", kimlik.ben, true],

  // yeni uyelik
  [/^\/v1\/kayit\/kod-iste$/, "POST", kayit.kodIste, false],
  [/^\/v1\/kayit\/tamamla$/, "POST", kayit.tamamla, false],

  // deste
  [/^\/v1\/deste$/, "GET", deste.liste, true],
  [/^\/v1\/deste\/kalan$/, "GET", deste.kalan, true],
  [/^\/v1\/deste\/begen$/, "POST", deste.begen, true],
  [/^\/v1\/deste\/gec$/, "POST", deste.gec, true],

  // sohbet
  [/^\/v1\/sohbetler$/, "GET", sohbet.liste, true],
  [new RegExp(`^/v1/sohbet/${UUID}/mesajlar$`), "GET", sohbet.mesajlar, true],
  [new RegExp(`^/v1/sohbet/${UUID}/mesaj$`), "POST", sohbet.gonder, true],

  // profil ve guvenlik
  [new RegExp(`^/v1/profil/${UUID}$`), "GET", profil.goster, true],
  [/^\/v1\/profil$/, "PUT", profil.guncelle, true],
  [/^\/v1\/engelle$/, "POST", profil.engelle, true],
  [/^\/v1\/sikayet$/, "POST", profil.sikayet, true],
  [/^\/v1\/hesap-sil$/, "POST", profil.hesapSil, true],

  // kesfet, bildirim, jeton
  [/^\/v1\/kesfet$/, "GET", kesfet.liste, true],
  [/^\/v1\/bildirim\/cihaz$/, "POST", bildirim.cihazKaydet, true],
  [/^\/v1\/bildirim\/cihaz-sil$/, "POST", bildirim.cihazSil, true],
  [/^\/v1\/okunmamis$/, "GET", bildirim.okunmamis, true],
  [/^\/v1\/jeton$/, "GET", jeton.durum, true],
  [/^\/v1\/jeton\/satinalma$/, "POST", jeton.satinalma, true],
];

function cors(res, origin) {
  res.setHeader("access-control-allow-origin", origin || "*");
  res.setHeader("access-control-allow-headers", "authorization, content-type");
  res.setHeader("access-control-allow-methods", "GET, POST, PUT, OPTIONS");
  res.setHeader("access-control-max-age", "600");
  res.setHeader("vary", "origin");
}

const sunucu = http.createServer(async (req, res) => {
  const url = new URL(req.url, "http://yerel");
  cors(res, req.headers.origin);
  if (req.method === "OPTIONS") {
    res.writeHead(204);
    return res.end();
  }

  try {
    let yolVar = false;
    for (const [kalip, yontem, islev, oturumGerekli] of ROTALAR) {
      const esle = kalip.exec(url.pathname);
      if (!esle) continue;
      yolVar = true;
      if (req.method !== yontem) continue;

      let kul = null;
      if (oturumGerekli) {
        kul = await kullaniciCoz(req);
        if (!kul) return hata(res, 401, "Oturum gerekli.");
      }
      return await islev(req, res, kul, url, esle[1]);
    }
    if (yolVar) return hata(res, 405, "Bu yol icin yontem desteklenmiyor.");
    return hata(res, 404, "Yol bulunamadi.");
  } catch (e) {
    console.error("[api] hata", req.method, url.pathname, e && e.message);
    return hata(res, 500, "Sunucu hatasi.");
  }
});

// Passenger/lsnode baslangic dosyasini require ettigi icin kosulsuz dinlenir.
sunucu.listen(ayar.port, () => console.log(`[api] ${SURUM} dinliyor: ${ayar.port}`));

module.exports = sunucu;

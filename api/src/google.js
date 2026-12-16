"use strict";
// Google servis hesabi ile OAuth erisim jetonu (JWT bearer akisi).
// Hem FCM hem Play Developer API bunu kullanir.
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");

function anahtarOku() {
  const adaylar = [
    process.env.BLV_FIREBASE_SA,
    path.join(process.env.HOME || "", "buluvo", "firebase-sa.json"),
    path.join(process.env.HOME || "", "buluvo-api", "firebase-sa.json"),
    path.join(__dirname, "..", "firebase-sa.json"),
  ].filter(Boolean);
  for (const p of adaylar) {
    try {
      const j = JSON.parse(fs.readFileSync(p, "utf8"));
      if (j && j.client_email && j.private_key && j.project_id) return j;
    } catch (_) { /* sonrakini dene */ }
  }
  return null;
}

const SA = anahtarOku();
const ACIK = !!SA;

function b64url(buf) {
  return Buffer.from(buf).toString("base64")
    .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

const onbellek = new Map(); // kapsam -> { deger, bitis }

async function jeton(kapsam) {
  if (!ACIK) return null;
  const simdi = Math.floor(Date.now() / 1000);
  const k = onbellek.get(kapsam);
  if (k && k.bitis - 60 > simdi) return k.deger;

  const baslik = b64url(JSON.stringify({ alg: "RS256", typ: "JWT" }));
  const govde = b64url(JSON.stringify({
    iss: SA.client_email,
    scope: kapsam,
    aud: "https://oauth2.googleapis.com/token",
    iat: simdi,
    exp: simdi + 3600,
  }));
  const imza = crypto.createSign("RSA-SHA256")
    .update(baslik + "." + govde)
    .sign(SA.private_key);

  const yanit = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "content-type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion: baslik + "." + govde + "." + b64url(imza),
    }),
  });
  const j = await yanit.json();
  if (!yanit.ok || !j.access_token) {
    console.error("[api] google jetonu alinamadi:", yanit.status, j.error_description || j.error);
    return null;
  }
  onbellek.set(kapsam, { deger: j.access_token, bitis: simdi + Number(j.expires_in || 3600) });
  return j.access_token;
}

module.exports = {
  jeton,
  acik: ACIK,
  proje: SA ? SA.project_id : null,
  hesap: SA ? SA.client_email : null,
};

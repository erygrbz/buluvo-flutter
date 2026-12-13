"use strict";
const ayar = require("./ayar");

/// E-posta gonderimi. Yapilandirma mevcut uygulamanin ayarlar.json'undaki
/// `smtp` blogundan okunur; ayri bir kurulum gerekmez.
let tasiyici = null;
let kurulmaya_calisildi = false;

function kur() {
  if (kurulmaya_calisildi) return tasiyici;
  kurulmaya_calisildi = true;
  const s = ayar.smtp || {};
  if (!s.sunucu || !s.kullanici) {
    console.warn("[api] SMTP ayari yok, e-posta gonderilmeyecek.");
    return null;
  }
  try {
    const nodemailer = require("nodemailer");
    tasiyici = nodemailer.createTransport({
      host: s.sunucu,
      port: Number(s.port || 465),
      secure: Number(s.port || 465) === 465,
      auth: { user: s.kullanici, pass: s.sifre },
      tls: { rejectUnauthorized: s.sertifikadogrula !== false },
    });
  } catch (e) {
    console.error("[api] nodemailer yuklenemedi:", e.message);
    tasiyici = null;
  }
  return tasiyici;
}

async function gonder(alici, konu, metin, html) {
  const t = kur();
  if (!t) throw new Error("E-posta saglayicisi yapilandirilmamis.");
  const s = ayar.smtp || {};
  await t.sendMail({
    from: s.kullanici,
    to: alici,
    subject: konu,
    text: metin,
    html: html || undefined,
  });
}

function kodSablonu(kod) {
  return {
    konu: `Buluvo giris kodun: ${kod}`,
    metin: `Buluvo giris kodun: ${kod}\n\nKod 10 dakika gecerlidir. Bu istegi sen yapmadiysan bu e-postayi yok sayabilirsin.`,
    html:
      `<div style="font-family:system-ui,Segoe UI,Arial,sans-serif;max-width:420px;margin:0 auto;padding:24px">` +
      `<h2 style="margin:0 0 4px;color:#2B1B4D;letter-spacing:2px">BULUVO</h2>` +
      `<p style="color:#555;margin:0 0 20px">Giris kodun asagida.</p>` +
      `<div style="font-size:34px;font-weight:800;letter-spacing:10px;color:#9B51E0;` +
      `background:#F6F0FB;border-radius:14px;padding:18px;text-align:center">${kod}</div>` +
      `<p style="color:#777;font-size:13px;margin-top:20px">Kod 10 dakika gecerlidir. ` +
      `Bu istegi sen yapmadiysan bu e-postayi yok sayabilirsin.</p></div>`,
  };
}

module.exports = { gonder, kodSablonu };

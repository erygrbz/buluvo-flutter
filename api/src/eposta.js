"use strict";
const fs = require("fs");
const path = require("path");
const crypto = require("crypto");
const ayar = require("./ayar");

/// E-posta gonderimi — katmandaki (k130) mantigin aynisi:
/// 1) mail-ayar.json / ortam degiskenlerinden SMTP (nodemailer)
/// 2) nodemailer sendmail tasiyicisi
/// 3) dogrudan /usr/sbin/sendmail (cPanel/exim), MIME elle yazilir
/// Boylece ayarlar.json'daki bos `smtp` blogu sorun cikarmaz.

let MAIL_DOSYA = { t: 0, veri: null };

function mailDosyaOku() {
  if (MAIL_DOSYA.veri && Date.now() - MAIL_DOSYA.t < 15000) return MAIL_DOSYA.veri;
  let v = null;
  for (const p of [
    path.join(process.env.HOME || "", "buluvo", "mail-ayar.json"),
    path.join(process.cwd(), "mail-ayar.json"),
  ]) {
    try {
      const j = JSON.parse(fs.readFileSync(p, "utf8"));
      if (j && typeof j === "object") { v = j; break; }
    } catch (_) { /* sonrakini dene */ }
  }
  MAIL_DOSYA = { t: Date.now(), veri: v };
  return v;
}

function mailAyar() {
  const d = mailDosyaOku() || {};
  const e = process.env || {};
  const s = ayar.smtp || {};
  return {
    saglayici: String(d.saglayici || e.MAIL_PROVIDER || "").toLowerCase(),
    from: d.from || e.MAIL_FROM || "Buluvo <no-reply@buluvo.com>",
    sendmail: e.SENDMAIL_PATH || "/usr/sbin/sendmail",
    host: d.host || e.SMTP_HOST || s.sunucu || "",
    port: Number(d.port || e.SMTP_PORT || s.port || 0) || 0,
    user: d.user || e.SMTP_USER || s.kullanici || "",
    pass: d.pass || e.SMTP_PASS || s.sifre || "",
  };
}

function fromAdres(from) {
  const m = String(from || "").match(/<([^>]+)>/);
  return (m ? m[1] : String(from || "")).trim() || "no-reply@buluvo.com";
}

function nodemailerYukle() {
  for (const a of [path.join(process.cwd(), "node_modules", "nodemailer"), "nodemailer"]) {
    try { return require(a); } catch (_) { /* sonrakini dene */ }
  }
  return null;
}

async function gonder(kime, konu, metin, html) {
  const a = mailAyar();
  const nm = nodemailerYukle();
  const hatalar = [];

  if (nm && a.host && a.user && a.pass) {
    try {
      const t = nm.createTransport({
        host: a.host, port: a.port || 587, secure: a.port === 465,
        auth: { user: a.user, pass: a.pass }, tls: { rejectUnauthorized: false },
      });
      await t.sendMail({ from: a.from, to: kime, subject: konu, text: metin, html });
      return { ok: true, yol: "smtp" };
    } catch (e) { hatalar.push("smtp: " + (e && e.message)); }
  }

  if (nm) {
    try {
      const t = nm.createTransport({
        sendmail: true, newline: "unix", path: a.sendmail, args: ["-f", fromAdres(a.from)],
      });
      await t.sendMail({ from: a.from, to: kime, subject: konu, text: metin, html });
      return { ok: true, yol: "nodemailer-sendmail" };
    } catch (e) { hatalar.push("nm-sendmail: " + (e && e.message)); }
  }

  try {
    const cp = require("child_process");
    const sinir = "blv" + crypto.randomBytes(8).toString("hex");
    const b64 = (s) => Buffer.from(String(s), "utf8").toString("base64").replace(/(.{76})/g, "$1\r\n");
    const govde =
      "From: " + a.from + "\r\nTo: " + kime + "\r\nSubject: =?UTF-8?B?" +
      Buffer.from(konu, "utf8").toString("base64") + "?=\r\n" +
      "MIME-Version: 1.0\r\nMessage-ID: <" + crypto.randomUUID() + "@buluvo.com>\r\n" +
      "Date: " + new Date().toUTCString() + "\r\n" +
      'Content-Type: multipart/alternative; boundary="' + sinir + '"\r\n\r\n' +
      "--" + sinir + "\r\nContent-Type: text/plain; charset=UTF-8\r\n" +
      "Content-Transfer-Encoding: base64\r\n\r\n" + b64(metin) + "\r\n" +
      "--" + sinir + "\r\nContent-Type: text/html; charset=UTF-8\r\n" +
      "Content-Transfer-Encoding: base64\r\n\r\n" + b64(html) + "\r\n" +
      "--" + sinir + "--\r\n";
    await new Promise((cozul, reddet) => {
      const p = cp.spawn(a.sendmail, ["-t", "-i", "-f", fromAdres(a.from)],
        { stdio: ["pipe", "ignore", "pipe"] });
      let err = "";
      p.stderr.on("data", (d) => { err += String(d); });
      p.on("error", reddet);
      p.on("close", (kod) => kod === 0 ? cozul() : reddet(new Error("sendmail cikis " + kod + " " + err.slice(0, 200))));
      p.stdin.end(govde);
    });
    return { ok: true, yol: "sendmail" };
  } catch (e) { hatalar.push("sendmail: " + (e && e.message)); }

  throw new Error("E-posta gonderilemedi — " + hatalar.join(" | "));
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

module.exports = { gonder, kodSablonu, mailAyar };

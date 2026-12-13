"use strict";
const crypto = require("crypto");
const { sorgu, tek } = require("./db");
const { uuid } = require("./util");
const ayar = require("./ayar");

// Web tarafiyla AYNI `sessions` tablosu kullanilir:
// token istemcide tutulur, veritabaninda yalnizca sha256 ozeti saklanir.
function ozet(token) {
  return crypto.createHash("sha256").update(token).digest("hex");
}

async function oturumAc(userId, req) {
  const token = crypto.randomBytes(32).toString("hex");
  const bitis = new Date(Date.now() + ayar.oturumGun * 86400000);
  await sorgu(
    `INSERT INTO sessions (id, user_id, token_hash, user_agent, ip, expires_at, created_at)
     VALUES (?, ?, ?, ?, ?, ?, NOW(3))`,
    [uuid(), userId, ozet(token), (req.headers["user-agent"] || "").slice(0, 255), istemciIp(req), bitis]
  );
  return { token, bitis };
}

async function oturumKapat(token) {
  if (!token) return;
  await sorgu("UPDATE sessions SET revoked_at = NOW(3) WHERE token_hash = ? AND revoked_at IS NULL", [ozet(token)]);
}

function istemciIp(req) {
  const x = req.headers["x-forwarded-for"];
  const ip = (Array.isArray(x) ? x[0] : (x || "")).split(",")[0].trim() || req.socket.remoteAddress || "";
  return ip.slice(0, 45);
}

function tokenAl(req) {
  const h = req.headers.authorization || "";
  if (h.toLowerCase().startsWith("bearer ")) return h.slice(7).trim();
  return null;
}

// Istek sahibini cozer; yoksa null doner.
async function kullaniciCoz(req) {
  const token = tokenAl(req);
  if (!token) return null;
  const s = await tek(
    `SELECT s.user_id, u.status, u.is_staff, u.is_demo, u.role, u.email
       FROM sessions s JOIN users u ON u.id = s.user_id
      WHERE s.token_hash = ? AND s.revoked_at IS NULL AND s.expires_at > NOW(3)
        AND u.deleted_at IS NULL`,
    [ozet(token)]
  );
  if (!s) return null;
  if (s.status === "banned" || s.status === "suspended") return null;
  // son gorulme (en fazla dakikada bir yaz)
  sorgu("UPDATE users SET last_seen_at = NOW(3) WHERE id = ? AND (last_seen_at IS NULL OR last_seen_at < NOW(3) - INTERVAL 60 SECOND)", [s.user_id]).catch(() => {});
  return { id: s.user_id, staff: !!s.is_staff, demo: !!s.is_demo, rol: s.role, email: s.email, durum: s.status };
}

module.exports = { oturumAc, oturumKapat, kullaniciCoz, tokenAl, istemciIp, ozet };

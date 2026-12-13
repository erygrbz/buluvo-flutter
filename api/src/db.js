"use strict";
const mysql = require("mysql2/promise");
const ayar = require("./ayar");

const havuz = mysql.createPool({
  ...ayar.db,
  waitForConnections: true,
  connectionLimit: 8,
  charset: "utf8mb4_general_ci",
  timezone: "local",
  dateStrings: false,
});

async function sorgu(sql, params = []) {
  const [satirlar] = await havuz.execute(sql, params);
  return satirlar;
}

async function tek(sql, params = []) {
  const r = await sorgu(sql, params);
  return r[0] || null;
}

// site_settings uzerinden ayar okuma (web tarafiyla ayni kaynak)
const onbellek = new Map();
async function siteAyar(anahtar, varsayilan) {
  const simdi = Date.now();
  const k = onbellek.get(anahtar);
  if (k && simdi - k.t < 30000) return k.v;
  const row = await tek("SELECT value FROM site_settings WHERE setting_key = ?", [anahtar]);
  let deger = varsayilan;
  if (row && row.value != null && row.value !== "") {
    const sayi = Number(row.value);
    deger = Number.isFinite(sayi) && String(sayi) === String(row.value).trim() ? sayi : row.value;
  }
  onbellek.set(anahtar, { t: simdi, v: deger });
  return deger;
}

module.exports = { havuz, sorgu, tek, siteAyar };

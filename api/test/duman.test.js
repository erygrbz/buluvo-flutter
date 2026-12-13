"use strict";
// Baglanti gerektirmeyen duman testleri: yol eslemesi ve sifre dogrulama.
const assert = require("assert");
const { sifreUret, sifreDogrula } = require("../src/util");

let gecen = 0, kalan = 0;
function t(ad, f) { try { f(); gecen++; console.log("OK  " + ad); } catch (e) { kalan++; console.log("FAIL " + ad + " -> " + e.message); } }

t("scrypt uret/dogrula", () => {
  const h = sifreUret("Gizli1234");
  assert.ok(h.startsWith("scrypt$"));
  assert.strictEqual(sifreDogrula("Gizli1234", h), true);
  assert.strictEqual(sifreDogrula("yanlis", h), false);
});

t("bozuk hash reddedilir", () => {
  assert.strictEqual(sifreDogrula("x", "duz-metin"), false);
  assert.strictEqual(sifreDogrula("x", null), false);
});

t("sohbet yolu kalibi", () => {
  const k = /^\/v1\/sohbet\/([0-9a-f-]{36})\/mesajlar$/;
  const id = "300ca9ec-330d-4f36-a445-517577328cee";
  assert.strictEqual(k.exec("/v1/sohbet/" + id + "/mesajlar")[1], id);
  assert.strictEqual(k.exec("/v1/sohbet/kisa/mesajlar"), null);
});

console.log(`\n${gecen} OK / ${kalan} FAIL`);
process.exit(kalan ? 1 : 0);

"use strict";
const { sorgu } = require("../db");
const { json, yas } = require("../util");

// GET /v1/kesfet?limit=40
// Son eklenen onayli fotograflardan olusan izgara. Deste suzgecinden farkli:
// burada begenilenler de gorunur, ama engelli ve gizli profiller yine haric.
async function liste(req, res, kul, url) {
  const limit = Math.min(Math.max(Number(url.searchParams.get("limit")) || 40, 1), 60);
  const satirlar = await sorgu(
    `SELECT ph.id AS foto_id, ph.storage_key, ph.created_at,
            u.id AS uye_id, u.is_demo, p.first_name, p.birth_year, p.city
       FROM photos ph
       JOIN users u ON u.id = ph.user_id
       JOIN profiles p ON p.user_id = u.id
      WHERE ph.status = 'approved'
        AND u.id <> ?
        AND u.deleted_at IS NULL
        AND u.status = 'active'
        AND (p.hidden IS NULL OR p.hidden = 0)
        AND ph.position = 0
        AND NOT EXISTS (
              SELECT 1 FROM blocks b
               WHERE (b.blocker_id = ? AND b.blocked_id = u.id)
                  OR (b.blocker_id = u.id AND b.blocked_id = ?))
      ORDER BY ph.created_at DESC
      LIMIT ?`,
    [kul.id, kul.id, kul.id, limit]
  );
  return json(res, 200, {
    ok: true,
    kisiler: satirlar.map((r) => ({
      id: r.uye_id,
      ad: r.first_name,
      yas: yas(r.birth_year),
      sehir: r.city,
      foto: r.storage_key,
      model: !!r.is_demo,
    })),
  });
}

module.exports = { liste };

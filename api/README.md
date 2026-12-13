# Buluvo API (0.1.0)

Flutter uygulamasinin konusacagi temiz HTTP API. **Mevcut MySQL veritabanini
(`aisistan_buluvo`, 63 tablo) oldugu gibi kullanir** — veri tasima yoktur.
Kaynak kodu bizdedir; eski derlenmis Next uygulamasina yama atma donemi biter.

## Calistirma

```bash
npm install
node src/index.js          # varsayilan port 3101
npm test                   # baglanti gerektirmeyen duman testleri
```

Yapilandirma once ortam degiskenlerinden, yoksa `~/buluvo/ayarlar.json`
icindeki `veritabani` blogundan okunur. Ayri bir sir dosyasi gerekmez.

| Degisken | Varsayilan |
|---|---|
| `PORT` | 3101 |
| `DB_HOST` / `DB_PORT` / `DB_USER` / `DB_PASS` / `DB_NAME` | ayarlar.json |
| `OTURUM_GUN` | 30 |

## Kimlik

Web tarafiyla **ayni `sessions` tablosu** kullanilir. Istemci `token` tutar,
veritabaninda yalnizca `sha256` ozeti saklanir. Her istekte:

```
Authorization: Bearer <token>
```

Sifreler katmanin bicimiyle uyumlu: `scrypt$<salt>$<hex>`. Oncelik
`blv_sifre.hash`, yoksa `users.password_hash`. Ikisi de yoksa ve
`site_settings.sifre_ilk_giris_serbest` acikken ilk yazilan sifre kaydedilir
(gecis donemi davranisi).

## Uclar

| Yontem | Yol | Aciklama |
|---|---|---|
| GET | `/v1/saglik` | surum ve zaman |
| POST | `/v1/kimlik/giris` | `{eposta, sifre}` -> `{token, bitis}` |
| POST | `/v1/kimlik/cikis` | oturumu iptal eder |
| GET | `/v1/ben` | kullanici, profil, jeton, fotograflar |
| GET | `/v1/deste?limit=10` | deste kartlari |
| GET | `/v1/deste/kalan` | destede kac kisi kaldi |
| POST | `/v1/deste/begen` | `{hedef}` -> `{eslesme, sohbet}` |
| POST | `/v1/deste/gec` | `{hedef}` |
| GET | `/v1/sohbetler` | sohbet listesi + okunmamis sayisi |
| GET | `/v1/sohbet/:id/mesajlar` | mesajlar (karsidan gelenler okundu isaretlenir) |
| POST | `/v1/sohbet/:id/mesaj` | `{metin}` — jeton duser |

Hata govdesi her zaman `{ ok: false, hata: "..." }`. Jeton yetmezse `402`
doner ve govdede `gerekli` ile `bakiye` bulunur.

## Tasinan is kurallari

Deste suzgeci katmandaki (k143) kurallarin birebir karsiligidir:
kendisi haric; silinmemis ve `status='active'` hesaplar; karsilikli
cinsiyet/aranan uyumu; **begenilen asla donmez**; gecilen yalnizca
`site_settings.deste_gec_saat` (varsayilan 24) saat boyunca haric; eslesilen
ve iki yonlu engelli haric; **en az bir onayli fotograf sart**; gizli
profiller haric. Siralama: boost'u acik olanlar once, sonra gercek uyeler,
sonra rastgele.

Begeni: karsi taraf daha once begendiyse eslesme kurulur. Hedef **model
(`users.is_demo`)** ise aninda karsilik verilir ve eslesme kurulur
(oto-eslesme, `source='auto'`). `swipes.id` varsayilansiz oldugu icin UUID
elle verilir — bu, canlida bir kez oto-eslesmeyi tamamen bozmus bir hataydi.

`matches` cifti her zaman `user_a_low` / `user_b_high` olarak sirali tutulur.

Mesaj: `site_settings.mesaj_jeton` (varsayilan 10) kadar jeton duser,
`jeton_hareket` defterine `reason='mesaj'` olarak yazilir. Dusme kosullu
`UPDATE ... WHERE jeton >= ?` ile yapilir, yani es zamanli isteklerde bakiye
eksiye dusmez. Personel ve model hesaplari muaftir.

## Sirada

- `/v1/kesfet`, `/v1/profil` (goruntule/guncelle), fotograf yukleme
- E-posta kodu ile giris (`otp_codes`) — kod ozetleme bicimi canlida dogrulanmali
- Sohbet icin websocket (bugunku 1,5-5 sn'lik yoklama kalkar)
- Play odeme dogrulamasi, boost, jeton satin alma

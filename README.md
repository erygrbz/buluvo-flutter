# Buluvo — Flutter gecisi

Bu depo Buluvo'nun yeni mimarisini tutar.

| Klasor | Icerik |
|---|---|
| `api/` | Flutter'in konusacagi temiz HTTP API (Node + mysql2) |
| `app/` | Flutter uygulamasi (sirada) |

## Neden

Bugunku uye uygulamasi, kaynak kodu kayip bir Next.js derlemesidir; her
degisiklik bir proxy katmanina (`hukuki-katman.js`) yama olarak yaziliyor.
Yavasligin sebepleri de mimaridir: paylasimli hostingde Node surecinin
uyutulmasi (soguk baslangic), her sayfada yeniden inen 269 KB satir ici betik,
ve WebView'de her ekran gecisinin tam sayfa yuklemesi olmasi.

**Veritabani degismiyor.** Mevcut MySQL (`aisistan_buluvo`, 63 tablo) oldugu
gibi kalir; onune kaynak kodu bizde olan bir API konur, Flutter o API'ye
baglanir. Boylece gercek uyeler, fotograflar ve jeton bakiyeleri tasinmaz.

Yonetim paneli web'de kalir: `yonetim.buluvo.com`.

## Yol haritasi

1. API: kimlik, deste, sohbet ✅ (0.1.0)
2. API: kesfet, profil, fotograf yukleme, e-posta kodu ile giris
3. Sohbet icin websocket (bugunku 1,5-5 sn'lik yoklama kalkar)
4. Flutter iskeleti; ilk ekran Sohbet, sonra Deste
5. Kesfet, profil, jeton / Play odeme
6. Asamali yayin; web uye tarafi bir sure yedek kalir

# Buluvo — Flutter uygulamasi

`api.buluvo.com` uzerindeki temiz API'ye baglanan native uygulama.
Eski WebView kabugunun yerini alir: ekranlar Flutter ile cizilir,
sunucudan yalnizca veri iner.

## Yapi

```
lib/
  api.dart              API istemcisi, token saklama (shared_preferences)
  tema.dart             Buluvo renkleri ve ortak bicimler
  main.dart             giris noktasi, oturum varsa Kabuk'a gider
  ekranlar/
    giris.dart          e-posta + sifre
    kabuk.dart          alt menu (Kesfet / Mesajlar / Profil)
    deste.dart          kart destesi, begen / gec, eslesme penceresi
    sohbetler.dart      sohbet listesi, okunmamis kalin + rozet
    sohbet.dart         mesajlar, gonderme
    profil.dart         profil, jeton bakiyesi, cikis
```

## Mesaj duzeni

Istenen bicim: **kendi yazdiklarin sagda ve normal kalinlikta, karsidan
gelen her mesaj solda ve kalin.** Balon, cerceve ve arka plan yok; yazi
duz zemin uzerinde siyah.

## Calistirma

```bash
flutter pub get
flutter run
```

Surum: `pubspec.yaml` icindeki `version: 3.0.0+1100`.
Play'deki son WebView surumu 1018 (2.1.8) oldugu icin native surum
1100'den basliyor.

## Sirada

- Firebase (FCM) baglantisi: `google-services.json` eklenince bildirimler
- Kesfet, profil duzenleme, fotograf yukleme
- Jeton satin alma (Play Billing)
- Sohbet icin websocket (su an 5 sn'de bir yoklama)

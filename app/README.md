# Buluvo — Flutter uygulamasi

Eski surum (1018) buluvo.com'u WebView icinde gosteren bir kabuktu. Bu surumde
ekranlari Flutter ciziyor, veriyi `api.buluvo.com` sagliyor. Veritabani degismedi.

## Ekranlar

| Dosya | Icerik |
|---|---|
| `lib/main.dart` | Giris noktasi, oturum durumu, bildirim baslatma |
| `lib/api.dart` | API istemcisi (token, uclar, foto adresleri) |
| `lib/tema.dart` | Renkler ve Material 3 temasi |
| `lib/bildirim.dart` | FCM token kaydi, kanal, on plan bildirimleri |
| `lib/ekranlar/giris.dart` | E-posta kodu ile giris (sifreyle giris ikinci secenek) |
| `lib/ekranlar/kabuk.dart` | Alt menu: Kaydir, Kesfet, Mesajlar, Profil + rozetler |
| `lib/ekranlar/deste.dart` | Kart destesi, begen/gec, eslesme penceresi |
| `lib/ekranlar/kesfet.dart` | Fotograf izgarasi |
| `lib/ekranlar/sohbetler.dart` | Sohbet listesi (okunmamis kalin) |
| `lib/ekranlar/sohbet.dart` | Mesajlar: kendi mesajin sagda, gelen solda kalin |
| `lib/ekranlar/profil.dart` | Kendi profilin, jeton, cikis, hesap silme |
| `lib/ekranlar/profil_duzenle.dart` | Profil alanlarini duzenleme |
| `lib/ekranlar/profil_detay.dart` | Baska uyenin profili, engelle, sikayet |
| `lib/ekranlar/jeton.dart` | Bakiye, hareketler, Play paketleri |

## Derleme

`android/` klasoru depoda tutulmaz; derleme is akisi her calistirmada
`flutter create` ile uretir ve uzerine paket adi, `google-services.json` ve
imza anahtarini yazar.

**Once `derleme/aab.yml` dosyasini `.github/workflows/aab.yml` adresine kopyala.**
Sonra Actions -> Buluvo AAB -> Run workflow ile elle baslatilir.

Gerekli depo gizli anahtarlari:

| Anahtar | Icerik |
|---|---|
| `KEYSTORE_B64` | `buluvo-yeni.keystore` dosyasinin base64 hali |
| `KEYSTORE_PASSWORD` | anahtar deposu parolasi |
| `KEY_PASSWORD` | anahtar parolasi |
| `KEY_ALIAS` | `my-key-alias` |
| `GOOGLE_SERVICES_B64` | `google-services.json` dosyasinin base64 hali |

Bu degerler `erygrbz/buluvo-app` deposunun gizli anahtarlarinda duruyor;
oradan bu depoya kopyalanmasi gerekiyor. **Dikkat:** dogru anahtar
`buluvo-yeni.keystore` / `my-key-alias`. Eski `signing.keystore` Play'in
bekledigi imza degil; onunla derlenen AAB reddedilir.

## Yerel calistirma

```
cd app
flutter pub get
flutter create --platforms=android --org com.buluvo --project-name buluvo .
flutter run
```

## Yapilacaklar

- Kayit akisi (yeni uye) — su an yalnizca giris var
- Fotograf yukleme ve siralama
- Play Billing ile jeton satin alma
- Sohbette websocket (su an 5 sn'de bir yoklama)
- Boost satin alma ve sayac

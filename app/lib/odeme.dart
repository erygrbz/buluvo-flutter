import "dart:async";

import "package:in_app_purchase/in_app_purchase.dart";

import "api.dart";
import "olcum.dart";

/// Google Play uzerinden jeton satin alma.
///
/// Akis: Play'den urunler cekilir -> kullanici secer -> Play odeme ekrani ->
/// makbuz sunucuda dogrulanir -> jeton hesaba yazilir -> satin alma tamamlanir.
/// Dogrulama sunucuda yapildigi icin istemci tarafinda jeton sayisina guvenilmez.
class Odeme {
  static final InAppPurchase _play = InAppPurchase.instance;
  static StreamSubscription<List<PurchaseDetails>>? _akis;

  /// Sunucu dogrulamasi bitince cagrilir: ekran bakiyeyi tazeler.
  static void Function(String mesaj, {bool hata})? bildir;
  static void Function()? tazele;

  static bool _basladi = false;

  /// Play'den gelen urun bilgileri; satin alma olayina fiyat yazmak icin.
  static final Map<String, ProductDetails> _fiyat = {};

  /// Uygulama acilisinda bir kez. Yarim kalan satin almalar da burada toplanir.
  static Future<void> baslat() async {
    if (_basladi) return;
    _basladi = true;
    _akis = _play.purchaseStream.listen(
      _akisGeldi,
      onError: (_) => bildir?.call("Ödeme servisine ulaşılamadı.", hata: true),
    );
    await _play.restorePurchases().catchError((_) {});
  }

  static Future<void> kapat() async {
    await _akis?.cancel();
    _akis = null;
    _basladi = false;
  }

  static Future<bool> kullanilabilir() => _play.isAvailable();

  /// Play'deki urun bilgileri (fiyat, para birimi) — sunucudaki paket
  /// kimlikleriyle eslestirilir.
  static Future<Map<String, ProductDetails>> urunler(Set<String> kimlikler) async {
    if (kimlikler.isEmpty) return {};
    final y = await _play.queryProductDetails(kimlikler);
    for (final u in y.productDetails) {
      _fiyat[u.id] = u;
    }
    return {for (final u in y.productDetails) u.id: u};
  }

  /// Satin almayi baslatir. Sonuc purchaseStream uzerinden gelir.
  static Future<void> satinAl(ProductDetails urun) async {
    final param = PurchaseParam(productDetails: urun);
    await _play.buyConsumable(purchaseParam: param, autoConsume: false);
  }

  /// VIP abonelik urun kimlikleri. Makbuz bunlara gore yonlendirilir.
  static const vipKimlikler = {"vip_hafta", "vip_ay", "vip_3ay"};

  /// Abonelik satin almasi. Jetondan farkli olarak tuketilmez.
  static Future<void> satinAlAbonelik(ProductDetails urun) async {
    final param = PurchaseParam(productDetails: urun);
    await _play.buyNonConsumable(purchaseParam: param);
  }

  /// Play'deki yarim kalmis satin almalari yeniden okur.
  static Future<void> geriYukle() => _play.restorePurchases();

  static Future<void> _akisGeldi(List<PurchaseDetails> liste) async {
    for (final s in liste) {
      switch (s.status) {
        case PurchaseStatus.pending:
          break;

        case PurchaseStatus.error:
          bildir?.call(s.error?.message ?? "Satın alma tamamlanamadı.", hata: true);
          if (s.pendingCompletePurchase) await _play.completePurchase(s);
          break;

        case PurchaseStatus.canceled:
          if (s.pendingCompletePurchase) await _play.completePurchase(s);
          break;

        case PurchaseStatus.purchased:
        case PurchaseStatus.restored:
          await _dogrula(s);
          break;
      }
    }
  }

  static Future<void> _dogrula(PurchaseDetails s) async {
    final makbuz = s.verificationData.serverVerificationData;
    if (makbuz.isEmpty) return;

    if (vipKimlikler.contains(s.productID)) {
      await _vipDogrula(s, makbuz);
      return;
    }

    try {
      final d = await Api.jetonSatinalma(
        urun: s.productID,
        token: makbuz,
        siparis: s.purchaseID,
      );

      // Dogrulandi: Play'e tamamlandi bilgisi gonderilir, boylece
      // urun yeniden satin alinabilir hale gelir.
      if (s.pendingCompletePurchase) await _play.completePurchase(s);

      final eklenen = d["eklenen"];
      if (d["zatenIslendi"] != true) {
        final u = _fiyat[s.productID];
        unawaited(Olcum.jetonAlindi(
          urun: s.productID,
          tutar: u?.rawPrice,
          paraBirimi: u?.currencyCode,
          jeton: eklenen is num ? eklenen.toInt() : null,
        ));
      }
      if (d["zatenIslendi"] == true) {
        tazele?.call();
      } else if (eklenen is num && eklenen > 0) {
        bildir?.call("$eklenen jeton hesabına eklendi.");
        tazele?.call();
      }
    } on ApiHata catch (e) {
      // 503: dogrulama gecici olarak yapilamiyor -> makbuz tamamlanmaz,
      // bir sonraki acilista restorePurchases ile yeniden denenir.
      if (e.kod == 503) {
        bildir?.call("Ödeme alındı, jeton birazdan yüklenecek.", hata: true);
      } else {
        bildir?.call(e.mesaj, hata: true);
        if (s.pendingCompletePurchase) await _play.completePurchase(s);
      }
    } catch (_) {
      bildir?.call("Ödeme alındı, jeton birazdan yüklenecek.", hata: true);
    }
  }

  /// VIP aboneligi: makbuz sunucuda dogrulanir, uyelik orada acilir.
  static Future<void> _vipDogrula(PurchaseDetails s, String makbuz) async {
    try {
      final d = await Api.vipSatinalma(playId: s.productID, token: makbuz);
      if (s.pendingCompletePurchase) await _play.completePurchase(s);
      if (d["tekrar"] != true) {
        final u = _fiyat[s.productID];
        unawaited(Olcum.vipBasladi(
          urun: s.productID,
          tutar: u?.rawPrice,
          paraBirimi: u?.currencyCode,
        ));
        bildir?.call("VIP üyeliğin başladı.");
      }
      tazele?.call();
    } on ApiHata catch (e) {
      if (e.kod == 503) {
        bildir?.call("Ödeme alındı, üyeliğin birazdan açılacak.", hata: true);
      } else {
        bildir?.call(e.mesaj, hata: true);
        if (s.pendingCompletePurchase) await _play.completePurchase(s);
      }
    } catch (_) {
      bildir?.call("Ödeme alındı, üyeliğin birazdan açılacak.", hata: true);
    }
  }
}

import "package:google_sign_in/google_sign_in.dart";

import "api.dart";

/// Google ile giris.
///
/// Akis: Google hesabi secilir -> idToken alinir -> sunucuda dogrulanir ->
/// Buluvo oturumu acilir. Sifre hicbir asamada uygulamaya girilmez.
class GoogleGiris {
  static final GoogleSignIn _google = GoogleSignIn(
    scopes: const ["email", "profile"],
  );

  /// Oturum acar. Donen deger: profil tamamlanmis mi.
  /// Kullanici vazgecerse null doner.
  static Future<bool?> girisYap() async {
    final hesap = await _google.signIn();
    if (hesap == null) return null; // kullanici vazgecti

    final kimlik = await hesap.authentication;
    final idToken = kimlik.idToken;
    if (idToken == null || idToken.isEmpty) {
      throw ApiHata(0, "Google kimligi alinamadi. Tekrar deneyin.");
    }

    return Api.googleGiris(idToken);
  }

  /// Cikista Google oturumunu da birakir ki bir dahaki giriste hesap sorulsun.
  static Future<void> cikis() async {
    try {
      await _google.signOut();
    } catch (_) {
      // Google oturumu zaten kapaliysa sorun degil
    }
  }
}

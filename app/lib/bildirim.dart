import "package:firebase_core/firebase_core.dart";
import "package:firebase_messaging/firebase_messaging.dart";
import "package:flutter_local_notifications/flutter_local_notifications.dart";
import "api.dart";

/// Anlik bildirim. Token sunucuya kaydedilir; gonderimi mevcut altyapi yapar.
/// Uygulama kapaliyken bildirimi dogrudan Android sistem tepsisi gosterir
/// (bildirim govdeli FCM mesaji), acikken asagidaki yerel kanal gosterir.
const AndroidNotificationChannel kKanal = AndroidNotificationChannel(
  "blv_bildirim_v2",
  "Buluvo bildirimleri",
  description: "Mesaj, beğeni ve eşleşme bildirimleri",
  importance: Importance.max,
);

final FlutterLocalNotificationsPlugin _yerel = FlutterLocalNotificationsPlugin();

@pragma("vm:entry-point")
Future<void> arkaPlanMesaji(RemoteMessage m) async {
  await Firebase.initializeApp();
  // Govdeli bildirimleri sistem gosterir; burada ek is yapilmaz.
}

class Bildirim {
  static String? sonToken;

  static Future<void> baslat() async {
    try {
      await Firebase.initializeApp();
    } catch (_) {
      return; // google-services.json yoksa uygulama yine de acilir
    }

    await _yerel.initialize(
      const InitializationSettings(
        android: AndroidInitializationSettings("@mipmap/ic_launcher"),
      ),
    );
    await _yerel
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.createNotificationChannel(kKanal);

    FirebaseMessaging.onBackgroundMessage(arkaPlanMesaji);
    await FirebaseMessaging.instance.requestPermission(alert: true, badge: true, sound: true);

    FirebaseMessaging.onMessage.listen((m) {
      final b = m.notification;
      if (b == null) return;
      _yerel.show(
        b.hashCode,
        b.title,
        b.body,
        NotificationDetails(
          android: AndroidNotificationDetails(
            kKanal.id,
            kKanal.name,
            channelDescription: kKanal.description,
            importance: Importance.max,
            priority: Priority.high,
          ),
        ),
      );
    });

    FirebaseMessaging.instance.onTokenRefresh.listen(_kaydet);
    final t = await FirebaseMessaging.instance.getToken();
    if (t != null) await _kaydet(t);
  }

  static Future<void> _kaydet(String token) async {
    sonToken = token;
    if (!Api.oturumVar) return;
    try {
      await Api.cihazKaydet(token, "android");
    } catch (_) {
      // oturum acilinca tekrar denenir
    }
  }

  /// Giris yapildiktan sonra cagrilir.
  static Future<void> oturumAcildi() async {
    final t = sonToken ?? await FirebaseMessaging.instance.getToken();
    if (t != null) await _kaydet(t);
  }

  static Future<void> oturumKapandi() async {
    final t = sonToken;
    if (t == null) return;
    try {
      await Api.cihazSil(t);
    } catch (_) {}
  }
}

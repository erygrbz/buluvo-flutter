#!/usr/bin/env bash
# Imzali .aab uretir. Gereken ortam degiskenleri (is akisindan gelir):
#   KEYSTORE_B64 KEYSTORE_PASSWORD KEY_PASSWORD KEY_ALIAS GOOGLE_SERVICES_B64
#   SURUM KOD
set -euo pipefail
cd "$(dirname "$0")/../app"

eksik=""
for d in KEYSTORE_B64 KEYSTORE_PASSWORD KEY_PASSWORD KEY_ALIAS GOOGLE_SERVICES_B64; do
  [ -z "${!d:-}" ] && eksik="$eksik $d"
done
if [ -n "$eksik" ]; then
  echo "::error::Eksik depo gizli anahtarlari:$eksik"
  echo "GitHub -> Settings -> Secrets and variables -> Actions altindan ekleyin."
  exit 1
fi

flutter create --platforms=android --org com.buluvo --project-name buluvo .
rm -rf test

# --- Paket adini com.buluvo.app olarak duzelt (google-services.json uyumu) ---
python3 - <<'PY'
from pathlib import Path
import re, shutil

bg = Path("android/app/build.gradle.kts")
s = bg.read_text()
s = s.replace('namespace = "com.buluvo.buluvo"', 'namespace = "com.buluvo.app"')
s = s.replace('applicationId = "com.buluvo.buluvo"', 'applicationId = "com.buluvo.app"')
bg.write_text(s)
print("build.gradle.kts: com.buluvo.app")

for mk in Path("android/app/src").rglob("MainActivity.kt"):
    t = mk.read_text()
    if "com.buluvo.buluvo" in t:
        mk.write_text(t.replace("com.buluvo.buluvo", "com.buluvo.app"))
        print(f"MainActivity.kt: com.buluvo.app ({mk})")

for mf in Path("android/app/src").rglob("AndroidManifest.xml"):
    t = mf.read_text()
    if "com.buluvo.buluvo" in t:
        mf.write_text(t.replace("com.buluvo.buluvo", "com.buluvo.app"))
        print(f"AndroidManifest: com.buluvo.app ({mf})")

for variant in ["main", "debug", "profile"]:
    old = Path(f"android/app/src/{variant}/kotlin/com/buluvo/buluvo")
    new = Path(f"android/app/src/{variant}/kotlin/com/buluvo/app")
    if old.is_dir() and not new.is_dir():
        new.mkdir(parents=True, exist_ok=True)
        for f in old.iterdir():
            shutil.move(str(f), str(new / f.name))
        try: old.rmdir()
        except: pass
        print(f"kotlin dizin: {variant} -> com/buluvo/app")
print("paket adi duzeltme tamam")
PY

# --- Core library desugaring (DUZELTILMIS v4 - dependencies blogu yoksa olustur) ---
python3 - <<'PY'
from pathlib import Path
p = Path("android/app/build.gradle.kts")
s = p.read_text()
if "isCoreLibraryDesugaringEnabled" not in s:
    s = s.replace("compileOptions {",
        "compileOptions {\n        isCoreLibraryDesugaringEnabled = true", 1)
    print("desugaring flag eklendi")

if "coreLibraryDesugaring" not in s:
    idx = s.rfind("dependencies {")
    if idx >= 0:
        insert_at = idx + len("dependencies {")
        s = s[:insert_at] + '\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")' + s[insert_at:]
        print("desugaring dep: mevcut dependencies bloguna eklendi")
    else:
        # Yeni Flutter template'inde dependencies blogu yok — olustur
        s += '\n\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
        print("desugaring dep: yeni dependencies blogu olusturuldu")

# Dogrulama
if "coreLibraryDesugaring" in s and "isCoreLibraryDesugaringEnabled" in s:
    print("desugaring OK — flag + dependency tamam")
else:
    print("HATA: desugaring eksik!")
    import sys; sys.exit(1)

p.write_text(s)
PY

# --- Gradle ag dayanikliligi ---
mkdir -p "$HOME/.gradle"
cat >> "$HOME/.gradle/gradle.properties" <<'PROP'
org.gradle.daemon=false
org.gradle.parallel=true
org.gradle.jvmargs=-Xmx4g
systemProp.org.gradle.internal.http.socketTimeout=120000
systemProp.org.gradle.internal.http.connectionTimeout=60000
systemProp.org.gradle.internal.http.retryCount=5
PROP

# Maven Central'in GitHub Actions IP'lerine uyguladigi 429 limitini asmak icin
# Google'in resmi Maven Central aynasi YALNIZCA kutuphane cozumlemesine eklenir.
# Eklenti deposuna (pluginManagement) dokunulmaz: ayna Gradle Plugin Portal'i
# yansitmadigi icin Kotlin eklentisi orada bulunamiyor.
mkdir -p "$HOME/.gradle"
cat > "$HOME/.gradle/init.gradle" <<'INIT'
def ayna = "https://maven-central.storage-download.googleapis.com/maven2/"

settingsEvaluated { settings ->
  try {
    settings.dependencyResolutionManagement.repositories {
      maven { url ayna }
    }
  } catch (ignored) { }
}
INIT
echo "maven aynasi OK"

# --- Uygulama simgesi: Buluvo logosu (gecisli kare + kalp + BULUVO) ---
python3 -m pip install --quiet --disable-pip-version-check Pillow 2>/dev/null || true
python3 - <<'SIMGE' || echo "simge adimi atlandi (derleme etkilenmez)"
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont

B = 512
duraklar = [(0.0, (0xFF, 0x6B, 0xA8)), (0.50, (0xF2, 0x54, 0x9D)), (1.0, (0xD8, 0x3E, 0x9E))]

def renk(t):
    for i in range(len(duraklar) - 1):
        t0, c0 = duraklar[i]
        t1, c1 = duraklar[i + 1]
        if t0 <= t <= t1:
            o = (t - t0) / (t1 - t0)
            return tuple(round(c0[k] + (c1[k] - c0[k]) * o) for k in range(3))
    return duraklar[-1][1]

gec = Image.new("RGB", (B, B))
pg = gec.load()
for y in range(B):
    for x in range(B):
        pg[x, y] = renk((x + y) / (2 * (B - 1)))

im = Image.new("RGBA", (B, B), (0, 0, 0, 0))
maske = Image.new("L", (B, B), 0)
ImageDraw.Draw(maske).rounded_rectangle([0, 0, B - 1, B - 1], radius=int(B * 0.225), fill=255)
im.paste(gec, (0, 0), maske)

ciz = ImageDraw.Draw(im)
nokta = []
for i in range(721):
    t = math.radians(i * 0.5)
    x = 16 * math.sin(t) ** 3
    y = 13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)
    nokta.append((B / 2 + x * (B / 54), B * 0.385 - y * (B / 54)))
ciz.polygon(nokta, fill=(255, 255, 255, 255))

yazi = None
for y in ["/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
          "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"]:
    try:
        yazi = ImageFont.truetype(y, int(B * 0.148))
        break
    except Exception:
        pass
if yazi:
    m = "BULUVO"
    k = ciz.textbbox((0, 0), m, font=yazi)
    ciz.text(((B - (k[2] - k[0])) / 2 - k[0], B * 0.715), m, font=yazi, fill=(255, 255, 255, 255))

for dpi, boy in [("mdpi", 48), ("hdpi", 72), ("xhdpi", 96), ("xxhdpi", 144), ("xxxhdpi", 192)]:
    d = Path("android/app/src/main/res/mipmap-" + dpi)
    d.mkdir(parents=True, exist_ok=True)
    im.resize((boy, boy), Image.LANCZOS).save(d / "ic_launcher.png")
print("uygulama simgesi yazildi")
SIMGE

# --- Manifest ---
M=android/app/src/main/AndroidManifest.xml
sed -i 's/android:label="[^"]*"/android:label="Buluvo"/' "$M"
grep -q POST_NOTIFICATIONS "$M" || sed -i \
  's|<application|<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application|' "$M"
# Konum izinleri: geolocator bunlari kendi eklemiyor, uygulamanin bildirmesi gerekiyor.
grep -q ACCESS_COARSE_LOCATION "$M" || sed -i \
  's|<application|<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION"/>\n    <application|' "$M"
grep -q ACCESS_FINE_LOCATION "$M" || sed -i \
  's|<application|<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION"/>\n    <application|' "$M"
# Reklam kimligi izni: Play beyani "kullaniyor" oldugu icin manifestte bulunmali (1132+).
grep -q 'gms.permission.AD_ID' "$M" || sed -i \
  's|<application|<uses-permission android:name="com.google.android.gms.permission.AD_ID"/>\n    <application|' "$M"
grep -q default_notification_channel_id "$M" || sed -i \
  's|</application>|    <meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="blv_bildirim_v2"/>\n    </application>|' "$M"

# --- Meta (Facebook) uygulama olaylari ---
# App ID sayisal oldugu icin manifeste DOGRUDAN yazilmaz: Android onu int
# olarak okuyup basamak kaybediyor. Bu yuzden string kaynagi uzerinden verilir.
mkdir -p android/app/src/main/res/values
cat > android/app/src/main/res/values/buluvo_meta.xml <<'XML'
<?xml version="1.0" encoding="utf-8"?>
<resources>
    <string name="facebook_app_id">3280464072285960</string>
    <string name="facebook_client_token">a8e04923316e67aff1e4309b308fe2a8</string>
</resources>
XML
grep -q "com.facebook.sdk.ApplicationId" "$M" || sed -i \
  's|</application>|    <meta-data android:name="com.facebook.sdk.ApplicationId" android:value="@string/facebook_app_id"/>\n        <meta-data android:name="com.facebook.sdk.ClientToken" android:value="@string/facebook_client_token"/>\n    </application>|' "$M"
echo "Meta uygulama olaylari: manifest + string kaynagi tamam"

# --- Firebase ---
echo "$GOOGLE_SERVICES_B64" | base64 -d > android/app/google-services.json
python3 - <<'PY'
import re
from pathlib import Path

s = Path("android/settings.gradle.kts")
t = s.read_text()
if "google-services" not in t:
    t = re.sub(
        r'(id\("com\.android\.application"\)[^\n]*)',
        r'\1\n    id("com.google.gms.google-services") version "4.4.2" apply false',
        t, count=1)
    s.write_text(t)
    print("settings.gradle.kts: google-services eklendi")

a = Path("android/app/build.gradle.kts")
u = a.read_text()
if "google-services" not in u:
    u = u.replace('id("com.android.application")',
                  'id("com.android.application")\n    id("com.google.gms.google-services")', 1)
    a.write_text(u)
    print("build.gradle.kts: google-services eklendi")
PY

# --- Imza (DUZELTILMIS v3 - import ile) ---
echo "$KEYSTORE_B64" | base64 -d > android/app/buluvo.keystore
printf 'storePassword=%s\nkeyPassword=%s\nkeyAlias=%s\nstoreFile=buluvo.keystore\n' \
  "$KEYSTORE_PASSWORD" "$KEY_PASSWORD" "$KEY_ALIAS" > android/key.properties

# Keystore icerik dogrulamasi
echo "--- Keystore dogrulama ---"
keytool -list -keystore android/app/buluvo.keystore -storepass "$KEYSTORE_PASSWORD" -alias "$KEY_ALIAS" 2>&1 | head -5
echo "--- ---"

python3 - <<'PY'
import re
from pathlib import Path

p = Path("android/app/build.gradle.kts")
s = p.read_text()

# 1) signingConfigs TANIM BLOGU ekle (henuz yoksa)
if 'create("yayin")' not in s:
    # Kotlin DSL'de import dosyanin en basina gider
    if "import java.util.Properties" not in s:
        s = "import java.util.Properties\n\n" + s
        print("import java.util.Properties eklendi (dosya basi)")

    # key.properties okuma kodu — simdi sadece Properties() (import yuklendi)
    imza_blok = '''val anahtarDosya = rootProject.file("key.properties")
val anahtar = Properties()
if (anahtarDosya.exists()) { anahtar.load(anahtarDosya.inputStream()) }

'''
    # signingConfigs blogu android { in hemen icine
    signing_block = """    signingConfigs {
        create("yayin") {
            keyAlias = anahtar.getProperty("keyAlias")
            keyPassword = anahtar.getProperty("keyPassword")
            storeFile = file(anahtar.getProperty("storeFile") ?: "buluvo.keystore")
            storePassword = anahtar.getProperty("storePassword")
        }
    }"""
    # android { satirini bul ve hemen altina signingConfigs ekle
    s = s.replace("android {", imza_blok + "android {\n" + signing_block, 1)
    print("signingConfigs TANIM blogu eklendi")
else:
    print("signingConfigs tanim blogu zaten var, atliyor")

# 2) Release buildType'da signingConfig'i degistir
patterns = [
    (r'signingConfig\s*=\s*signingConfigs\s*\.\s*getByName\s*\(\s*"debug"\s*\)',
     'signingConfig = signingConfigs.getByName("yayin")'),
    (r'signingConfig\s*=\s*signingConfigs\s*\[\s*"debug"\s*\]',
     'signingConfig = signingConfigs.getByName("yayin")'),
    (r'signingConfig\s*=\s*signingConfigs\s*\.\s*debug\b',
     'signingConfig = signingConfigs.getByName("yayin")'),
]

replaced = False
for pat, repl in patterns:
    if re.search(pat, s):
        s = re.sub(pat, repl, s)
        print(f"signingConfig degistirildi: {pat[:50]}...")
        replaced = True
        break

# 3) Hicbir pattern eslesmezse, release bloguna signingConfig ekle
if not replaced:
    m = re.search(r'(release\s*\{[^}]*)', s)
    if m:
        release_block = m.group(1)
        if 'signingConfig' not in release_block:
            new_release = release_block + '\n            signingConfig = signingConfigs.getByName("yayin")'
            s = s.replace(release_block, new_release, 1)
            print("signingConfig release bloguna eklendi (yeni satir)")
        else:
            print("UYARI: release blogunda zaten signingConfig var ama degistiremedim!")
    else:
        bt_match = re.search(r'(buildTypes\s*\{)', s)
        if bt_match:
            s = s.replace(bt_match.group(1),
                bt_match.group(1) + '\n        release {\n            signingConfig = signingConfigs.getByName("yayin")\n        }', 1)
            print("release buildType + signingConfig eklendi")
        else:
            print("HATA: buildTypes blogu bulunamadi!")

p.write_text(s)

# DOGRULAMA
final = p.read_text()

has_import = "import java.util.Properties" in final
has_def = 'create("yayin")' in final
has_ref = 'signingConfigs.getByName("yayin")' in final
has_desugar_dep = 'coreLibraryDesugaring(' in final
has_desugar_flag = 'isCoreLibraryDesugaringEnabled' in final
print(f"\nimport Properties: {'OK' if has_import else 'EKSIK'}")
print(f"Tanim blogu (create yayin): {'OK' if has_def else 'EKSIK'}")
print(f"Referans (getByName yayin): {'OK' if has_ref else 'EKSIK'}")
print(f"Desugaring flag: {'OK' if has_desugar_flag else 'EKSIK'}")
print(f"Desugaring dependency: {'OK' if has_desugar_dep else 'EKSIK'}")

if has_import and has_def and has_ref and has_desugar_dep and has_desugar_flag:
    print("DOGRULAMA OK: yayin signingConfig + desugaring tam")
else:
    print("HATA: yapilandirma eksik! Derleme basarisiz olacak.")
    import sys; sys.exit(1)
PY


# Maven Central/Gradle plugin portal zaman zaman 429 (Too Many Requests)
# donuyor; bu ag kaynakli gecici hata derlemeyi dusurmesin diye yeniden denenir.
derle() {
  local deneme=1 ust=4 bekle=30
  while true; do
    if "$@"; then return 0; fi
    if [ "$deneme" -ge "$ust" ]; then
      echo "Derleme $ust denemede de basarisiz oldu."
      return 1
    fi
    echo "Derleme basarisiz (deneme $deneme/$ust). ${bekle}sn bekleyip yeniden denenecek..."
    sleep "$bekle"
    deneme=$((deneme + 1))
    bekle=$((bekle * 2))
  done
}

flutter pub get
flutter analyze --no-fatal-infos
derle flutter build appbundle --release --build-name="${SURUM:-3.0.0}" --build-number="${KOD:-1100}"

AAB=build/app/outputs/bundle/release/app-release.aab
ls -la "$AAB"

# AAB imza dogrulamasi
echo "--- AAB imza kontrolu ---"
unzip -p "$AAB" META-INF/ANDROIDD.RSA > /tmp/aab-cert.rsa 2>/dev/null || \
unzip -p "$AAB" META-INF/*.RSA > /tmp/aab-cert.rsa 2>/dev/null || true

if [ -s /tmp/aab-cert.rsa ]; then
  CERT_CN=$(keytool -printcert -file /tmp/aab-cert.rsa 2>/dev/null | grep "Owner:" | head -1)
  echo "Sertifika: $CERT_CN"
  if echo "$CERT_CN" | grep -qi "Android Debug"; then
    echo "::error::AAB DEBUG anahtari ile imzalanmis! Imzalama yapilandirmasi hatali."
    exit 1
  fi
  echo "AAB dogru anahtarla imzalandi."
else
  echo "UYARI: RSA sertifikasi cikarilam adi, elle kontrol edin."
fi

echo "Imzali AAB hazir: $AAB"

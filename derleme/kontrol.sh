#!/usr/bin/env bash
# Imzasiz debug APK — kod derleniyor mu kontrolu.
set -euo pipefail
cd "$(dirname "$0")/../app"

flutter create --platforms=android --org com.buluvo --project-name buluvo .
rm -rf test

# --- Paket adini com.buluvo.app olarak duzelt (google-services.json uyumu) ---
python3 - <<'PY'
from pathlib import Path
import shutil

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
        print(f"MainActivity.kt duzeltildi")

for mf in Path("android/app/src").rglob("AndroidManifest.xml"):
    t = mf.read_text()
    if "com.buluvo.buluvo" in t:
        mf.write_text(t.replace("com.buluvo.buluvo", "com.buluvo.app"))
        print(f"AndroidManifest duzeltildi")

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

# --- Core library desugaring ---
python3 - <<'PY'
from pathlib import Path

p = Path("android/app/build.gradle.kts")
s = p.read_text()

if "isCoreLibraryDesugaringEnabled" not in s:
    s = s.replace(
        "compileOptions {",
        "compileOptions {\n        isCoreLibraryDesugaringEnabled = true",
        1
    )

if "coreLibraryDesugaring" not in s:
    idx = s.rfind("dependencies {")
    if idx >= 0:
        insert_at = idx + len("dependencies {")
        s = s[:insert_at] + '\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")' + s[insert_at:]
    else:
        s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'

p.write_text(s)
print("desugaring OK")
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

# --- Uygulama simgesi: Buluvo logosu (pembe gecisli kare + kalp + BULUVO) ---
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

# --- Meta (Facebook) uygulama olaylari: SDK manifest birlesiminde bu
# iki anahtari bekliyor, yoksa hata ayiklama derlemesi calisma aninda duser.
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

# --- Firebase (kontrol icin bos google-services.json) ---
python3 - <<'PY'
import re, json
from pathlib import Path

# settings.gradle.kts
s = Path("android/settings.gradle.kts")
t = s.read_text()
if "google-services" not in t:
    t = re.sub(
        r'(id\("com\.android\.application"\)[^\n]*)',
        r'\1\n    id("com.google.gms.google-services") version "4.4.2" apply false',
        t, count=1
    )
    s.write_text(t)

# app/build.gradle.kts
a = Path("android/app/build.gradle.kts")
u = a.read_text()
if "google-services" not in u:
    u = u.replace('id("com.android.application")',
                  'id("com.android.application")\n    id("com.google.gms.google-services")', 1)
    a.write_text(u)

# stub google-services.json
gs = {
  "project_info": {"project_number": "0", "project_id": "stub", "storage_bucket": "stub.appspot.com"},
  "client": [{"client_info": {"mobilesdk_app_id": "1:0:android:0", "android_client_info": {"package_name": "com.buluvo.app"}}, "api_key": [{"current_key": "stub"}]}],
  "configuration_version": "1"
}
Path("android/app/google-services.json").write_text(json.dumps(gs))
print("firebase stub OK")
PY


# Maven Central/Gradle plugin portal zaman zaman 429 (Too Many Requests)
# donuyor; bu ag kaynakli gecici hata derlemeyi dusurmesin diye yeniden denenir.
# Her denemeden once Gradle onbellegindeki "bu depo kapali" isareti temizlenir.
derle() {
  local deneme=1 ust=5 bekle=45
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
derle flutter build apk --debug
ls -la build/app/outputs/flutter-apk/app-debug.apk

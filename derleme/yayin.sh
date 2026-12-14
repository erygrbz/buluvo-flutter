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
# flutter create com.buluvo.buluvo uretir, Play'deki gercek paket adi com.buluvo.app
python3 - <<'PY'
from pathlib import Path
import re

# build.gradle.kts: namespace ve applicationId
bg = Path("android/app/build.gradle.kts")
s = bg.read_text()
s = s.replace('namespace = "com.buluvo.buluvo"', 'namespace = "com.buluvo.app"')
s = s.replace('applicationId = "com.buluvo.buluvo"', 'applicationId = "com.buluvo.app"')
bg.write_text(s)
print("build.gradle.kts: com.buluvo.app")

# MainActivity.kt: paket adi
for mk in Path("android/app/src").rglob("MainActivity.kt"):
    t = mk.read_text()
    if "com.buluvo.buluvo" in t:
        mk.write_text(t.replace("com.buluvo.buluvo", "com.buluvo.app"))
        print(f"MainActivity.kt: com.buluvo.app ({mk})")

# AndroidManifest.xml dosyalari
for mf in Path("android/app/src").rglob("AndroidManifest.xml"):
    t = mf.read_text()
    if "com.buluvo.buluvo" in t:
        mf.write_text(t.replace("com.buluvo.buluvo", "com.buluvo.app"))
        print(f"AndroidManifest: com.buluvo.app ({mf})")

# Kotlin dizin yapisini tasi
import shutil, os
for variant in ["main", "debug", "profile"]:
    old = Path(f"android/app/src/{variant}/kotlin/com/buluvo/buluvo")
    new = Path(f"android/app/src/{variant}/kotlin/com/buluvo/app")
    if old.is_dir() and not new.is_dir():
        new.mkdir(parents=True, exist_ok=True)
        for f in old.iterdir():
            shutil.move(str(f), str(new / f.name))
        # temizle
        try:
            old.rmdir()
        except:
            pass
        print(f"kotlin dizin: {variant} -> com/buluvo/app")

print("paket adi duzeltme tamam")
PY

# --- Core library desugaring (flutter_local_notifications gereksinimi) ---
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

# --- Gradle ag dayanikliligi (Maven 429 hatasi icin) ---
mkdir -p "$HOME/.gradle"
cat >> "$HOME/.gradle/gradle.properties" <<'PROP'
org.gradle.daemon=false
org.gradle.parallel=true
org.gradle.jvmargs=-Xmx4g
systemProp.org.gradle.internal.http.socketTimeout=120000
systemProp.org.gradle.internal.http.connectionTimeout=60000
systemProp.org.gradle.internal.http.retryCount=5
PROP
echo "gradle retry OK"

# --- Manifest: etiket, bildirim izni, varsayilan kanal ---
M=android/app/src/main/AndroidManifest.xml
sed -i 's/android:label="[^"]*"/android:label="Buluvo"/' "$M"
grep -q POST_NOTIFICATIONS "$M" || sed -i \
  's|<application|<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application|' "$M"
grep -q default_notification_channel_id "$M" || sed -i \
  's|</application>|    <meta-data android:name="com.google.firebase.messaging.default_notification_channel_id" android:value="blv_bildirim_v2"/>\n    </application>|' "$M"

# --- Firebase ---
echo "$GOOGLE_SERVICES_B64" | base64 -d > android/app/google-services.json
python3 - <<'PY'
import re
from pathlib import Path

# settings.gradle.kts: google-services eklentisini ekle
s = Path("android/settings.gradle.kts")
t = s.read_text()
if "google-services" not in t:
    t = re.sub(
        r'(id\("com\.android\.application"\)[^\n]*)',
        r'\1\n    id("com.google.gms.google-services") version "4.4.2" apply false',
        t, count=1
    )
    s.write_text(t)
    print("settings.gradle.kts: google-services eklendi")

# app/build.gradle.kts: google-services eklentisini ekle
a = Path("android/app/build.gradle.kts")
u = a.read_text()
if "google-services" not in u:
    u = u.replace('id("com.android.application")',
                  'id("com.android.application")\n    id("com.google.gms.google-services")', 1)
    a.write_text(u)
    print("build.gradle.kts: google-services eklendi")
PY

# --- Imza ---
echo "$KEYSTORE_B64" | base64 -d > android/app/buluvo.keystore
printf 'storePassword=%s\nkeyPassword=%s\nkeyAlias=%s\nstoreFile=buluvo.keystore\n' \
  "$KEYSTORE_PASSWORD" "$KEY_PASSWORD" "$KEY_ALIAS" > android/key.properties
python3 - <<'PY'
from pathlib import Path
p = Path("android/app/build.gradle.kts")
s = p.read_text()
if "signingConfigs" not in s:
    blok = (
        'val anahtarDosya = rootProject.file("key.properties")\n'
        'val anahtar = java.util.Properties()\n'
        'if (anahtarDosya.exists()) anahtar.load(anahtarDosya.inputStream())\n'
        '\n'
        'android {\n'
        '    signingConfigs {\n'
        '        create("yayin") {\n'
        '            keyAlias = anahtar.getProperty("keyAlias")\n'
        '            keyPassword = anahtar.getProperty("keyPassword")\n'
        '            storeFile = file(anahtar.getProperty("storeFile") ?: "buluvo.keystore")\n'
        '            storePassword = anahtar.getProperty("storePassword")\n'
        '        }\n'
        '    }\n'
    )
    s = s.replace("android {", blok, 1)
    s = s.replace('signingConfig = signingConfigs.getByName("debug")',
                  'signingConfig = signingConfigs.getByName("yayin")')
    p.write_text(s)
PY

flutter pub get
flutter analyze --no-fatal-infos
flutter build appbundle --release --build-name="${SURUM:-3.0.0}" --build-number="${KOD:-1100}"

AAB=build/app/outputs/bundle/release/app-release.aab
ls -la "$AAB"

# AAB imza dogrulamasi (jarsigner, apksigner AAB desteklemez)
jarsigner -verify -verbose -certs "$AAB" 2>&1 | tail -5
echo "Imzali AAB hazir: $AAB"

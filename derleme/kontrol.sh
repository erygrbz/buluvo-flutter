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
# Google'in resmi Maven Central aynasi depo listelerinin basina eklenir.
# Flutter'in settings.gradle.kts'i PREFER_SETTINGS kullandigi icin depolar
# yalnizca settings duzeyinde eklenir; allprojects kullanilmaz.
mkdir -p "$HOME/.gradle"
cat > "$HOME/.gradle/init.gradle" <<'INIT'
def ayna = "https://maven-central.storage-download.googleapis.com/maven2/"

settingsEvaluated { settings ->
  settings.pluginManagement.repositories {
    maven { url ayna }
    google()
    gradlePluginPortal()
    mavenCentral()
  }
  try {
    settings.dependencyResolutionManagement.repositories {
      maven { url ayna }
      google()
      mavenCentral()
    }
  } catch (ignored) { }
}
INIT
echo "maven aynasi OK"

# --- Manifest ---
M=android/app/src/main/AndroidManifest.xml
sed -i 's/android:label="[^"]*"/android:label="Buluvo"/' "$M"
grep -q POST_NOTIFICATIONS "$M" || sed -i \
  's|<application|<uses-permission android:name="android.permission.POST_NOTIFICATIONS"/>\n    <application|' "$M"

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
derle flutter build apk --debug
ls -la build/app/outputs/flutter-apk/app-debug.apk

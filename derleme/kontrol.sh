#!/usr/bin/env bash
# Gizli anahtar gerektirmeyen kontrol: kod derleniyor mu?
set -euo pipefail
cd "$(dirname "$0")/../app"

flutter create --platforms=android --org com.buluvo --project-name buluvo .

# flutter create ornek bir test/widget_test.dart birakir; MyApp diye olmayan bir
# sinifi arar ve analizi hatayla dusurur. Bizim testimiz degil, siliyoruz.
rm -rf test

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
    s = s.replace(
        "dependencies {",
        'dependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")',
        1
    )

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

flutter pub get

# Info seviyesi uyarilar (ornegin material.dart kullanimdan kaldirma notu)
# derlemeyi dusurmesin; error ve warning hala dusurur.
flutter analyze --no-fatal-infos

flutter build apk --debug

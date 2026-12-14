#!/usr/bin/env bash
# Gizli anahtar gerektirmeyen kontrol: kod derleniyor mu?
set -euo pipefail
cd "$(dirname "$0")/../app"

flutter create --platforms=android --org com.buluvo --project-name buluvo .

# flutter create ornek bir test/widget_test.dart birakir; MyApp diye olmayan bir
# sinifi arar ve analizi hatayla dusurur. Bizim testimiz degil, siliyoruz.
rm -rf test

# --- Core library desugaring (flutter_local_notifications gereksinimi) ---
echo "=== build.gradle.kts ONCESI ==="
cat android/app/build.gradle.kts
echo "=== YAMA BASLADI ==="

python3 - <<'PY'
from pathlib import Path

p = Path("android/app/build.gradle.kts")
s = p.read_text()

# 1) compileOptions icine isCoreLibraryDesugaringEnabled ekle
if "isCoreLibraryDesugaringEnabled" not in s:
    s = s.replace(
        "compileOptions {",
        "compileOptions {\n        isCoreLibraryDesugaringEnabled = true",
        1
    )
    print("compileOptions yamalandi")

# 2) coreLibraryDesugaring bagimliligini SONUNCU dependencies {} bloguna ekle
#    (ilki plugins {} icerisinde olabilir, onu degil en sondakini hedefliyoruz)
if "coreLibraryDesugaring" not in s:
    idx = s.rfind("dependencies {")
    if idx >= 0:
        insert_at = idx + len("dependencies {")
        s = s[:insert_at] + '\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")' + s[insert_at:]
        print(f"coreLibraryDesugaring eklendi (konum {idx})")
    else:
        # dependencies blogu hic yoksa dosya sonuna ekle
        s += '\ndependencies {\n    coreLibraryDesugaring("com.android.tools:desugar_jdk_libs:2.1.4")\n}\n'
        print("yeni dependencies blogu eklendi")

p.write_text(s)
print("desugaring OK")
PY

echo "=== build.gradle.kts SONRASI ==="
cat android/app/build.gradle.kts
echo "=== YAMA BITTI ==="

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

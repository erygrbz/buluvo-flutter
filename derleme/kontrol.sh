#!/usr/bin/env bash
# Gizli anahtar gerektirmeyen kontrol: kod derleniyor mu?
set -euo pipefail
cd "$(dirname "$0")/../app"

flutter create --platforms=android --org com.buluvo --project-name buluvo .

# flutter create ornek bir test/widget_test.dart birakir; MyApp diye olmayan bir
# sinifi arar ve analizi hatayla dusurur. Bizim testimiz degil, siliyoruz.
rm -rf test

flutter pub get

# Info seviyesi uyarilar (ornegin material.dart kullanimdan kaldirma notu)
# derlemeyi dusurmesin; error ve warning hala dusurur.
flutter analyze --no-fatal-infos

flutter build apk --debug

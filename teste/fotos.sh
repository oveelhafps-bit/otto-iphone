#!/bin/bash
# Abre o app no simulador, pede algumas coisas e fotografa a tela e a ilha.
set -x
xcodebuild -project Otto.xcodeproj -scheme Otto -configuration Debug -sdk iphonesimulator -derivedDataPath "$RUNNER_TEMP/s" ARCHS=arm64 CODE_SIGNING_ALLOWED=NO build 2>&1 | grep -E "error:|BUILD"
APP="$RUNNER_TEMP/s/Build/Products/Debug-iphonesimulator/Otto.app"
ID=$(xcrun simctl list devices available | grep "iPhone 17 Pro Max" | head -1 | grep -oE '[0-9A-F-]{36}')
[ -n "$ID" ] || ID=$(xcrun simctl list devices available | grep "Pro Max" | head -1 | grep -oE '[0-9A-F-]{36}')
xcrun simctl boot "$ID"; xcrun simctl bootstatus "$ID" -b >/dev/null
xcrun simctl install "$ID" "$APP"
foto() { xcrun simctl io "$ID" screenshot --type=png "sai/$1.png"; }
pede() { xcrun simctl terminate "$ID" br.otto.iphone 2>/dev/null; xcrun simctl launch --console-pty "$ID" br.otto.iphone "$@" >> sai/fala.txt 2>&1 & sleep "${ESPERA:-7}"; }
ESPERA=15 pede; foto 1-comeco
pede -pede "gastei 15 reais com um monster"; foto 2-gasto
xcrun simctl launch "$ID" com.apple.Preferences; sleep 3; foto 3-ilha-gato
pede -folha settings; foto 4-ajustes
pede -pede "vira uma capivara|fica azul|timer de 10 minutos para o macarrão"; foto 5-timer
xcrun simctl launch "$ID" com.apple.Preferences; sleep 3; foto 6-ilha-timer
pede -folha things; foto 7-coisas
xcrun simctl spawn "$ID" log show --last 6m --style compact --predicate 'process == "Otto" OR process == "OttoIlha"' 2>/dev/null | grep -iE "error|fault|crash" | tail -80 > sai/registro.txt
ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i otto && cp ~/Library/Logs/DiagnosticReports/*tto* sai/
true

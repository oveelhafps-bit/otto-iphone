#!/bin/bash
# Abre o app no simulador, pede algumas coisas e fotografa a tela e a ilha.
set -x
# Só nesta cópia, depois de o Otto.ipa estar pronto: o simulador pode falar com a IA de mentira.
sed -i '' 's/^        CFBundleDisplayName: Otto$/&\
        NSAppTransportSecurity: { NSAllowsLocalNetworking: true }/' project.yml && xcodegen generate
python3 teste/ia.py >> sai/ia.txt 2>&1 &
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
pede -soneca 4; xcrun simctl launch "$ID" com.apple.Preferences; sleep 12; foto 3b-ilha-sono
xcrun simctl spawn "$ID" log show --last 2m --style compact --predicate 'eventMessage CONTAINS "br.otto.iphone.ilha" OR process == "OttoIlha"' 2>/dev/null | grep -iE "error|fail|crash|denied|payload|descriptor" | head -60 > sai/ilha-comeco.txt
pede -folha settings; foto 4-ajustes
ESPERA=12 pede -chuva 1 -bomDia 1 -pede "moro em Belém"; foto 4b-cidade
ESPERA=12 pede -chuva 1 -bomDia 1; xcrun simctl launch "$ID" com.apple.Preferences; sleep 4; foto 4c-ilha-chuva
# A pergunta do alarme fica na tela mesmo depois de fechar o app: quem responde é a prova, e por isso ela vem antes.
xcrun simctl terminate "$ID" br.otto.iphone
xcodebuild test -project Otto.xcodeproj -scheme Otto -configuration Debug -destination "id=$ID" -derivedDataPath "$RUNNER_TEMP/s" -resultBundlePath "$RUNNER_TEMP/p.xcresult" ARCHS=arm64 CODE_SIGNING_ALLOWED=YES CODE_SIGN_IDENTITY=- 2>&1 | grep --line-buffered -E "error:|Test Case|TEST|failed|^FOLHA" | tee sai/prova.txt
xcrun xcresulttool export attachments --path "$RUNNER_TEMP/p.xcresult" --output-path "$RUNNER_TEMP/fotos"
python3 - "$RUNNER_TEMP/fotos" <<'P'
import json, shutil, sys
for test in json.load(open(sys.argv[1] + '/manifest.json')):
    for one in test['attachments']:
        name = one['suggestedHumanReadableName']
        if '-' in name[1:3]: shutil.copy(sys.argv[1] + '/' + one['exportedFileName'], 'sai/' + name.split('_')[0] + '.png')
P
pede -pede "vira uma capivara|fica azul|timer de 10 minutos para o macarrão"; foto 5-timer
xcrun simctl launch "$ID" com.apple.Preferences; sleep 3; foto 6-ilha-timer
pede -folha things; foto 7-coisas
pede -folha scam; foto 7b-golpe
ESPERA=12 pede -pede "quais as notícias?"; foto 7c-noticias
ESPERA=14 pede -nota "$PWD/teste/nota.png"; foto 7d-nota
ESPERA=10 pede -pede "o João me deve 50 reais do almoço|devo 30 reais pra Ana do uber|quem me deve?"; foto 7e-devem
pede -folha things; foto 7f-devem-lista
node teste/pc.js > sai/codigo.txt 2>> sai/pc.txt & sleep 2
pede -liga "$(cat sai/codigo.txt)"; foto 8-ligar
ESPERA=12 pede -liga "$(cat sai/codigo.txt)" -aceita 1 -pede "abre o Spotify no computador"; foto 9-computador
pede -folha settings; foto 10-ajustes-ligado
ESPERA=14 pede -folha things; foto 11-do-computador
ESPERA=9 pede -manda "$PWD/teste/nota.png"; foto 12-mandou
ESPERA=7 pede -pede "manda uma foto pro computador"; foto 13-escolher
rm sai/codigo.txt
xcrun simctl terminate "$ID" br.otto.iphone
xcrun simctl spawn "$ID" log show --last 6m --style compact --predicate 'eventMessage CONTAINS "br.otto.iphone.ilha" OR process == "OttoIlha"' 2>/dev/null | grep -iE "error|fail|crash|exit|denied|timed" | tail -40 > sai/ilha.txt
ls ~/Library/Logs/DiagnosticReports 2>/dev/null | grep -i otto && cp ~/Library/Logs/DiagnosticReports/*tto* sai/
true

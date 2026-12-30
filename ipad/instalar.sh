#!/bin/zsh
# Compila Ambient y la instala en el iPad conectado a este Mac.
# Con una cuenta gratis de Apple la app caduca a los 7 días: basta con volver a ejecutar esto.
set -e
cd "$(dirname "$0")"
unset SDKROOT
[ -d /Applications/Xcode.app ] && export DEVELOPER_DIR=${DEVELOPER_DIR:-/Applications/Xcode.app/Contents/Developer}

# El mismo equipo de firma que usa build.sh de NotchWidgets.
IDENTITY=$(security find-identity -v -p codesigning | awk '/Apple Development/ {print $2; exit}')
if [ -z "$IDENTITY" ]; then
  echo "Falta tu cuenta de Apple. Agrégala en Xcode › Ajustes › Cuentas y vuelve a intentarlo."; exit 1
fi
TEAM=$(security find-certificate -a -Z -p -c "Apple Development" | awk -v id="$IDENTITY" '/SHA-1/ {on = ($3 == id)} on' \
  | openssl x509 -noout -subject -nameopt multiline | awk -F' = ' '/organizationalUnitName/ {print $2; exit}')

mkdir -p build
xcrun devicectl list devices --json-output build/equipos.json >/dev/null
IPAD=$(/usr/bin/python3 - <<'P'
import json
for d in json.load(open("build/equipos.json"))["result"]["devices"]:
    h = d.get("hardwareProperties", {})
    if h.get("deviceType") == "iPad" and h.get("reality", "physical") == "physical" and h.get("udid"):
        print(h["udid"]); break
P
)
if [ -z "$IPAD" ]; then
  echo "No veo el iPad. Conéctalo con el cable, desbloquéalo y toca «Confiar»."; exit 1
fi

echo "Compilando…"
xcodebuild -project Ambient.xcodeproj -scheme Ambient -configuration Release -destination "id=$IPAD" \
  -derivedDataPath build/dd -allowProvisioningUpdates -allowProvisioningDeviceRegistration -quiet \
  DEVELOPMENT_TEAM="$TEAM" build
echo "Instalando…"
xcrun devicectl device install app --device "$IPAD" build/dd/Build/Products/Release-iphoneos/Ambient.app
echo "Listo: abre Ambient en el iPad."

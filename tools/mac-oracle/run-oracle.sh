#!/bin/bash
# Mac-oracle pour le port husky : sert Anisette/SP (:6969) + FairPlay SAP (:8099)
# Le Pixel sous iOS l'atteint via son USB Ethernet (sous-réseau 10.77.0.0/24, le tel est .2, le Mac .1)
set -e
DIR="$(cd "$(dirname "$0")" && pwd)"

# 1) binaire anisette : fourni par macOS (anisetted) ou le binaire SideStore/Anisette
if [ ! -x "$DIR/anisette" ]; then
  echo "[oracle] binaire 'anisette' manquant dans $DIR"
  echo "[oracle] place ici le binaire anisette (ex. celui de SideStore) ou un wrapper vers anisetted"
  exit 1
fi

# 2) serveur Anisette/SP sur 6969 (protocole attendu par husky-overlay/store/prefs_anisette.m)
python3 "$DIR/anisette_server.py" &
SPID=$!

# 3) sapd-ios : signature FairPlay SAP sur 8099 (binaire requis, même origine que libmescal/sapd)
if [ -x "$DIR/sapd-ios" ]; then
  SAPD_HOME="$DIR/sapd-home" "$DIR/sapd-ios" serve &
  SAPID=$!
else
  echo "[oracle] sapd-ios absent : le sign-in App Store marchera, les achats/signatures FairPlay non"
  SAPID=""
fi

echo "[oracle] Anisette/SP sur http://<ip-usb-ethernet>:6969/  (mets cette URL dans /private/var/db/anisette.url du tel)"
echo "[oracle] FairPlay SAP sur :8099 (sapd-ios)"
# IP du lien USB Ethernet du Pixel :
ifconfig 2>/dev/null | grep -A1 "10.77.0" || true
wait $SPID $SAPID

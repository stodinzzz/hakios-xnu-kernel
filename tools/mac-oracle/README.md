# Mac-oracle pour le port husky (App Store / Anisette / FairPlay)

Rôle : ton MacBook Air M4 est l'oracle Apple (vrai Mac) :
- `anisette_server.py` (porté de scion-crownlte, inchange) sert sur 127.0.0.1:6969 :
  - GET  -> headers Anisette (X-Apple-AMD etc.) via le binaire local `anisette`
  - POST /sp_start, /sp_finish -> StartProvisioning via `anisette --sp-daemon`
- `sapd-ios` (binaire externe requis) sert la signature FairPlay SAP sur 127.0.0.1:8099
  (le tel appelle http://127.0.0.1:8099/sign depuis prefs_anisette.m)

Lancement : ./run-oracle.sh (avec le binaire `anisette` et `sapd-ios` placés à côté).

Côté tel husky : /private/var/db/anisette.url = http://<ip-du-mac-sur-lien-usb-ethernet>:6969/
(le Pixel en USB Ethernet est vu en 10.77.0.0/24, le Mac en .1).

Avertissement : utiliser un Apple ID secondaire recommandé (usage hors ToS Apple sur
matériel non-Apple). Les apps FairPlay cryptid=1 ne tourneront de toute façon pas sans SEP.

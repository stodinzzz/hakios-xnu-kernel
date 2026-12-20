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

## Mise à jour 2026-12-20 : anisette-v3 logiciel (macOS 27 compatible)

Sur macOS 27, `+[AMSAnisette headersForRequest:account:type:bag:]` passe par l'XPC
`com.apple.ak.anisette.xpc` (akd) qui exige une signature Apple réelle — un CLI ad-hoc
est tué (SIGKILL 137). `anisette.m` (wrapper natif) reste pour référence mais ne sert plus.

**Chemin actif** : `anisette_v3.py` — provisionnement anisette-v3 purement logiciel via le
protocole SideStore (`wss://ani.sidestore.io/v3/provisioning_session` + GsService2
midStartProvisioning/midFinishProvisioning), testé OK le 2026-12-20 : renvoie de vrais
headers `X-Apple-I-MD`, `X-Apple-I-MD-M`, `X-Apple-I-MD-RINFO`, `X-Apple-AMD` (adi_pb).

`anisette_server.py` sert ces headers sur `127.0.0.1:6969` (état provisionné mis en cache,
re-provisionnement auto en cas d'échec). L'identité présentée à Apple est réglable via
`HUSKY_CLIENT_INFO` — par défaut `<iPhone17,3> <iPhone OS;27.2;25C123> <com.apple.AppStore/1.0 ...>`
(l'appareil est donc présenté comme un **iPhone 17 sous iOS 27.2** côté App Store).

Dépendances : `pip3 install --user requests websocket-client`.

Test : `python3 anisette_server.py &` puis `curl -s http://127.0.0.1:6969/ | python3 -m json.tool`.

### Endpoint /absinthe (pont AAAbsintheSigner, iCloud/iMessage)
`POST /absinthe` avec `{"data": <base64>}` -> `{"ok":true,"signature": <base64>}`.
Backend = binaire `absinthe` placé à côté du serveur (sinon 501 explicite). Sur macOS 27,
l'XPC akd refuse les CLI non signés Apple, donc le backend tourne plutôt dans une VM macOS
où akd répond. Côté device : hook `AAAbsintheSigner` dans `device/google/husky/store/prefs_anisette.m`
(méthodes "*sign*" enveloppées, fallback sur l'original si l'oracle ne signe pas).

### Identité device (seed)
`tools/identity.py husky` génère et garde un seed stable dans `~/.config/hakios/identity/husky`
-> serial/MLB/ECID identiques à chaque boot (identité cohérente pour IDS/iMessage, comme un hackintosh).

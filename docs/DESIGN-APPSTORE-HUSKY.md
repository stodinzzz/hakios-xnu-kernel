# Design App Store sur Pixel 8 Pro (husky) — 2026-12-20

## Prérequis (dans le port husky)

1. iOS boot sur husky (port akita->husky en cours, branche pixel8pro-husky)
2. Wi-Fi (driver akita BCM PCIe — OK) : l'App Store a besoin de data
3. USB : usbmux (le tel vu comme iPhone par un Mac) + Apple USB Ethernet (tethering) — akita OK
   -> lien phone<->Mac pour le pont, sans SSH externe

## Architecture (recette documentée publiquement : doc Scion crownlte, 2026-12-20)

```
Mac réel (MacBook Air M4 de Nicolas)          Pixel 8 Pro sous iOS (husky)
  sapd / Anisette / SP daemon  <--- USB Ethernet + tunnel 127.0.0.1 --->  itunesstored/appstored/accountsd/akd
  (signature FairPlay SAP,        (kern.exec_inject: AnisetteClient.dylib, libakd_live.dylib)
   X-Apple-AMD provisioning)
```

- Horloge sync (sntp) : X-Apple-I-Client-Time doit matcher les serveurs Apple
- `AMSAnisette` type=2 (X-Apple-AMD / X-Apple-AMD-M) + `AMSAnisetteProvisionTask` /sp_start,/sp_finish pontés vers le Mac
- omettre X-Apple-MD sur buyProduct (sinon MD-Action:buyProduct:RP)
- Stubs : `-[SSDevice _getDeviceType:]` outType=1 (tue l'erreur StoreServices -42184), AMSFairPlayContext/AMSKeybag (tue 505)
- Fix installd : MIFileManager stagingMode 2 (clonefile) -> 1 (copie) — stockage non-APFS
- akd : libakd_live.dylib (tue le 503 GsService2 ReAuth, failureType 2072)
- Sideload direct : TrollStore Lite + ldid pour les .ipa non chiffrés

## Murs durs (vérifiés, hardware Apple requis)

- Apps App Store chiffrées FairPlay (cryptid=1, SC_Info/*.sinf) : SIGKILL (137) au lancement sans SEP
  (Secure Enclave = silicium Apple, inexistant sur Tensor G3). -> purchases gratuites + apps non chiffrées OK, apps DRM non.
- iCloud (setup.icloud.com 400, x-apple-reason-code=3005) : AAAbsintheContext échoue (AAAbsintheError=-44302) sans FairPlayIOKit/pont Absinthe macOS.

## Travaux husky

1. Porter les fichiers store/ de scion-crownlte (anisette.m, server.py, prefs_anisette.m, clone_shim.m, start_store.sh) -> branche pixel8pro-husky, cible daemons iOS 16 identiques.
2. /etc/inject.conf sur l'image husky : AnisetteClient.dylib + libakd_live.dylib.
3. Pont Mac : sapd-ios sur 127.0.0.1:8099 + anisette/SP sur 127.0.0.1:6969, atteint via l'USB Ethernet du tel.
4. Test (unité dev) : sign-in Apple ID, achat gratuit STDQ, ré-download STDRDL, install, Weather/News.

## Sources

- WiktorWdowiak/scion-crownlte docs/appstore-anisette.md (recette détaillée, 2026-12-20) — claim non reproduite mais code/détails techniques cohérents
- hakios-xnu-kernel init.c : kern.exec_inject / /etc/inject.conf
- akita STATUS : USB vu comme iPhone + USB Ethernet

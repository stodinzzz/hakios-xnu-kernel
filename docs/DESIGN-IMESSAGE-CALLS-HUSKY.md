# iMessage / FaceTime / appels / SMS sur husky — analyse (2026-12-20)

## 1. Appels cellulaires & SMS — mur dur (pas juste du travail)

Sous iOS, le modem Samsung S5300 ne tourne pas le firmware Android : il doit exécuter le
**firmware baseband Apple** (extrait d'un IPSW iPhone) et parler à CoreTelephony via le
**protocole cpif propriétaire d'Apple** (pas les canaux AT d'Android).

- Ni le firmware baseband Apple ni le protocole voix/SMS ne sont publics.
- Preuves dans les ports existants :
  - `hakios-devices-akita/STATUS.md` : modem démarré, radio on, barres de signal, mais
    « Not done: registration with a SIM, carrier name, data, **calls and messages** ».
  - `scion-crownlte/TODO.md` : « data only — no calls or SMS yet » (Shannon, même constat).
- Notre driver modem/cpif porté pour husky vient du monde Android (google-modules, GPL) :
  il couvre le **plan data** (PDP attach, en1). Voix/SMS passent par d'autres canaux du
  protocole, non documentés.

**Conclusion** : appels/SMS natifs = hors scope réaliste sans reverse-engineering majeur du
protocole baseband Apple. **Alternative viable** : VoIP (FaceTime audio, WhatsApp, Signal)
une fois data + push fonctionnels.

## 2. iMessage / FaceTime — faisable en théorie, chaîne longue

Chaîne d'activation iMessage :
1. **Compte Apple ID** : sign-in App Store via Anisette (notre oracle mac-oracle,
   anisette-v3 logiciel, testé OK 2026-12-20). iMessage peut s'activer avec un compte
   « App Store only » (sans sign-in iCloud complet) — à confirmer sur iOS 16/27.
2. **Enregistrement IDS** (`identityservicesd`) : demande un certificat device signé Apple.
   Sur Mac Intel (sans SEP) cela marche en logiciel via anisette → **pas de mur SEP absolu**.
   Précédent hackintosh : iMessage fonctionne avec une identité cohérente
   (serial-number / MLB / ROM / ECID).
3. **Push APNs** (`apsd`) : push token lié au certificat device + compte.

Sur notre port, l'**identité device est sous notre contrôle** : serial-number, MLB, ROM,
ECID viennent du device tree (ADT) que nous construisons pour husky, plus le keychain.
→ On peut présenter une identité Apple cohérente, comme un hackintosh.

Risques connus :
- sign-in iCloud complet (Réglages) bloqué : `AAAbsintheContext` = -44302 sans FairPlay/SEP
  (scion TODO ; contournement prévu : endpoint `/absinthe` sur l'oracle Mac, hook
  `AAAbsintheSigner` côté device).
- `identityservicesd` crashait sur le port ios-sweet (« Too many corpses ») — à surveiller
  sur husky au boot.

## 3. Plan de test au boot (unité dev)

1. Boot iOS 16 → Wi-Fi/5G OK → App Store sign-in avec **compte de test** via oracle.
2. Activer iMessage/FaceTime avec ce compte (Réglages → Messages).
3. Logs à capturer : `identityservicesd`, `apsd`, `akd`, `IDSRegistration`, `imagent`.
4. Si -44302 : activer le pont `/absinthe` de l'oracle.

## 4. Travaux faisables maintenant (sans téléphone)

- [ ] Identité device cohérente dans le device tree husky (serial/MLB/ROM/ECID) —
       `device/google/husky/` (on contrôle l'ADT).
- [ ] Endpoint `/absinthe` (AAAbsintheSigner) dans `tools/mac-oracle/anisette_server.py`
       + hook `prefs_anisette.m` côté device (recette scion).
- [ ] Audit des dépendances de `identityservicesd`/`apsd` dans l'userland iOS 16.

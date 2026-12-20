# Monter en iOS 27 sur husky — analyse (2026-12-20)

## Ce qui marche déjà (akita, même SoC zuma)
- iOS 16.6.1 userland de l'iPhone 13 mini, **arm64e**, sur XNU — donc le userland arm64e tourne sur zuma.
- iOS 16.7.16 de l'iPhone X (arm64) aussi supporté.

## Le gap pour iOS 17+
- iOS 17+ exige un **noyau arm64e** (PAC dans le kernel : xnu arm64e obligatoire, les iPhones iOS 17+ sont arm64e purs).
- Le noyau HakiOS est buildé **non-PAC** (patch "non-pac-build-fixes" de la lignée ios-sweet/pixelios).
- Donc iOS 27 (xnu-12377, Darwin 27) demande: noyau arm64e + gestion PAC (pointer authentication) sur zuma
  (le Cortex-X3/A715/A510 supportent PAC — matériel OK, c'est logiciel).
- iTensor (Pixel 9 Pro, Tensor G4) revendique iOS 27 fonctionnel — code public à auditer comme référence.

## Plan proposé
1. Audit du diff iTensor (kernel branch) vs akita-port: quels patches arm64e/PAC ils ont ajoutés.
2. Porter ces patches sur la branche husky, build arm64e, test boot iOS 16 d'abord (régression), puis 27.
3. Userland iOS 27 = IPSW iPhone arm64e (à se procurer soi-même, jamais en git).

## Risque
- PAC dans XNU touche pmap, VM, IOKit — zone critique ; itérations hardware indispensables.

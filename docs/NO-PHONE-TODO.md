# Travaux possibles SANS le Pixel (2026-12-20)

## Fait cette session
- Noyau husky build OK (hakios-kernel arm64, 0 erreur) ; loader.efi PE/EFI OK (via zig)
- DTBO stock husky extrait+analysé ; package devices/husky ; driver modem porté (s5300 pcie ch0 identique)
- Data plane cpif (hakios_cpif.c, rings pktproc) + hakios_modem_pktproc_info()
- Recette App Store (store/) + kit Mac-oracle (tools/mac-oracle/)
- 11 commits sur pixel8pro-husky

## Faisable sans téléphone (suite)
1. PDP attach (SIT_SET_INITIAL_ATTACH_APN) dans le driver modem — code pur
2. Drivers caméra/capteurs écrits depuis DTBO husky + sources GPL Google (compile-check only, validation au boot)
3. Analyse iOS 27 / arm64e (écart vs iOS 16 éprouvé sur akita)
4. Veille/suspend : revue de code, risqué sans hw
5. QEMU boot test (qemu-system-aarch64 à installer)

## Bloqué sans Mac fixe de build (brew) ou hardware
- U-Boot husky : build.sh Darwin requiert brew (make4/bash5/openssl) + cross-gcc macOS-host
  (zig échoue dans asm-offsets ; bootlin = binaires Linux). -> à faire sur Linux ou avec brew.
- Boot réel : fastboot boot sur unité dev.

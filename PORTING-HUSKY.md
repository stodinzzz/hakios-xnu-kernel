# Port HakiOS / ios-sweet sur Google Pixel 8 Pro (husky, Tensor G3 / gs201)

Date : 2026-12-20. Branche : pixel8pro-husky (fork de oisexgang -> stodinzzz/hakios-xnu-kernel, base branche common).

## Cible

- Appareil : Google Pixel 8 Pro, codename husky, SoC Tensor G3 = gs201.
- Objectif : booter XNU + userland iOS 16 sur husky, en s'appuyant sur les ports Tensor existants.

## Bases de reference

| Projet | Appareil / SoC | Pourquoi |
|---|---|---|
| PixOS-Project/pixelios-kernel | Pixel 6a bluejay, Tensor G1 gs101 | Port Tensor le plus complet, verifie sur hardware (lock screen, home screen, touch, Wi-Fi, GPU partiel). Layout: device/google/bluejay/board.json + soc/google/gs101/ + xnu/patches/. |
| LeR33/ios-tegu | Pixel 9a tegu, Tensor G4 gs202 | Register map le plus recent (firmware stock), meilleure reference pour gs201 que gs101. |
| dipa-studio/ios-sweet | Redmi Note 10 Pro, SD 732G | Base amont (shim + serie de patches XNU). |
| oosexgang/hakios-xnu-kernel (common) | POCO X5 Pro, SD 778G | Repo upstream de ce fork. |

## Plan de port husky / gs201

1. soc/google/gs201/ : partir de gs101/soc.json, corriger le register map depuis le device tree stock husky (factory image Google) et backporter les deltas gs202 -> gs201 de ios-tegu/xnu/patches. Verifier: pinctrl, UFS + PHY, CMU clocks, GIC, DWC3 USB, Mali-G715 (GPU), wlan msgbuf.
2. device/google/husky/board.json : valeurs a mesurer sur l'appareil (shim de probe) ou dans le DTBO stock: dram_banks / xnu_ram (12 Go LPDDR5), fb_base/fb_size (1440x3120), key_pins, touch_* (controleur different du FTM5 du 6a), usb_dma_range (reserved-memory ABL), userdata_mib.
3. Patches XNU : la serie "sweet" est largement soc-independante; porter les parties gs101-specifiques vers gs201 (pinctrl-exynos-arm64.c, UFS, early framebuffer).
4. Shim : adapter shim/ (UFS init, memory map, FDT via tools/mkadt.py).
5. Build & boot : fastboot boot (rien n'est flashe; reboot = retour Android). Iterations sur boot logs / kernel panics.

## Known-limit attendu

- GPU Mali-G715 : pas de pilote XNU natif -> boot headless ou framebuffer CPU d'abord, Metal ensuite.
- iOS 16.x max (firmware iPhone X / arm64) tant qu'aucun projet ne porte iOS 17+.

## Procedure destructive (NON faite a ce stade)

- Deverrouillage du bootloader du Pixel 8 Pro = wipe complet du telephone. Backup prealable obligatoire, autorisation explicite requise avant toute commande fastboot oem/flashing unlock.

## Sources

- https://hackiosx.dev/projects et /compatibility
- PixOS-Project/pixelios-kernel (status 2026-11-15)
- LeR33/ios-tegu

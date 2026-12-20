# Analyse DTBO stock Pixel 8 Pro (husky) -- 2026-12-20

Source : factory image husky-ap2a.240805.005 (dl.google.com) -> dtbo.img (22 overlays) + vendor_kernel_boot.img (base google,zuma).
- dtbo-0.dtb = overlay carte husky (board_id 00 04 01 01), dsim-modes 1344x2992
- vendor_kernel_boot-*.dtb = arbre base SoC google,zuma (meme famille qu'akita)

## Faits husky lus dans le DTBO (vs akita)

| Element | akita (8a) | husky (8 Pro) |
|---|---|---|
| Panel | 1080x2400 | 1344x2992 LTPO 1-120 Hz |
| Touch | Goodix GT9895 SPI | Samsung sec,sec_ts, SPI 10 MHz, max_coords 1440x3120, fw s6sy79x.bin |
| Modem | S5300 PCIe ch0 | identique : cpif samsung,exynos-cp, mif,name="s5300", pci_ch_num=0, link PCie -> driver modem akita reutilisable tel quel |
| PMIC | s2mpg14 | s2mpg14+15, max77779, slg51002, ln8411 |
| SoC | zuma gs201 | zuma gs201 (base google,zuma) |

## Consequence pour le port

SoC layer, modem, GPU Mali-G715, Wi-Fi, UFS, U-Boot : repris d'akita tels quels. Overlay carte husky : panel 1344x2992, driver touch sec_ts (pas Goodix), arbre alim, keys/pins du DTBO.

## Blocker 4G/5G

Link modem RESOLU sur zuma (akita: S5300 boot, handshake, radio online, signal). Manque : SIM/operateur/data/appels/SMS = traduction protocole baseband iOS (CommCenter, IPC Apple) <-> cpif/SIT. 100% logiciel, pas de mur hardware ni SEP. Jamais publie a ce jour.

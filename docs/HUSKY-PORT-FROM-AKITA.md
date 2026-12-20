# Port HakiOS Pixel 8a (akita) -> Pixel 8 Pro (husky) -- 2026-12-20

## Pourquoi c'est le bon chemin

- akita (Pixel 8a) et husky (Pixel 8 Pro) partagent le meme SoC Tensor G3 "zuma" (gs201) :
  4x Cortex-A510 + 4x A715 + 1x X3, Mali-G715, blocs Exynos-derived identiques.
- Le port akita (Martinvlba/hakios-devices-akita, STATUS au 2026-11-17) boot jusqu'au home screen en
  ~45 s depuis la flash (slot b, Android intact en slot a) avec : GPU Mali-G715 + Metal maison (120 Hz),
  touch, boutons, Wi-Fi WPA2, Bluetooth, audio, haptics, batterie, USB.
- Donc husky = port carte, pas port SoC : on reutilise soc/ (zuma.addrs, zuma.config) et la
  majorite des drivers/* akita.

## Deltas husky vs akita (a confirmer depuis le DTBO du factory image stock husky)

| Element | akita | husky |
|---|---|---|
| Panel | 1080x2400 @120 Hz | 1344x2992 LTPO 1-120 Hz |
| Touch | Goodix GT9895, SPI HSI0 USI2 | controleur a identifier (DTBO) |
| Keys | 3 pins always-on | idem a mesurer |
| RAM | 8 Go | 12 Go (dram_banks a ajuster) |
| Wi-Fi | Broadcom PCIe | chip exact a confirmer (DTBO) |
| U-Boot | defconfig akita + dtb akita | defconfig husky + dtb husky (extract-dtbs depuis dtbo/vendor_kernel_boot du factory image) |

## Etapes concretes

1. Factory image stock husky (Google) -> dtbo.img, vendor_kernel_boot.img -> tools/extract-dtbs.py -> prebuilt/device-tree-husky.dtb
2. configs/husky_defconfig + husky.config copies d'akita, seul le board change (CONFIG_DEVICE="husky", panel, touch, keys)
3. soc/ repris tel quel (zuma). drivers/ akita repris et renommes, adresses/pins lus dans le dtb husky
4. U-Boot: defconfig husky, driver UFS zuma, dtb husky
5. Build local (Mac) ou CI, fastboot boot sur une unite dev (Pixel 8 Pro d'occasion, PAS le tel perso), iterations sur logs
6. Push sur stodinzzz/hakios-xnu-kernel branche pixel8pro-husky

## Hors scope (verifie 2026-12-20)

- Modem/cellulaire : aucun projet ne l'a. Shannon G3 sans driver XNU.
- Apps FairPlay chiffrees (cryptid=1) : besoin du SEP Apple, inexistant hors materiel Apple.
- App Store complet : pont Anisette/FairPlay vers un vrai Mac (recette Scion) ; achats gratuits OK, apps DRM non.

## Sources

- Martinvlba/hakios-devices-akita (STATUS.md 2026-11-17)
- plusminusios/hakios-komodo (Pixel 9 Pro XL -> SpringBoard)
- appmeloncreator/iTensor (Pixel 9 Pro, iOS 27, MaliMetal/metal2vulkan) -- claims a verifier, code public
- hackiosx.dev/projects et /compatibility

# Hardware husky — caméra, capteurs, panel (extrait du DTBO stock, 2026-12-20)

Source: factory image husky-ap2a.240805.005, dtbo-0 (board_id 00 04 01 01) + vendor_kernel_boot (google,zuma).

| Sous-système | Fait lu dans le DTBO | Statut akita | Plan |
|---|---|---|---|
| Panel | samsung,s6e3hc3 (1344x2992 LTPO) | akita: s6e3ha? 1080x2400 OK | driver panel existant (drivers/display), timings à ajuster |
| Touch | sec,sec_ts, SPI 10 MHz, fw s6sy79x.bin | akita: Goodix GT9895 | porter driver sec_ts (existe côté Exynos mainline) |
| Caméra | framework google,lwis (actuators/eeprom/sensors en lwis-i2c-device) | akita: camera missing | driver LWIS à écrire/porter depuis google-modules/camera (GPL) |
| Capteurs (IMU/ALS/prox) | non trouvés dans ces 2 DTB (probablement autres overlays) | akita: sensors missing | extraire des 22 overlays dtbo, puis driver depuis google-modules |
| Modem | cpif s5300 pcie ch0 (voir HUSKY-DTB-ANALYSIS) | driver porté | data plane cpif fait, PDP attach fait |

Note: 22 overlays dtbo = variantes board ; dtbo-0 = husky. Les capteurs peuvent être dans un autre overlay — à balayer.

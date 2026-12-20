# device/google/husky — Pixel 8 Pro (Tensor G3 / gs201)

Scaffolding du port. board.json a remplir avec les valeurs MESUREES sur l'appareil
(shim de probe, comme device/google/bluejay/hardware/) ou lues dans le DTBO du
factory image stock husky :

- dram_banks / xnu_ram (Pixel 8 Pro : 12 Go LPDDR5)
- fb_base / fb_size / fb_width=1440 / fb_height=3120 / fb_stride
- key_pins (power, vol+, vol- — pinctrl gs201)
- touch_* (controleur tactile husky, a identifier dans le DT stock)
- usb_dma_range (reserved-memory ABL, a re-mesurer)
- userdata_mib (partition userdata du modele)

Voir PORTING-HUSKY.md a la racine pour le plan complet.

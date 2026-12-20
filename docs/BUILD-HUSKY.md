# Build husky — notes (2026-12-20)

Base de build correcte : branche akita-port de Martinvlba/hakios-xnu-kernel (support zuma),
PAS la branche common (zuma absent). Package device : devices/husky/ (device.conf a la racine).

Regles apprises :
- garder les symboles de drivers donneurs (CONFIG_HAKIOS_AKITA_*) — la table des boot-args
  (configs/boot-args.lst + check) y est mappée ; renommer casse le lint.
- seul CONFIG_DEVICE="husky" change dans husky.config.
- CONFIG_DEFAULTS repris d'akita, moins aocrec=1 (arg non lu ici).
- filenames des drivers renommes en husky, symboles AKITA conserves.

Commandes :
  DEVICE=husky python3 tools/hakios-config.py defconfig husky   # .config (31 symboles)
  DEVICE=husky make kernel -j8                                   # build noyau (telecharge xnu-src)

Le lint hakios-config signale des PROBLEM sur des boot-args dont le lecteur n'est pas compile
(ex. bt= sans CONFIG_HAKIOS_BT) mais ecrit quand meme .config — le build peut continuer.

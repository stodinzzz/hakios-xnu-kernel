# Build husky — résultat et fix (2026-12-20, 15:0x)

Base: branche akita-port (Martinvlba/hakios-xnu-kernel), package devices/husky/.

1. defconfig husky OK (31 symboles) apres: garder symboles drivers AKITA_* (table boot-args),
   seul CONFIG_DEVICE="husky" change; aocrec=1 retire de CONFIG_DEFAULTS.
2. Premier build: ECHEC dans bsd/hfs/hfs_journal.c — IOMallocDataShareable/IOFreeDataShareable
   non déclarés (régression amont de la branche akita-port, pas lié à husky).
   Fix: wrappers ajoutes dans drivers/core/hakios.stubs.cpp (IOMalloc/IOFree de IOKit/IOLib.h).
3. Rebuild en cours (make kernel DEVICE=husky).

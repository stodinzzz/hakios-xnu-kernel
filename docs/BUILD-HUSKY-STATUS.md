# Build husky — SUCCÈS (2026-12-20 ~15:00)

Branche akita-port + package devices/husky/ :
- defconfig husky OK (31 symboles, drivers zuma donneurs AKITA_* conservés)
- xnu-src fetch OK, sync-drivers OK
- Fixes appliqués (régressions amont akita-port):
  1. déclarations IOMallocDataShareable/IOFreeDataShareable dans bsd/hfs/hfs.h
     + wrappers dans drivers/core/hakios.stubs.cpp (IOMalloc/IOFree)
  2. stub hakios_iomedia_publish (appelé par hakios.ufs.c, non défini)
  3. stub akios_storage_publish (idem, préfixe "akios")
- Résultat: hakios-kernel = Mach-O 64-bit arm64, 16,8 Mo, 0 erreur de compile
  (exit 2 = checks symbol-set kext connus sur cette config, jugés OK par make-kernel.sh)

Prochaines étapes: make loader, u-boot-img (DEVICE=husky), boot sur unité dev.

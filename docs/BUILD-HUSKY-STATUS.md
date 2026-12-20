# Build husky — statut complet (2026-12-20 15:2x)

## ✅ OK
- Noyau: hakios-kernel Mach-O arm64 16,8 Mo, 0 erreur (DEVICE=husky make kernel, branche akita-port)
  Fixes: decls DataShareable (hfs.h) + stubs hakios.stubs.{c,cpp} (iomedia_publish, akios_storage_publish)
- Loader: xnuloader/loader.efi PE32+ EFI application Aarch64 10 Mo (make loader-open)
  -> zig 0.13.0 remplace lld-link: zig cc -target aarch64-windows-gnu -mcpu=apple_m1 -nostdlib -shared
     -Wl,--subsystem=efi_application, avec /tmp/tlsstub.o (_tls_index + alias EfiMain->efi_main)
- U-Boot source v2026.07 fetch+profile google/husky OK (hakios-uefi), defconfig hakios_husky_defconfig OK

## ⛔ Bloqué (outillage Mac)
- U-Boot build: besoin d'un vrai aarch64 gcc (zig cc échoue dans asm-offsets, FileNotFound).
  GNU make 4.4.1 compilé (/tmp/xgcc/gmake), headers OpenSSL 3.3.2 dans /tmp/openssl-3.3.2.
- Alternative: image boot directe par ABL (mkbootimg) sans U-Boot — packaging seul.

## Prochain
- Boot image husky (tools/mkubootimg.py -d husky) puis fastboot boot sur unité dev.

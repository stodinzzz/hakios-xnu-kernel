# Comparaison hackios-shiba-lab (Pixel 8, Zuma) vs notre port husky — 2026-12-20

Source : clone de github.com/x-eon-max/hackios-shiba-lab (11 stars, maj 2026-12-20).
Shiba = Pixel 8, **même SoC Zuma/gs201 que husky** (Pixel 8 Pro) -> dts/patch directement comparables.

## 1. Plateforme loader (xnuloader)
| Champ | shiba-lab `platform_shiba` | notre `platform_akita` (utilisée pour husky) | verdict |
|---|---|---|---|
| io_base / io_size | 0x10000000 / 0x30000000 | 0x10000000 / 0x20000000 | OK : aucun périphérique husky >= 0x30000000 (vérifié sur les 22 DTBO + 4 vendor_kernel_boot) |
| GIC dist/redist | 0x10400000 / 0x10440000 | idem (+ redist_size 0x200000) | identique |
| cœurs | 9, core_shift 8, small 0x000F | 9, 8, 0x0f | identique |
| détection | patch ajoute platform_shiba | `firmware_tree_is("google,zuma")` -> husky a bien `compatible = "google,zuma"` (vérifié vendor_kernel_boot-*.dtb) | ✅ husky reconnu |
| fb_base | 0 (via UEFI GOP) | à définir pour husky (framebuffer panel) | ⚠️ à lire au boot |
| divers | log_other_cpu=1 | nous avons en plus timer_hz=24576000, wdt_samsung=0x10060000 | ✅ nous mieux armés |

## 2. DTS
- shiba-lab fournit les dtsi SoC complets : `zuma-usi.dtsi` (UART), `zuma-sec-touch.dtsi` (tactile S6SY79x sur SPI20),
  `zuma-drm-dpu.dtsi` + `zuma-display-timing.dtsi` (DPU/DSIM), `zuma-gpu.dtsi` (Mali-G715 @0x1F000000, conforme à notre zuma.addrs).
- Nous : base akita + DTBO husky extraits. **Manque** : overlay dts husky propre pour panel `samsung,s6e3hc3`
  1344x2992 LTPO, touch sec_ts, PMIC s2mpg14/15, 12 Go RAM (TODO écran/tactile connu).

## 3. Bootargs
- shiba : `touchscreen=1 cpufreq=1 bootcpu=8 cpus=9 gpu=1 camtl=1 metal=1 shiba_gpu=1`
- nous : équivalent akita (mêmes flags soc) ✅

## 4. Ce que shiba-lab a et qu'on n'a pas
- `loader.efi` prébuilt + patch — nous avons notre propre build (zig) ✅ pas besoin
- pipeline **metal2vulkan** (GPU via Vulkan) — alternative si notre driver Metal akita coince
- scripts QEMU (`run_qemu_test.sh`, `run_full_ios.sh`) — ❌ qemu absent sur le Mac (à installer via build officiel qemu.org)

## Conclusion
Aucun blocage structural nouveau. Les vrais manques restent connus : overlay écran/tactile husky,
build u-boot (outillage), QEMU pour valider le boot, puis 5G/App Store au boot sur unité dev.

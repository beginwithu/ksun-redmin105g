# KernelSU-Next for Redmi Note 10 5G (`camellian` / `camellia`)

Custom-compiled **Linux 4.14.186** stock-based kernel with **[KernelSU-Next](https://github.com/KernelSU-Next/KernelSU-Next) (`v3.4.0-legacy`, UAPI v5, Manual Hook)** for **Xiaomi Redmi Note 10 5G (`M2103K19G` / `camellian_id`)** running stock **MIUI 14 Indonesia (`V14.0.6.0.TKSIDXM`, Android 13)**.

> **Verified on real hardware (`M2103K19G`, `V14.0.6.0.TKSIDXM`):**
> - KernelSU-Next status: **Working (`BUILT-IN (LEGACY)`, `v3.4.0-legacy`, `33327-5`)**
> - Hook mode: **Manual** (no Kprobes required)
> - Compatible with official signed **KernelSU-Next Manager `v3.4.2` (`33355-5`)**
> - **100% KABI / `MODVERSIONS` / LTO + CFI compatible** with stock `/vendor/lib/modules/*.ko` — Wi-Fi (`wlan_drv_gen4m`), Bluetooth (`bt_drv_connac1x`), GPS (`gps_drv`), FM Radio (`fmradio_drv_mt6631_6635`), Connectivity (`wmt_drv`, `wmt_chrdev_wifi`, `connfem`), VoLTE, and MediaTek `fpsgo` all load cleanly out of the box.

---

## Target Device & Build Details

| Property | Value |
|---|---|
| Device | Redmi Note 10 5G (`M2103K19G`, `camellian` / `camellia`) |
| SoC | MediaTek Dimensity 700 (`mt6833` / platform `mt6853`) |
| Stock Firmware | MIUI 14 Indonesia `V14.0.6.0.TKSIDXM` (Android 13) |
| Kernel Base | `MiCode/Xiaomi_Kernel_OpenSource` (`camellian-t-oss`, Linux `4.14.186`) |
| Toolchain | AOSP Clang `11.0.1` (`6443078` based on `r383902`) + LLD `11.0.1` + GCC `4.9` binutils |
| Vermagic | `4.14.186-perf-g82b8a4552e62 SMP preempt mod_unload modversions aarch64` |
| Security / ABI | `CONFIG_LTO_CLANG=y`, `CONFIG_CFI_CLANG=y`, `CONFIG_CFI_CLANG_SHADOW=y`, `CONFIG_MODVERSIONS=y` |
| KernelSU-Next | `legacy` branch (`v3.4.0-legacy`, `33327-5`), `CONFIG_KSU=y`, `CONFIG_KSU_MANUAL_HOOK=y` |

---

## Repository Structure

```text
.
├── README.md                                  # Project overview
├── INSTALATION.md                             # Step-by-step flashing, Manager setup & restore guide
├── AGENTS.md                                  # Build guide, architecture notes & AI agent instructions
├── configs/
│   └── stock_config.txt                       # Exact /proc/config.gz dumped from V14.0.6.0.TKSIDXM
├── patches/
│   ├── 0001-camellian-t-oss-kernelsu-next-manual-hooks.patch
│   └── 0002-kernelsu-next-legacy-kabi-and-uapi-v5.patch
├── scripts/
│   └── build.sh                               # End-to-end reproducible kernel & boot.img build script
├── tools/
│   └── bin/bc                                 # Pure Python drop-in bc for kernel/time/timeconst.bc
├── AnyKernel3/                                # Configured AnyKernel3 template for camellian/camellia
└── release/
    ├── boot_ksun_V14.0.6.0.TKSIDXM.img        # Ready-to-flash patched boot image (Header v2)
    ├── vbmeta_disabled.img                    # Empty AVB vbmeta (flags=3, verity + verification off)
    ├── stock_boot_V14.0.6.0.TKSIDXM.img       # SHA256-verified official stock boot.img backup
    ├── stock_vbmeta_V14.0.6.0.TKSIDXM.img     # Official stock vbmeta.img backup
    ├── KernelSU-Next-v3.4.0-legacy-camellian-V14.0.6.0.TKSIDXM-AnyKernel3.zip
    ├── KernelSU_Next_v3.4.2_33355-release.apk # Official KernelSU-Next Manager APK
    └── SHA256SUMS.txt                         # Checksums for all release files
```

---

## Quick Links

- **Want to flash on your phone?** Follow **[INSTALLATION.md](./INSTALLATION.md)**.
- **Want to rebuild or maintain this kernel?** See **[CONTRIBUTING.md](./CONTRIBUTING.md)** and `scripts/build.sh`.

---

## Disclaimer

Flashing custom boot images and unlocking your bootloader carries inherent risks and voids warranty. Unlocking the bootloader will wipe user data. Always verify your exact firmware version (`V14.0.6.0.TKSIDXM`) and keep `release/stock_boot_V14.0.6.0.TKSIDXM.img` + `release/stock_vbmeta_V14.0.6.0.TKSIDXM.img` handy as backups.

## Credits

- [Xiaomi MiCode](https://github.com/MiCode/Xiaomi_Kernel_OpenSource) (`camellian-t-oss` kernel source)
- [KernelSU-Next](https://github.com/KernelSU-Next/KernelSU-Next) (`legacy` branch & Manager)
- [osm0sis / AnyKernel3](https://github.com/osm0sis/AnyKernel3)
- Android Open Source Project (AOSP Clang `r383902` & `mkbootimg` / `avbtool`)

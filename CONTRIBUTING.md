# CONTRIBUTING.md — Build & Maintenance Guide

This document provides complete technical context for developers and AI coding agents working on this **Redmi Note 10 5G (`camellian` / `camellia`) KernelSU-Next** kernel project.

---

## Project Summary

- **Goal:** Build and maintain a drop-in, stock-compatible Linux `4.14.186` kernel with **KernelSU-Next (`legacy` branch, Manual Hook)** for **Redmi Note 10 5G (`M2103K19G`, `camellian_id`, MIUI `V14.0.6.0.TKSIDXM`, Android 13)**.
- **Core Design Principle:** Preserve **100% KABI compatibility** with stock proprietary MediaTek vendor modules (`/vendor/lib/modules/*.ko`) so no vendor partition modifications or module rebuilds are needed.

---

## Exact Toolchain & Sources

| Component | Source / Exact Version |
|---|---|
| Kernel Source | `https://github.com/MiCode/Xiaomi_Kernel_OpenSource.git` — branch `camellian-t-oss` |
| KernelSU-Next | `https://github.com/KernelSU-Next/KernelSU-Next.git` — branch `legacy` |
| Compiler (exact Xiaomi match) | AOSP Clang `11.0.1` (`Android 6443078 based on r383902`, `LLD 11.0.1`) from `android.googlesource.com/platform/prebuilts/clang/host/linux-x86` (`android11-release/clang-r383902`) |
| Binutils (64-bit) | AOSP `aarch64-linux-android-4.9` (`android11-release`) |
| Binutils (32-bit compat VDSO) | AOSP `arm-linux-androideabi-4.9` (`android11-release`) |
| Boot Image Tools | `mkbootimg`, `unpack_bootimg`, `avbtool` (from `android-tools`) |
| Stock Boot / VBMeta Source | Official Xiaomi OTA `miui_CAMELLIANIDGlobal_V14.0.6.0.TKSIDXM_7eb59eb2ae_13.0.zip` (`payload.bin` `boot` partition SHA-256: `f3c2d5630d3ab42e5750706923971bf16c8cd16590975b1108b190e697263256`) |

---

## Critical Gotchas & Invariants (DO NOT BREAK)

### 1. KABI & `CONFIG_MODVERSIONS` Preservation (Wi-Fi / BT / GPS / FPSGO)
Stock `/vendor/lib/modules/*.ko` (`wlan_drv_gen4m.ko`, `wmt_drv.ko`, `wmt_chrdev_wifi.ko`, `bt_drv_connac1x.ko`, `gps_drv.ko`, `fmradio_drv_mt6631_6635.ko`, `connfem.ko`, `fpsgo.ko`) are compiled against the stock kernel with `CONFIG_MODVERSIONS=y`, `CONFIG_LTO_CLANG=y`, and `CONFIG_CFI_CLANG=y`.

To keep all 8 modules loading cleanly:
1. **Use exact `configs/stock_config.txt`** (not raw `camellian_id_defconfig`, which differs on 5 options including `CONFIG_ARCH_MTK_PROJECT="camellia"` vs `"camellian"`).
2. **Match `vermagic` byte-for-byte:**
   - Set `CONFIG_LOCALVERSION="-perf-g82b8a4552e62"`
   - Disable `CONFIG_LOCALVERSION_AUTO` (`# CONFIG_LOCALVERSION_AUTO is not set`)
   - Pass `LOCALVERSION=""` to `make` so `scripts/setlocalversion` never appends `+` or `-dirty`.
   - Expected `vermagic`: `4.14.186-perf-g82b8a4552e62 SMP preempt mod_unload modversions aarch64`.
3. **Keep `CONFIG_LTO_CLANG=y`, `CONFIG_CFI_CLANG=y`, `CONFIG_CFI_CLANG_SHADOW=y`, `CONFIG_MODVERSIONS=y`** and build with **AOSP Clang `r383902`** (`6443078`).
4. **DO NOT allow `KernelSU-Next/kernel/Kbuild` to auto-patch `include/linux/seccomp.h`!**
   - Upstream `KernelSU-Next/kernel/Kbuild` attempts to inject `atomic_t filter_count;` into `struct seccomp` via `sed -i`.
   - On Linux 4.14 (`< 5.9`), `filter_count` is never used (`app_profile.c` uses `put_seccomp_filter(current)`), yet modifying `struct seccomp` inside `struct task_struct` changes `genksyms` CRCs for exported symbols taking `struct task_struct *` and breaks vendor module loading!
   - This is fixed in `patches/0002-kernelsu-next-legacy-kabi-and-uapi-v5.patch`.

### 2. KernelSU-Next UAPI Version (`5` vs `6`)
- `KernelSU-Next` `legacy` HEAD bumped `KERNEL_SU_UAPI_VERSION` to `6` in commit `0b17f242` for the `preinit` runner feature.
- On Linux 4.14, `CONFIG_HEADERS_INSTALL` is absent so `KSU_NO_PREINIT` is set automatically, and the latest official signed Manager APK (`v3.4.2`, `33355-5`) expects UAPI version `5`.
- `patches/0002-kernelsu-next-legacy-kabi-and-uapi-v5.patch` pins `KERNEL_SU_UAPI_VERSION` to `5` while retaining all latest bugfixes from `legacy` HEAD. Re-evaluate this when an official signed UAPI v6 Manager APK is released.

### 3. Manual Hook Integration Points (`patches/0001-...patch`)
Because `# CONFIG_KPROBES is not set` on stock `camellian` 4.14, `CONFIG_KSU_MANUAL_HOOK=y` is required. LSM hooks (`inode_permission`, `inode_rename`, `task_fix_setuid`) are registered automatically by `ksu_lsm_hook_init()`. Manual hooks are applied in:
- `kernel/reboot.c` (`SYSCALL_DEFINE4(reboot)`): `ksu_handle_sys_reboot(magic1, magic2, cmd, &arg)` (placed **before** `ns_capable`)
- `fs/exec.c` (`do_execveat_common`): `ksu_handle_execveat(&fd, &filename, &argv, &envp, &flags)`
- `fs/open.c` (`SYSCALL_DEFINE3(faccessat)`): `ksu_handle_faccessat(&dfd, &filename, &mode, NULL)`
- `fs/stat.c` (`vfs_statx`, `SYSCALL_DEFINE2(newfstat)`, `SYSCALL_DEFINE2(fstat64)`): `ksu_handle_stat`, `ksu_handle_newfstat_ret`, `ksu_handle_fstat64_ret`
- `fs/read_write.c` (`vfs_read`): `if (unlikely(ksu_init_rc_hook)) ksu_handle_vfs_read(&file, &buf, &count, &pos)`
- `drivers/input/input.c` (`input_handle_event`): `if (unlikely(ksu_input_hook)) ksu_handle_input_handle_event(&type, &code, &value)`
- `security/selinux/avc.c` (`slow_avc_audit`): `ksu_handle_slow_avc_audit(&tsid)`

### 4. Xiaomi `camellian-t-oss` & Modern Host Build Fixes (`patches/0001-...patch`)
- **OpenSSL 3.5+ host (`scripts/Makefile`):** Add `-DOPENSSL_ENGINE_STUBS` to `HOSTCFLAGS_extract-cert.o` and `HOSTCFLAGS_sign-file.o` so host `extract-cert` links cleanly on Arch Linux / OpenSSL 3.5+.
- **Missing proprietary `millet` module (`drivers/Makefile` & `drivers/mihw/Makefile`):** Guard `mihw/` and `../../../vendor/xiaomi/kernel_modules/mihw/millet/` with `$(wildcard ...)` (`millet_can_attach` / `millet_cancel_attach` are already `__weak` in `kernel/cgroup/freezer.c`).
- **Duplicate `mtk_vcodec_mem.o` (`drivers/media/platform/mtk-vcu/Makefile`):** Remove the duplicate `mtk_vcodec_mem.o` from `obj-$(CONFIG_VIDEO_MEDIATEK_VCU)` (already included in `mtk-vcu-y`) to avoid `ld.lld: duplicate symbol: mtk_vcu_mem_init`.
- **Missing `bc` on host (`tools/bin/bc`):** Prepended to `PATH` to generate `include/generated/timeconst.h` without requiring system `bc`.

### 5. Boot Image Format & AVB (`vbmeta`)
- Stock `boot.img` uses **Boot Image Header v2** with **pure `Image.gz`** (NOT `Image.gz-dtb`) in the kernel slot and a separate 161,191-byte `dtb` section.
- Build make target **`Image.gz`** (not `Image.gz-dtb`, which fails because `camellia/cust.dtsi` is absent from `camellian-t-oss`), and repack with stock `ramdisk` and stock `dtb`:
  - `header_version=2`, `pagesize=2048`, `base=0x40000000`, `kernel_offset=0x00080000`, `ramdisk_offset=0x11100000`, `second_offset=0x00000000`, `tags_offset=0x07c80000`, `dtb_offset=0x07c80000`, `os_version=12.0.0`, `os_patch_level=2023-08`, `cmdline="bootopt=64S3,32N2,64N2 buildvariant=user"`.
- Stock `vbmeta` has a Chain Partition descriptor for `boot`. Always flash `release/vbmeta_disabled.img` (`avbtool make_vbmeta_image --flags 3 --padding_size 4096`) alongside `boot_ksun` to prevent AVB bootloop at the Redmi logo.

---

## Rebuilding from Scratch

Run the provided end-to-end build script:
```bash
./scripts/build.sh
```
This script clones `camellian-t-oss` + `KernelSU-Next (legacy)`, downloads the exact AOSP Clang `r383902` + GCC `4.9` toolchains, applies both patches in `patches/`, compiles `Image.gz` with LTO+CFI, verifies `vermagic` and KSU symbols, and repacks `release/boot_ksun_V14.0.6.0.TKSIDXM.img` and the AnyKernel3 zip.

## Verification Checklist Before Publishing Any New Build

1. Confirm `vermagic` in `out/arch/arm64/boot/Image` is exactly `4.14.186-perf-g82b8a4552e62 SMP preempt mod_unload modversions aarch64`.
2. Confirm `llvm-nm out/vmlinux` contains `__initcall_*kernelsu_init*`, `kernelsu_init`, and all `ksu_handle_*` symbols.
3. Confirm `module_layout` (`0xa9d1726f`), `__cfi_slowpath` (`0x5356009c`), `wake_up_process` (`0x503f90f8`), and `cfg80211_connect_done` (`0x530dcd31`) CRCs match stock.
4. Confirm repacked `boot_ksun` header, `ramdisk`, and `dtb` match `release/stock_boot_V14.0.6.0.TKSIDXM.img` via `unpack_bootimg`.
5. Keep heavy directories (`kernel/`, `KernelSU-Next/`, `toolchain/`, `out/`, `boot_work/`, `*.log`) git-ignored.

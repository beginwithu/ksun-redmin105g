# Installation Guide — KernelSU-Next for Redmi Note 10 5G (`camellian`)

This guide explains how to install **KernelSU-Next (`v3.4.0-legacy`, Manual Hook)** on **Redmi Note 10 5G (`M2103K19G` / `camellian_id`)** running stock **MIUI `V14.0.6.0.TKSIDXM` (Android 13)**.

---

## Prerequisites

1. **Exact Device & ROM:**
   - Device codename: `camellian` / `camellia` (`M2103K19G`)
   - Firmware: **MIUI `V14.0.6.0.TKSIDXM`** (Android 13, Kernel `4.14.186-perf-g82b8a4552e62`)
   - Check via ADB:
     ```bash
     adb shell getprop ro.build.fingerprint
     adb shell uname -r
     ```
2. **Unlocked Bootloader (UBL):**
   - Your bootloader **must be officially unlocked** via Xiaomi Mi Unlock before flashing.
   - **Warning:** Unlocking the bootloader performs a factory reset and wipes all user data. Back up your data first.
3. **PC Tools:**
   - `adb` and `fastboot` installed on your computer.

---

## Method 1: Fastboot Flash (Recommended — No Custom Recovery Required)

### 1. Reboot to Fastboot Mode
Either run:
```bash
adb reboot bootloader
```
Or power off the phone and hold **Volume Down + Power** until the **FASTBOOT** screen appears.

### 2. Verify Connection & Active Slot
```bash
fastboot devices
fastboot getvar unlocked
fastboot getvar current-slot
```
Confirm `unlocked: yes` and note your active slot (`a` or `b`, usually `a`). Replace `_a` below with `_b` if your active slot is `b`.

### 3. Flash KernelSU-Next Boot Image & Disable AVB `vbmeta`
> **Important:** Stock `vbmeta` on MediaTek MIUI 14 (`camellian`) includes a Chain Partition descriptor for `boot`. Flashing `boot_ksun` **without** flashing `vbmeta_disabled.img` will cause an immediate bootloop at the Redmi logo.

```bash
fastboot flash boot_a release/boot_ksun_V14.0.6.0.TKSIDXM.img
fastboot flash vbmeta_a release/vbmeta_disabled.img
fastboot reboot
```

Wait for the phone to boot normally into MIUI.

---

## Method 2: AnyKernel3 Zip (via TWRP / OrangeFox Recovery)

If you already have a working custom recovery (TWRP / OrangeFox) installed:

1. Copy `release/KernelSU-Next-v3.4.0-legacy-camellian-V14.0.6.0.TKSIDXM-AnyKernel3.zip` to your device storage.
2. Boot into custom recovery and flash the zip.
3. If the device loops at the Redmi logo on first boot, boot into Fastboot and flash `vbmeta_disabled.img` to your active slot:
   ```bash
   fastboot flash vbmeta_a release/vbmeta_disabled.img
   fastboot reboot
   ```

---

## Install KernelSU-Next Manager APK

1. Copy the official Manager APK to your phone:
   ```bash
   adb push release/KernelSU_Next_v3.4.2_33355-release.apk /sdcard/Download/
   ```
   *(Note: MIUI often blocks direct `adb install` with `INSTALL_FAILED_USER_RESTRICTED` unless "Install via USB" is enabled with a Mi account. Pushing to `/sdcard/Download/` and installing from File Manager always works.)*
2. On your phone, open **File Manager → Download**, tap **`KernelSU_Next_v3.4.2_33355-release.apk`**, and install it.
3. Open **KernelSU-Next**.

---

## Post-Install Verification

Inside **KernelSU-Next Manager**, verify:
- Status: **`Working`** (`BUILT-IN (LEGACY)`)
- Version: **`v3.4.0-legacy (33327-5)`**
- Manager version: **`v3.4.2 (33355-5)`**
- Hook mode: **`Manual`**

You can also verify kernel & MediaTek vendor drivers via ADB:
```bash
adb shell uname -a
adb shell lsmod
```
Confirm that all MediaTek vendor modules are loaded (`wlan_drv_gen4m`, `wmt_chrdev_wifi`, `wmt_drv`, `bt_drv_connac1x`, `gps_drv`, `fmradio_drv_mt6631_6635`, `connfem`, `fpsgo`) and that Wi-Fi, Bluetooth, GPS, and mobile data work normally.

---

## Safe Mode (If a Module Causes a Bootloop)

Because `drivers/input/input.c` (`ksu_handle_input_handle_event`) is hooked, you can trigger **KernelSU Safe Mode** by pressing **Volume Down 3 times** during boot to disable all KernelSU modules automatically.

---

## Restore to Stock (Uninstall KernelSU-Next)

To return completely to the stock MIUI `V14.0.6.0.TKSIDXM` kernel and `vbmeta`:

```bash
# Enter Fastboot (Volume Down + Power)
fastboot flash boot_a release/stock_boot_V14.0.6.0.TKSIDXM.img
fastboot flash vbmeta_a release/stock_vbmeta_V14.0.6.0.TKSIDXM.img
fastboot reboot
```

Then uninstall the **KernelSU-Next** app normally from Android.

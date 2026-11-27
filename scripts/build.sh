#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

echo "[1/6] Cloning kernel source & KernelSU-Next (legacy) if missing..."
if [ ! -d "$ROOT_DIR/kernel" ]; then
  git clone --depth=1 -b camellian-t-oss https://github.com/MiCode/Xiaomi_Kernel_OpenSource.git "$ROOT_DIR/kernel"
fi

if [ ! -d "$ROOT_DIR/KernelSU-Next" ]; then
  git clone -b legacy https://github.com/KernelSU-Next/KernelSU-Next.git "$ROOT_DIR/KernelSU-Next"
fi

echo "[2/6] Downloading AOSP Clang r383902 (6443078) & GCC 4.9 toolchains if missing..."
mkdir -p "$ROOT_DIR/toolchain"
if [ ! -x "$ROOT_DIR/toolchain/clang-r383902/bin/clang" ]; then
  mkdir -p "$ROOT_DIR/toolchain/clang-r383902"
  curl -L --fail "https://android.googlesource.com/platform/prebuilts/clang/host/linux-x86/+archive/refs/heads/android11-release/clang-r383902.tar.gz" \
    | tar -xz -C "$ROOT_DIR/toolchain/clang-r383902"
fi
if [ ! -x "$ROOT_DIR/toolchain/gcc64/bin/aarch64-linux-android-ld" ]; then
  mkdir -p "$ROOT_DIR/toolchain/gcc64"
  curl -L --fail "https://android.googlesource.com/platform/prebuilts/gcc/linux-x86/aarch64/aarch64-linux-android-4.9/+archive/refs/heads/android11-release.tar.gz" \
    | tar -xz -C "$ROOT_DIR/toolchain/gcc64"
fi
if [ ! -x "$ROOT_DIR/toolchain/gcc32/bin/arm-linux-androideabi-ld" ]; then
  mkdir -p "$ROOT_DIR/toolchain/gcc32"
  curl -L --fail "https://android.googlesource.com/platform/prebuilts/gcc/linux-x86/arm/arm-linux-androideabi-4.9/+archive/refs/heads/android11-release.tar.gz" \
    | tar -xz -C "$ROOT_DIR/toolchain/gcc32"
fi

echo "[3/6] Applying patches and linking KernelSU-Next..."
ln -sfn ../../KernelSU-Next/kernel "$ROOT_DIR/kernel/drivers/kernelsu"
if ! grep -q "ksu_handle_sys_reboot" "$ROOT_DIR/kernel/kernel/reboot.c"; then
  git -C "$ROOT_DIR/kernel" apply "$ROOT_DIR/patches/0001-camellian-t-oss-kernelsu-next-manual-hooks.patch"
fi
if grep -q "#define KERNEL_SU_UAPI_VERSION 6" "$ROOT_DIR/KernelSU-Next/uapi/supercall.h"; then
  git -C "$ROOT_DIR/KernelSU-Next" apply "$ROOT_DIR/patches/0002-kernelsu-next-legacy-kabi-and-uapi-v5.patch"
fi

echo "[4/6] Preparing stock-matched .config with KernelSU-Next..."
export PATH="$ROOT_DIR/tools/bin:$ROOT_DIR/toolchain/clang-r383902/bin:$ROOT_DIR/toolchain/gcc64/bin:$ROOT_DIR/toolchain/gcc32/bin:$PATH"
mkdir -p "$ROOT_DIR/out"
cp "$ROOT_DIR/configs/stock_config.txt" "$ROOT_DIR/out/.config"
sed -i 's/^CONFIG_LOCALVERSION=.*/CONFIG_LOCALVERSION="-perf-g82b8a4552e62"/' "$ROOT_DIR/out/.config"
sed -i 's/^CONFIG_LOCALVERSION_AUTO=y/# CONFIG_LOCALVERSION_AUTO is not set/' "$ROOT_DIR/out/.config"
cat >> "$ROOT_DIR/out/.config" <<'EOF'
CONFIG_KSU=y
CONFIG_KSU_MANUAL_HOOK=y
# CONFIG_KSU_DEBUG is not set
# CONFIG_KSU_DISABLE_MANAGER is not set
# CONFIG_KSU_DISABLE_POLICY is not set
# CONFIG_KSU_ALLOWLIST_WORKAROUND is not set
EOF

MAKE_FLAGS=(
  O="$ROOT_DIR/out"
  ARCH=arm64
  CC=clang
  CLANG_TRIPLE=aarch64-linux-gnu-
  CROSS_COMPILE=aarch64-linux-android-
  CROSS_COMPILE_ARM32=arm-linux-androideabi-
  LD=ld.lld
  AR=llvm-ar
  NM=llvm-nm
  OBJCOPY=llvm-objcopy
  OBJDUMP=llvm-objdump
  STRIP=llvm-strip
  LOCALVERSION=""
)

make -C "$ROOT_DIR/kernel" "${MAKE_FLAGS[@]}" olddefconfig

echo "[5/6] Compiling Image.gz (LTO + CFI)..."
make -C "$ROOT_DIR/kernel" -j"$(nproc)" "${MAKE_FLAGS[@]}" Image.gz

echo "[6/6] Repacking boot_ksun_V14.0.6.0.TKSIDXM.img and AnyKernel3 zip..."
mkdir -p "$ROOT_DIR/boot_work" "$ROOT_DIR/release"
if [ -f "$ROOT_DIR/release/stock_boot_V14.0.6.0.TKSIDXM.img" ]; then
  unpack_bootimg --boot_img "$ROOT_DIR/release/stock_boot_V14.0.6.0.TKSIDXM.img" --out "$ROOT_DIR/boot_work/stock_unpacked"
  mkbootimg \
    --header_version 2 \
    --os_version 12.0.0 \
    --os_patch_level 2023-08 \
    --pagesize 2048 \
    --base 0x40000000 \
    --kernel_offset 0x00080000 \
    --ramdisk_offset 0x11100000 \
    --second_offset 0x00000000 \
    --tags_offset 0x07c80000 \
    --dtb_offset 0x07c80000 \
    --cmdline "bootopt=64S3,32N2,64N2 buildvariant=user" \
    --kernel "$ROOT_DIR/out/arch/arm64/boot/Image.gz" \
    --ramdisk "$ROOT_DIR/boot_work/stock_unpacked/ramdisk" \
    --dtb "$ROOT_DIR/boot_work/stock_unpacked/dtb" \
    -o "$ROOT_DIR/release/boot_ksun_V14.0.6.0.TKSIDXM.img"
fi

cp "$ROOT_DIR/out/arch/arm64/boot/Image.gz" "$ROOT_DIR/AnyKernel3/Image.gz"
python3 - "$ROOT_DIR" <<'PYEOF'
import os, sys, zipfile
root = sys.argv[1]
ak3 = os.path.join(root, "AnyKernel3")
zpath = os.path.join(root, "release", "KernelSU-Next-v3.4.0-legacy-camellian-V14.0.6.0.TKSIDXM-AnyKernel3.zip")
with zipfile.ZipFile(zpath, "w", zipfile.ZIP_DEFLATED) as zf:
    for r, dirs, files in os.walk(ak3):
        dirs[:] = [d for d in dirs if d != ".git"]
        for fn in files:
            if fn in ("README.md", ".gitignore"): continue
            full = os.path.join(r, fn)
            zf.write(full, os.path.relpath(full, ak3))
PYEOF
rm -f "$ROOT_DIR/AnyKernel3/Image.gz"

(cd "$ROOT_DIR/release" && sha256sum *.img *.zip *.apk > SHA256SUMS.txt)
echo "Build complete! Artifacts in $ROOT_DIR/release/"

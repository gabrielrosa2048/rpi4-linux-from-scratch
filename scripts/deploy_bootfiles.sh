#!/bin/bash
# scripts/deploy_bootfiles.sh
# Copia kernel + dtb + firmware + U-Boot + config.txt para a partição BOOT do SD

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

BOOT_DEV="${1:-/dev/mmcblk0p1}"   # partição BOOT (default)
BOOT_MNT="/mnt/boot"

KERNEL_DIR="${REPO_ROOT}/kernel"
FIRMWARE_DIR="${REPO_ROOT}/bootloader/firmware"
FIRMWARE_BOOT_DIR="${FIRMWARE_DIR}/boot"
UBOOT_DIR="${REPO_ROOT}/bootloader/u-boot"
CONFIG_TXT="${REPO_ROOT}/bootloader/config.txt"

echo ">>> Dispositivo BOOT: ${BOOT_DEV}"
echo ">>> Ponto de montagem: ${BOOT_MNT}"

# monta
sudo mkdir -p "${BOOT_MNT}"
if findmnt -no TARGET "${BOOT_DEV}" >/dev/null 2>&1; then
  echo ">>> ${BOOT_DEV} já está montado, desmontando..."
  sudo umount "${BOOT_DEV}"
fi
echo ">>> Montando ${BOOT_DEV} em ${BOOT_MNT}"
sudo mount -t vfat "${BOOT_DEV}" "${BOOT_MNT}"

# --- Kernel Image ---
if [[ -f "${KERNEL_DIR}/arch/arm64/boot/Image" ]]; then
  echo ">>> Copiando kernel Image"
  sudo install -m0644 "${KERNEL_DIR}/arch/arm64/boot/Image" "${BOOT_MNT}/"
else
  echo "!!! Kernel Image não encontrado em ${KERNEL_DIR}/arch/arm64/boot/"
fi

# --- DTB do kernel ---
if [[ -f "${KERNEL_DIR}/arch/arm64/boot/dts/broadcom/bcm2711-rpi-4-b.dtb" ]]; then
  echo ">>> Copiando bcm2711-rpi-4-b.dtb (kernel)"
  sudo install -m0644 "${KERNEL_DIR}/arch/arm64/boot/dts/broadcom/bcm2711-rpi-4-b.dtb" "${BOOT_MNT}/"
else
  echo "!!! DTB do kernel não encontrado"
fi

# --- Firmware (dtb e arquivos de boot) ---
if [[ -f "${FIRMWARE_DIR}/bcm2711-rpi-4-b.dtb" ]]; then
  echo ">>> Copiando bcm2711-rpi-4-b.dtb (firmware)"
  sudo install -m0644 "${FIRMWARE_DIR}/bcm2711-rpi-4-b.dtb" "${BOOT_MNT}/"
fi

for f in start4.elf fixup4.dat bootcode.bin; do
  if [[ -f "${FIRMWARE_BOOT_DIR}/${f}" ]]; then
    echo ">>> Copiando ${f} (firmware/boot)"
    sudo install -m0644 "${FIRMWARE_BOOT_DIR}/${f}" "${BOOT_MNT}/"
  else
    echo "!!! ${f} não encontrado em firmware/boot"
  fi
done

# --- Config.txt ---
if [[ -f "${CONFIG_TXT}" ]]; then
  echo ">>> Copiando config.txt"
  sudo install -m0644 "${CONFIG_TXT}" "${BOOT_MNT}/"
fi

# --- U-Boot ---
if [[ -f "${UBOOT_DIR}/u-boot.bin" ]]; then
  echo ">>> Copiando u-boot.bin"
  sudo install -m0644 "${UBOOT_DIR}/u-boot.bin" "${BOOT_MNT}/"
else
  echo "!!! u-boot.bin não encontrado em ${UBOOT_DIR}"
fi

# --- Boot.scr (se existir) ---
if [[ -f "${REPO_ROOT}/bootloader/boot.scr" ]]; then
  echo ">>> Copiando boot.scr"
  sudo install -m0644 "${REPO_ROOT}/bootloader/boot.scr" "${BOOT_MNT}/"
fi

sync
echo ">>> Desmontando ${BOOT_MNT}"
sudo umount "${BOOT_MNT}"

echo "========================================"
echo "Arquivos copiados para a partição BOOT:"
echo " - Kernel Image"
echo " - DTB do kernel"
echo " - Firmware: bcm2711-rpi-4-b.dtb, start4.elf, fixup4.dat, bootcode.bin"
echo " - config.txt"
echo " - u-boot.bin"
echo " - boot.scr (se existir)"
echo "========================================"

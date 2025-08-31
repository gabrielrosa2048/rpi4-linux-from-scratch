#!/bin/bash
# scripts/gen_boot_cmd.sh
# Gera bootloader/boot_cmd.txt (script de U-Boot) e opcionalmente bootloader/boot.scr
# Uso:
#   scripts/gen_boot_cmd.sh                 # root=/dev/mmcblk0p2 (padrão)
#   scripts/gen_boot_cmd.sh /dev/sda2       # root custom
#   ROOTDEV=/dev/mmcblk1p2 scripts/gen_boot_cmd.sh  # via env

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
OUT_DIR="${REPO_ROOT}/bootloader"
DEST_TXT="${OUT_DIR}/boot_cmd.txt"
DEST_SCR="${OUT_DIR}/boot.scr"

# Rootfs padrão: segunda partição do SD
ROOTDEV="${1:-${ROOTDEV:-/dev/mmcblk0p2}}"

mkdir -p "${OUT_DIR}"

# Gera boot_cmd.txt
cat > "${DEST_TXT}" <<'EOF'
# U-Boot script para Raspberry Pi 4 (RPi4)
# Carrega kernel (Image) e DTB da partição FAT (mmc 0:1) e boota com booti.
# Gerado por scripts/gen_boot_cmd.sh

echo "RPi4: iniciando boot via U-Boot"

setenv kernel_addr_r 0x200000
setenv fdt_addr_r    0x5600000

fatload mmc 0:1 ${kernel_addr_r} Image
fatload mmc 0:1 ${fdt_addr_r} bcm2711-rpi-4-b.dtb
setenv bootargs '8250.nr_uarts=1 console=ttyS0,115200 root=/dev/mmcblk0p2 rootwait rw init=/bin/sh'
booti ${kernel_addr_r} - ${fdt_addr_r}
EOF

echo "Gerado: ${DEST_TXT}"

# --- Gera boot.scr a partir do boot_cmd.txt ---
if ! command -v mkimage >/dev/null 2>&1; then
  echo "mkimage não encontrado. Instalando u-boot-tools (sudo necessário)..."
  sudo apt-get update && sudo apt-get install -y u-boot-tools
fi

if command -v mkimage >/dev/null 2>&1; then
  mkimage -A arm64 -T script -C none -n "RPi4 boot script" -d "${DEST_TXT}" "${DEST_SCR}"
  echo "Gerado: ${DEST_SCR}"
else
  echo "AVISO: mkimage ainda indisponível; não gerei ${DEST_SCR}."
fi
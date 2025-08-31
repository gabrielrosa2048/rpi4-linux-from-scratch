#!/bin/bash
# scripts/fetch_firmware.sh
# 1) Clona/atualiza https://github.com/raspberrypi/firmware em bootloader/firmware
# 2) Copia bcm2711-rpi-4-b.dtb, start4.elf, fixup4.dat, bootcode.bin para bootloader/

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

DEST_DIR="${REPO_ROOT}/bootloader"
FW_DIR="${DEST_DIR}/firmware"
FW_URL="https://github.com/raspberrypi/firmware.git"
FW_BOOT_DIR="${FW_DIR}/boot"

mkdir -p "${DEST_DIR}"

# Clone ou update do repo de firmware
if [[ ! -d "${FW_DIR}/.git" ]]; then
  echo ">>> Clonando firmware em ${FW_DIR}"
  git clone --depth=1 "${FW_URL}" "${FW_DIR}"
else
  echo ">>> Atualizando firmware em ${FW_DIR}"
  git -C "${FW_DIR}" fetch --depth=1 origin
  git -C "${FW_DIR}" reset --hard origin/master
fi


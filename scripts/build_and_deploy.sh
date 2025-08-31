#!/bin/bash
# build_and_deploy.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# --- Garantir permissões de execução ---
echo ">>> Ajustando permissões dos scripts em ${SCRIPT_DIR}"
chmod +x "${SCRIPT_DIR}"/*.sh

# --- Dispositivo alvo ---
SD_DEV="${1:-/dev/mmcblk0}"   # padrão se não for passado

echo "========================================"
echo "Script geral de build & deploy RPi4"
echo "Repo root: ${REPO_ROOT}"
echo "SD device: ${SD_DEV}"
echo "========================================"
echo 
echo

# --- 1) Particionar o SD ---
"${SCRIPT_DIR}/partition_sd.sh" "${SD_DEV}"

# --- 2) Gerar e exportar toolchain ---
XTOOLS_DIR="${REPO_ROOT}/toolchain/x-tools"
CROSSTOOL_DIR="${REPO_ROOT}/toolchain/crosstool-ng"

if [[ -d "${XTOOLS_DIR}" && -n "$(ls -A "${XTOOLS_DIR}")" ]]; then
  echo "Toolchain já existe em ${XTOOLS_DIR}, pulando compilação."
else
  echo "Compilando toolchain (isso pode demorar)"
  # apaga crosstool-ng antigo se existir
  [[ -d "${CROSSTOOL_DIR}" ]] && rm -rf "${CROSSTOOL_DIR}"
  "${SCRIPT_DIR}/build_toolchain.sh"
  # apaga crosstool-ng depois da compilação
  [[ -d "${CROSSTOOL_DIR}" ]] && rm -rf "${CROSSTOOL_DIR}"
fi

source "${SCRIPT_DIR}/toolchain_env.sh"

# --- 3) U-Boot ---
"${SCRIPT_DIR}/build_uboot.sh"

# --- 4) Kernel ---
"${SCRIPT_DIR}/build_kernel.sh"

# --- 5) Firmware ---
"${SCRIPT_DIR}/fetch_firmware.sh"

# --- 6) Config.txt ---
"${SCRIPT_DIR}/gen_config_txt.sh"

# --- 7) boot.scr ---
"${SCRIPT_DIR}/gen_boot_cmd.sh"

# --- 8) Deploy boot ---
"${SCRIPT_DIR}/deploy_bootfiles.sh"

# --- 9) Rootfs ---
"${SCRIPT_DIR}/make_rootfs.sh"

# --- 10) Busybox ---
"${SCRIPT_DIR}/build_busybox.sh"
"${SCRIPT_DIR}/install_busybox.sh"

# --- 11) Deploy rootfs ---
"${SCRIPT_DIR}/deploy_rootfs.sh"
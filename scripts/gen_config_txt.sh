#!/bin/bash
# scripts/gen_config_txt.sh
# Gera bootloader/config.txt apropriado para Raspberry Pi 4 + U-Boot

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
DEST="${REPO_ROOT}/bootloader/config.txt"

# Detecta 64/32 bits a partir do ambiente, com fallback para 64 bits
BIT64=1
if [[ "${ARCH:-}" == "arm" ]] || [[ "${CROSS_COMPILE:-}" =~ ^arm- ]]; then
  BIT64=0
fi

mkdir -p "${REPO_ROOT}/bootloader"

cat > "${DEST}" <<EOF
# =========================
# config.txt - Raspberry Pi 4 + U-Boot
# Gerado por scripts/gen_config_txt.sh
# =========================

# Modo 64-bit (1) ou 32-bit (0)
arm_64bit=${BIT64}

# Habilita UART para logs de boot (GPIO 14/15, 115200)
enable_uart=1

# Use o U-Boot como "kernel" para a GPU firmware
kernel=u-boot.bin

# Device Tree da RPi 4 (o firmware também detecta automaticamente,
# mas mantemos explícito para consistência)
device_tree=bcm2711-rpi-4-b.dtb

EOF

echo "config.txt gerado em: ${DEST}"

#!/bin/bash
# scripts/deploy_rootfs.sh
# Copia o rootfs para a partição ROOT do SD (ext4)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
ROOTFS_DIR="${REPO_ROOT}/rootfs"

# Dispositivo (ajuste se necessário)
SD_DEV="${1:-/dev/mmcblk0}"
ROOT_PART="${SD_DEV}p2"
MNT_DIR="/mnt/rootfs"

echo ">>> Montando ${ROOT_PART} em ${MNT_DIR}"
sudo mkdir -p "${MNT_DIR}"
sudo mount "${ROOT_PART}" "${MNT_DIR}"

echo ">>> Limpando conteúdo antigo..."
sudo rm -rf "${MNT_DIR:?}/"*

echo ">>> Copiando rootfs..."
sudo cp -a "${ROOTFS_DIR}/." "${MNT_DIR}/"

echo ">>> Sincronizando e desmontando..."
sync
sudo umount "${MNT_DIR}"

echo "========================================"
echo "Rootfs copiado para ${ROOT_PART}"
echo "========================================"

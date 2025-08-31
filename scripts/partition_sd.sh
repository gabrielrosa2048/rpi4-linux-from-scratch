#!/bin/bash
# partition_sd.sh
# Cria /boot (FAT32, 512MiB) iniciando em 2MiB e / (ext4) com o restante.
set -euo pipefail

if [ -z "${1:-}" ]; then
  echo "Uso: $0 /dev/sdX|/dev/mmcblkY"
  exit 1
fi

DISK="$1"

echo ">>> ATENÇÃO: Isso vai apagar TODO o conteúdo de $DISK"
read -p "Deseja continuar? (yes/[no]) " ans
[ "$ans" = "yes" ] || exit 1

# Sufixo correto de partição: /dev/sdX1 -> "1", /dev/mmcblk0p1 -> "p1"
if [[ "$DISK" =~ mmcblk|nvme ]]; then
  P1="${DISK}p1"
  P2="${DISK}p2"
else
  P1="${DISK}1"
  P2="${DISK}2"
fi

# Desmonta se estiver montado
sudo umount "$P1" 2>/dev/null || true
sudo umount "$P2" 2>/dev/null || true

# Limpa e cria as partições
sudo wipefs -a "$DISK"
sudo parted -s "$DISK" mklabel msdos
sudo parted -s "$DISK" mkpart primary fat32 2MiB 514MiB
sudo parted -s "$DISK" set 1 boot on
sudo parted -s "$DISK" mkpart primary ext4 514MiB 100%

# Força o kernel a reler a tabela e espera udev
sudo partprobe "$DISK" || true
sleep 1
sudo udevadm settle || true

# Verifica se os nós apareceram
for i in {1..10}; do
  if [[ -b "$P1" && -b "$P2" ]]; then break; fi
  sleep 0.5
done
if [[ ! -b "$P1" || ! -b "$P2" ]]; then
  echo "Erro: partições $P1 / $P2 não apareceram. Verifique dmesg."
  exit 1
fi

echo ">>> Formatando partições..."
sudo mkfs.vfat -F 32 -n BOOT "$P1"
sudo mkfs.ext4 -F -L ROOT "$P2"

echo ">>> Layout final:"
lsblk -o NAME,SIZE,FSTYPE,LABEL,MOUNTPOINT "$DISK"

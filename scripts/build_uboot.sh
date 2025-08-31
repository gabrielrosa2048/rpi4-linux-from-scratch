#!/bin/bash
# scripts/build_uboot.sh
# 1) Clona U-Boot em bootloader/u-boot (git://git.denx.de/u-boot.git)
# 2) make <defconfig>   (auto: arm64 -> rpi_arm64_defconfig; arm -> rpi_4_defconfig)
# 3) make
# 4) copia u-boot.bin para ${REPO_ROOT}/bootloader e (se possível) para /bootloader

set -euo pipefail

# --- Layout do repositório ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
UBOOT_DIR="${REPO_ROOT}/bootloader/u-boot"
DEST_REPO_DIR="${REPO_ROOT}/bootloader"    # cópia sempre vai aqui
DEST_ABS_DIR="/bootloader"                 # cópia opcional (se existir e for gravável)

# --- Tenta auto-carregar o ambiente, se não estiver setado ---
if [[ -z "${CROSS_COMPILE:-}" || -z "${ARCH:-}" ]]; then
  for envfile in \
      "${REPO_ROOT}/scripts/toolchain_env.sh" \
      "${REPO_ROOT}/scripts/add_toolchain_env.sh"
  do
    if [[ -f "$envfile" ]]; then
      echo ">>> Sourcing $envfile"
      # shellcheck disable=SC1090
      source "$envfile"
      break
    fi
  done
fi

# --- Verificações de ambiente ---
: "${CROSS_COMPILE:?CROSS_COMPILE não definido. Rode:  source scripts/toolchain_env.sh}"
: "${ARCH:?ARCH não definido. Rode:  source scripts/toolchain_env.sh}"

# --- Seleção do defconfig (pode sobrescrever com DEFCONFIG=rpi_4_defconfig) ---
if [[ -n "${DEFCONFIG:-}" ]]; then
  SELECTED_DEFCONFIG="$DEFCONFIG"
else
  if [[ "${ARCH}" == "arm64" ]] || [[ "${CROSS_COMPILE}" == aarch64-* ]]; then
    SELECTED_DEFCONFIG="rpi_arm64_defconfig"
  else
    SELECTED_DEFCONFIG="rpi_4_defconfig"
  fi
fi

# --- Checagem rápida da toolchain ---
if ! command -v "${CROSS_COMPILE}gcc" >/dev/null 2>&1; then
  echo "Erro: não encontrei ${CROSS_COMPILE}gcc no PATH."
  echo "Verifique se a toolchain foi construída e se você 'sourçou' o script de env."
  exit 1
fi

echo ">>> REPO ROOT:      ${REPO_ROOT}"
echo ">>> U-Boot dir:     ${UBOOT_DIR}"
echo ">>> ARCH:           ${ARCH}"
echo ">>> CROSS_COMPILE:  ${CROSS_COMPILE}"
echo ">>> DEFCONFIG:      ${SELECTED_DEFCONFIG}"

# --- Dependências de build do U-Boot ---
echo ">>> Instalando dependências do U-Boot (sudo necessário)"
sudo apt-get update
sudo apt-get install -y \
  build-essential bc bison flex libssl-dev swig python3-dev \
  python3-setuptools device-tree-compiler git

# --- Clonar/atualizar U-Boot ---
mkdir -p "${REPO_ROOT}/bootloader"
if [[ ! -d "${UBOOT_DIR}/.git" ]]; then
  echo ">>> Clonando U-Boot em ${UBOOT_DIR}"
  git clone git://git.denx.de/u-boot.git "${UBOOT_DIR}"
else
  echo ">>> U-Boot já existe; atualizando (git pull)"
  git -C "${UBOOT_DIR}" pull --ff-only
fi

# --- Build ---
cd "${UBOOT_DIR}"
echo ">>> Limpando estado antigo (distclean)"
make distclean

echo ">>> Aplicando defconfig: ${SELECTED_DEFCONFIG}"
make "${SELECTED_DEFCONFIG}"

echo ">>> Compilando U-Boot"
make -j"$(nproc)"

# --- Resultado ---
echo
if [[ -f "${UBOOT_DIR}/u-boot.bin" ]]; then
  echo "Build OK!"
  echo "u-boot.bin: ${UBOOT_DIR}/u-boot.bin"
fi
# Listagem útil de artefatos
for f in u-boot.bin u-boot.img u-boot.map spl/u-boot-spl.bin; do
  [[ -f "$f" ]] && echo " - ${UBOOT_DIR}/$f"
done


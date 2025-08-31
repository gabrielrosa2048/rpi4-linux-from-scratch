#!/bin/bash
# scripts/build_kernel.sh
# 1) Clona https://github.com/raspberrypi/linux.git em kernel/
# 2) Compila usando ARCH e CROSS_COMPILE vindos do toolchain_env.sh

set -euo pipefail

# --- Layout do repositório ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
KERNEL_DIR="${REPO_ROOT}/kernel"

# --- (Opcional) tenta auto-carregar o ambiente, se faltar ---
if [[ -z "${CROSS_COMPILE:-}" || -z "${ARCH:-}" ]]; then
  for envfile in \
      "${REPO_ROOT}/scripts/toolchain_env.sh" \
      "${REPO_ROOT}/scripts/add_toolchain_env.sh"
  do
    [[ -f "$envfile" ]] || continue
    echo ">>> Sourcing $envfile"
    # shellcheck disable=SC1090
    source "$envfile" || true
  done
fi

# --- Verificações de ambiente ---
: "${ARCH:?ARCH não definido. Rode:  source scripts/toolchain_env.sh}"
: "${CROSS_COMPILE:?CROSS_COMPILE não definido. Rode:  source scripts/toolchain_env.sh}"

# Checa se a toolchain existe no PATH
if ! command -v "${CROSS_COMPILE}gcc" >/dev/null 2>&1; then
  echo "ERRO: não encontrei ${CROSS_COMPILE}gcc no PATH."
  echo "Certifique-se de ter construído a toolchain e executado: source scripts/toolchain_env.sh"
  exit 1
fi

echo ">>> REPO ROOT:      ${REPO_ROOT}"
echo ">>> KERNEL DIR:     ${KERNEL_DIR}"
echo ">>> ARCH:           ${ARCH}"
echo ">>> CROSS_COMPILE:  ${CROSS_COMPILE}"

# --- Dependências de build do kernel (Ubuntu/Debian) ---
echo ">>> Instalando dependências (sudo)"
sudo apt-get update
sudo apt-get install -y \
  bc bison flex libssl-dev libncurses-dev \
  dwarves device-tree-compiler git

# --- Clone/atualização do kernel ---
if [[ ! -d "${KERNEL_DIR}/.git" ]]; then
  echo ">>> Clonando kernel em ${KERNEL_DIR}"
  # Se quiser um branch específico, exporte KERNEL_BRANCH=rpi-5.10.y antes de rodar
  if [[ -n "${KERNEL_BRANCH:-}" ]]; then
    git clone --depth=1 -b "${KERNEL_BRANCH}" https://github.com/raspberrypi/linux.git "${KERNEL_DIR}"
  else
    git clone --depth=1 https://github.com/raspberrypi/linux.git "${KERNEL_DIR}"
  fi
else
  echo ">>> Atualizando kernel (git fetch/reset)"
  git -C "${KERNEL_DIR}" fetch --depth=1 origin
  if [[ -n "${KERNEL_BRANCH:-}" ]]; then
    git -C "${KERNEL_DIR}" checkout -B "${KERNEL_BRANCH}" "origin/${KERNEL_BRANCH}"
  else
    git -C "${KERNEL_DIR}" reset --hard origin/$(git -C "${KERNEL_DIR}" rev-parse --abbrev-ref HEAD)
  fi
fi

# --- Build ---
cd "${KERNEL_DIR}"

echo ">>> Limpando (mrproper)"
make mrproper

echo ">>> Aplicando defconfig bcm2711_defconfig"
make ARCH="${ARCH}" CROSS_COMPILE="${CROSS_COMPILE}" bcm2711_defconfig

echo ">>> Compilando kernel"
make -j"$(nproc)" ARCH="${ARCH}" CROSS_COMPILE="${CROSS_COMPILE}"

# Saídas úteis
KIMG="${KERNEL_DIR}/arch/${ARCH}/boot/Image"
DTB="${KERNEL_DIR}/arch/${ARCH}/boot/dts/broadcom/bcm2711-rpi-4-b.dtb"

echo
echo "========================================"
[[ -f "${KIMG}" ]] && echo "Kernel Image: ${KIMG}" || echo "Kernel Image não encontrado em ${KIMG}"
[[ -f "${DTB}" ]] && echo "DTB:          ${DTB}"  || echo "DTB não encontrado em ${DTB}"
echo "Build concluído."
echo "========================================"

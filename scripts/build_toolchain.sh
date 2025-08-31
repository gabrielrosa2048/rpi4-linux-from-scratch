#!/bin/bash
# scripts/build_toolchain.sh
# Clona, compila e instala o crosstool-NG localmente e gera a toolchain
# Saída final em: toolchain/x-tools/<TARGET>/

set -euo pipefail

# ===== Configurações =====
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

CTNG_DIR="${REPO_ROOT}/toolchain/crosstool-ng"
XTOOLS_DIR="${REPO_ROOT}/toolchain/x-tools"
DL_DIR="${REPO_ROOT}/toolchain/.dl"                 # cache de tarballs (opcional)
TARGET="aarch64-rpi4-linux-gnu"                     # ajuste se quiser outro sample
BUILD_DIR="${CTNG_DIR}/build-${TARGET}"

echo ">>> Repositório raiz: ${REPO_ROOT}"

# ===== Dependências (Ubuntu/Debian) =====
echo ">>> Instalando dependências (sudo necessário)"
sudo apt-get update
sudo apt-get install -y \
  build-essential gperf bison flex texinfo help2man gawk \
  libncurses5-dev python3-dev autoconf automake libtool \
  wget unzip git libtool-bin

# ===== Preparar diretórios =====
mkdir -p "${REPO_ROOT}/toolchain" "${XTOOLS_DIR}" "${DL_DIR}"

# ===== Clonar crosstool-NG (se faltar) =====
if [ ! -d "${CTNG_DIR}" ]; then
  echo ">>> Clonando crosstool-NG em ${CTNG_DIR}"
  git clone https://github.com/crosstool-ng/crosstool-ng "${CTNG_DIR}"
else
  echo ">>> crosstool-NG já encontrado em ${CTNG_DIR}"
fi

# ===== Construir/instalar crosstool-NG localmente =====
cd "${CTNG_DIR}"
echo ">>> bootstrap/configure/make do crosstool-NG"
./bootstrap
./configure --prefix="${CTNG_DIR}"
make -j"$(nproc)"
make install

# Disponibiliza o ct-ng recém-instalado
export PATH="${CTNG_DIR}/bin:${PATH}"

# ===== Configurar build da toolchain =====
mkdir -p "${BUILD_DIR}"
cd "${BUILD_DIR}"

echo ">>> Aplicando sample: ${TARGET}"
# Gera .config base para o alvo
ct-ng "${TARGET}"

# Força a saída da toolchain e cache dentro do repositório
# CT_PREFIX_DIR: onde a toolchain será instalada
# CT_LOCAL_TARBALLS_DIR: onde ficam os tarballs baixados
# CT_SAVE_TARBALLS: manter tarballs em cache
echo ">>> Ajustando .config para instalar em ${XTOOLS_DIR}"
if grep -q '^CT_PREFIX_DIR=' .config; then
  sed -ri "s|^CT_PREFIX_DIR=.*|CT_PREFIX_DIR=\"${XTOOLS_DIR}\"|" .config
else
  echo "CT_PREFIX_DIR=\"${XTOOLS_DIR}\"" >> .config
fi

if grep -q '^CT_LOCAL_TARBALLS_DIR=' .config; then
  sed -ri "s|^CT_LOCAL_TARBALLS_DIR=.*|CT_LOCAL_TARBALLS_DIR=\"${DL_DIR}\"|" .config
else
  echo "CT_LOCAL_TARBALLS_DIR=\"${DL_DIR}\"" >> .config
fi

# garantir cache salvo
if grep -q '^# CT_SAVE_TARBALLS is not set' .config; then
  sed -ri "s|^# CT_SAVE_TARBALLS is not set|CT_SAVE_TARBALLS=y|" .config
elif ! grep -q '^CT_SAVE_TARBALLS=' .config; then
  echo "CT_SAVE_TARBALLS=y" >> .config
fi

# Consolida opções padrão do sample
ct-ng olddefconfig

# ===== Build da toolchain =====
echo ">>> Construindo toolchain (pode demorar)"
ct-ng build

echo
echo "===================================================="
echo "Toolchain concluída!"
echo "Prefixo: ${XTOOLS_DIR}"
echo "Binários: ${XTOOLS_DIR}/${TARGET}/bin"
echo
echo "Para usar nesta sessão:"
echo "  export PATH=\"${XTOOLS_DIR}/${TARGET}/bin:\$PATH\""
echo "  ${TARGET}-gcc -v"
echo "===================================================="

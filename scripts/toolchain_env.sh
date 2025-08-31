#!/bin/bash
# scripts/toolchain_env.sh
# Detecta a toolchain em toolchain/x-tools/ (subdir ou flat) e exporta ARCH/CROSS_COMPILE/PATH.
# Uso:
#   source scripts/toolchain_env.sh              # auto-detecta
#   source scripts/toolchain_env.sh <triplet>    # força um triplet específico (ex.: aarch64-rpi4-linux-gnu)

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
XTOOLS_DIR="${REPO_ROOT}/toolchain/x-tools"

# Lista triplets no layout "x-tools/<triplet>/bin/<triplet>-gcc"
list_triplets_subdirs() {
  [[ -d "${XTOOLS_DIR}" ]] || return 0
  while IFS= read -r t; do
    [[ -x "${XTOOLS_DIR}/${t}/bin/${t}-gcc" ]] && echo "${t}"
  done < <(find "${XTOOLS_DIR}" -maxdepth 1 -mindepth 1 -type d -printf '%f\n' 2>/dev/null | sort || true)
}

# Lista triplets no layout "x-tools/bin/<triplet>-gcc"
list_triplets_flat() {
  [[ -d "${XTOOLS_DIR}/bin" ]] || return 0
  for gccbin in "${XTOOLS_DIR}/bin/"*-gcc; do
    [[ -e "${gccbin}" ]] || continue
    [[ -x "${gccbin}" ]] || continue
    basename "${gccbin}" | sed 's/-gcc$//'
  done
}

TRIPLET="${1:-}"

if [[ -z "${TRIPLET}" ]]; then
  # tenta achar AArch64 primeiro (subdir e flat)
  for t in $(list_triplets_subdirs) $(list_triplets_flat); do
    [[ "${t}" =~ ^aarch64 ]] && { TRIPLET="${t}"; break; }
  done
fi

if [[ -z "${TRIPLET}" ]]; then
  # tenta ARM32
  for t in $(list_triplets_subdirs) $(list_triplets_flat); do
    [[ "${t}" =~ ^arm ]] && { TRIPLET="${t}"; break; }
  done
fi

if [[ -z "${TRIPLET}" ]]; then
  echo "Erro: não encontrei *-gcc em ${XTOOLS_DIR}/{*/bin,bin}."
  echo "Dica: verifique com:"
  echo "  ls -1 ${XTOOLS_DIR}"
  echo "  ls -1 ${XTOOLS_DIR}/*/bin/*-gcc 2>/dev/null || ls -1 ${XTOOLS_DIR}/bin/*-gcc 2>/dev/null"
  return 1 2>/dev/null || exit 1
fi

# Decide o diretório de binários conforme o layout detectado
if [[ -x "${XTOOLS_DIR}/${TRIPLET}/bin/${TRIPLET}-gcc" ]]; then
  TOOLBIN="${XTOOLS_DIR}/${TRIPLET}/bin"
elif [[ -x "${XTOOLS_DIR}/bin/${TRIPLET}-gcc" ]]; then
  TOOLBIN="${XTOOLS_DIR}/bin"
else
  echo "Erro: encontrei triplet '${TRIPLET}', mas não achei os binários."
  return 1 2>/dev/null || exit 1
fi

# Define ARCH a partir do triplet
case "${TRIPLET}" in
  aarch64-*) export ARCH=arm64 ;;
  arm*     ) export ARCH=arm ;;
  *        ) export ARCH=arm64 ;;  # padrão
esac

export CROSS_COMPILE="${TRIPLET}-"
export PATH="${TOOLBIN}:${PATH}"

echo "ENV aplicado:"
echo "  ARCH=${ARCH}"
echo "  CROSS_COMPILE=${CROSS_COMPILE}"
echo "  PATH+=${TOOLBIN}"

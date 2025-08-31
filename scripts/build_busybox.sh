#!/bin/bash
# scripts/fetch_busybox_src.sh
# Baixa, extrai, configura (defconfig + CONFIG_PREFIX=<repo>/rootfs) e compila o BusyBox em <repo>/utils/.
# Use CROSS_COMPILE do seu ambiente (source scripts/toolchain_env.sh) ou detecta automaticamente em toolchain/x-tools.

set -euo pipefail

# ---- paths do repo ----
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
UTILS_DIR="${REPO_ROOT}/utils"
ROOTFS_DIR="${REPO_ROOT}/rootfs"
XTOOLS_DIR="${REPO_ROOT}/toolchain/x-tools"

source "${SCRIPT_DIR}/toolchain_env.sh"


# ---- versão do BusyBox (pode sobrescrever: BUSYBOX_VER=1.33.2 ./scripts/fetch_busybox_src.sh) ----
BUSYBOX_VER="${BUSYBOX_VER:-1.33.2}"
TARBALL="busybox-${BUSYBOX_VER}.tar.bz2"
URL="https://busybox.net/downloads/${TARBALL}"
SRC_DIR="${UTILS_DIR}/busybox-${BUSYBOX_VER}"

mkdir -p "${UTILS_DIR}" "${ROOTFS_DIR}"

# ---- baixar e extrair ----
if [[ ! -f "${UTILS_DIR}/${TARBALL}" ]]; then
  echo ">>> Baixando: ${URL}"
  wget -c -O "${UTILS_DIR}/${TARBALL}" "${URL}"
else
  echo ">>> Tarball já existe: ${UTILS_DIR}/${TARBALL}"
fi

if [[ ! -d "${SRC_DIR}" ]]; then
  echo ">>> Extraindo para ${UTILS_DIR}"
  tar -xf "${UTILS_DIR}/${TARBALL}" -C "${UTILS_DIR}"
else
  echo ">>> Fonte já extraída: ${SRC_DIR}"
fi

# ---- detectar CROSS_COMPILE/ARCH se não vierem do ambiente ----
pick_triplet_and_bin() {
  # layout subdir: x-tools/<triplet>/bin/<triplet>-gcc
  if [[ -d "${XTOOLS_DIR}" ]]; then
    while IFS= read -r t; do
      local g="${XTOOLS_DIR}/${t}/bin/${t}-gcc"
      [[ -x "$g" ]] && { echo "$t|${XTOOLS_DIR}/${t}/bin"; return 0; }
    done < <(find "${XTOOLS_DIR}" -maxdepth 1 -mindepth 1 -type d -printf '%f\n' 2>/dev/null | sort || true)
    # layout flat: x-tools/bin/<triplet>-gcc
    if [[ -d "${XTOOLS_DIR}/bin" ]]; then
      for g in "${XTOOLS_DIR}/bin/"*-gcc; do
        [[ -x "$g" ]] || continue
        local t; t="$(basename "$g" | sed 's/-gcc$//')"
        echo "$t|${XTOOLS_DIR}/bin"
        return 0
      done
    fi
  fi
  return 1
}

if [[ -z "${CROSS_COMPILE:-}" ]]; then
  if out="$(pick_triplet_and_bin)"; then
    TRIPLET="${out%%|*}"
    TOOLBIN="${out##*|}"
    export CROSS_COMPILE="${TOOLBIN}/${TRIPLET}-"
    echo ">>> CROSS_COMPILE detectado: ${CROSS_COMPILE}"
  else
    echo "ERRO: CROSS_COMPILE não definido e nenhuma toolchain encontrada em ${XTOOLS_DIR}."
    echo "Dica: 'source scripts/toolchain_env.sh' ou instale/aponte sua toolchain."
    exit 1
  fi
else
  echo ">>> CROSS_COMPILE do ambiente: ${CROSS_COMPILE}"
fi

# ARCH a partir do CROSS_COMPILE (se não vier do ambiente)
if [[ -z "${ARCH:-}" ]]; then
  case "${CROSS_COMPILE}" in
    *aarch64-*) export ARCH=arm64 ;;
    *arm-*)     export ARCH=arm ;;
    *)          export ARCH=arm64 ;;
  esac
fi
echo ">>> ARCH=${ARCH}"

# ---- configurar e compilar ----
cd "${SRC_DIR}"

echo ">>> defconfig"
make ARCH="${ARCH}" CROSS_COMPILE="${CROSS_COMPILE}" defconfig

# CONFIG_PREFIX -> <repo>/rootfs
echo ">>> Ajustando CONFIG_PREFIX para ${ROOTFS_DIR}"
sed -i "s%^CONFIG_PREFIX=.*$%CONFIG_PREFIX=\"${ROOTFS_DIR}\"%" .config

# (opcional, recomendado) desabilitar 'tc' para evitar erro de headers (TCA_CBQ_MAX etc.)
sed -ri 's/^CONFIG_TC=.*/# CONFIG_TC is not set/; s/^CONFIG_FEATURE_TC_.*=.*/# & is not set/' .config

echo ">>> Compilando BusyBox"
make -j"$(nproc)" ARCH="${ARCH}" CROSS_COMPILE="${CROSS_COMPILE}"

echo
echo "OK: BusyBox configurado e compilado em ${SRC_DIR}"
echo "CONFIG_PREFIX está setado para ${ROOTFS_DIR} (será usado no 'make install')."

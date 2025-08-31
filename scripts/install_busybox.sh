#!/bin/bash
# scripts/install_busybox.sh
# Instala o BusyBox em <repo>/rootfs usando make -j$(nproc) e executa:
#  - 6.3: cópia das libs do SYSROOT (ld-linux-…, libm, libresolv, libc)
#  - 6.4: criação dos device nodes /dev/null e /dev/console

set -euo pipefail

# --- Paths do repo ---
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"
UTILS_DIR="${REPO_ROOT}/utils"
ROOTFS_DIR="${REPO_ROOT}/rootfs"
XTOOLS_DIR="${REPO_ROOT}/toolchain/x-tools"

# --- Versão/pasta do BusyBox ---
BUSYBOX_VER="${BUSYBOX_VER:-1.33.2}"
SRC_DIR="${UTILS_DIR}/busybox-${BUSYBOX_VER}"

# Se a pasta padrão não existir, tenta autodetectar única pasta utils/busybox-*
if [[ ! -d "${SRC_DIR}" ]]; then
  candidatas=(${UTILS_DIR}/busybox-*/)
  if [[ ${#candidatas[@]} -eq 1 ]]; then
    SRC_DIR="${candidatas[0]%/}"
  fi
fi

[[ -d "${SRC_DIR}" ]] || { echo "ERRO: BusyBox não encontrado em ${SRC_DIR}. Rode scripts/fetch_busybox_src.sh antes."; exit 1; }

# --- Detectar CROSS_COMPILE absoluto a partir de x-tools (se não vier do ambiente) ---
pick_triplet_and_bin() {
  if [[ -d "${XTOOLS_DIR}" ]]; then
    while IFS= read -r t; do
      local g="${XTOOLS_DIR}/${t}/bin/${t}-gcc"
      [[ -x "$g" ]] && { echo "$t|${XTOOLS_DIR}/${t}/bin"; return 0; }
    done < <(find "${XTOOLS_DIR}" -maxdepth 1 -mindepth 1 -type d -printf '%f\n' 2>/dev/null | sort || true)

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
  else
    echo "ERRO: CROSS_COMPILE não definido e nenhuma toolchain encontrada em ${XTOOLS_DIR}."
    echo "Dica: 'source scripts/toolchain_env.sh' ou garanta toolchain em toolchain/x-tools/."
    exit 1
  fi
fi

# ARCH (se não veio do ambiente)
if [[ -z "${ARCH:-}" ]]; then
  case "${CROSS_COMPILE}" in
    *aarch64-*) ARCH="arm64" ;;
    *arm-*)     ARCH="arm" ;;
    *)          ARCH="arm64" ;;
  esac
fi

# Valida o compilador
"${CROSS_COMPILE}gcc" -v >/dev/null 2>&1 || { echo "ERRO: ${CROSS_COMPILE}gcc não executa."; exit 1; }

# Garante que o rootfs existe
mkdir -p "${ROOTFS_DIR}"

# --- Instalação com paralelismo (SEM sudo) ---
JOBS="$(nproc)"
echo ">>> [BusyBox] install -> ${ROOTFS_DIR}  (jobs=${JOBS})"
make -C "${SRC_DIR}" -j"${JOBS}" \
  ARCH="${ARCH}" CROSS_COMPILE="${CROSS_COMPILE}" \
  CONFIG_PREFIX="${ROOTFS_DIR}" install

# Verificação rápida
if [[ ! -x "${ROOTFS_DIR}/bin/busybox" ]]; then
  echo "AVISO: busybox não apareceu em ${ROOTFS_DIR}/bin/. Verifique a saída do make."
fi

# --- 6.3: Copiar libs do SYSROOT ---
SYSROOT="$("${CROSS_COMPILE}gcc" -print-sysroot)"
if [[ -z "${SYSROOT}" ]]; then
  echo "ERRO: não foi possível obter o SYSROOT com '${CROSS_COMPILE}gcc -print-sysroot'"
  exit 1
fi
echo "SYSROOT=${SYSROOT}"

if [[ "${ARCH}" == "arm64" ]]; then
  LIBDIR="lib64"; INTERP="ld-linux-aarch64.so.1"
else
  LIBDIR="lib";   INTERP="ld-linux-armhf.so.3"
fi

sudo mkdir -p "${ROOTFS_DIR}/${LIBDIR}"
if [[ "${ARCH}" == "arm64" ]]; then
  [[ -L "${ROOTFS_DIR}/lib" ]] || ln -sfn lib64 "${ROOTFS_DIR}/lib"
fi

copy_one() {
  local name="$1"
  if [[ -f "${SYSROOT}/${LIBDIR}/${name}" ]]; then
    sudo cp -L "${SYSROOT}/${LIBDIR}/${name}" "${ROOTFS_DIR}/${LIBDIR}/"
    return 0
  fi
  local found
  found="$(find "${SYSROOT}" -type f -name "${name}" | head -n1 || true)"
  if [[ -n "${found}" ]]; then
    sudo cp -L "${found}" "${ROOTFS_DIR}/${LIBDIR}/"
    return 0
  fi
  echo "AVISO: não encontrei ${name} no SYSROOT"
  return 1
}

echo ">>> [BusyBox] Copiando runtime loader e libs para ${ROOTFS_DIR}/${LIBDIR}"
copy_one "${INTERP}"
copy_one "libm.so.6"
copy_one "libresolv.so.2"
copy_one "libc.so.6"

# --- 6.4: Device nodes essenciais ---
sudo mkdir -p "${ROOTFS_DIR}/dev"
[[ -e "${ROOTFS_DIR}/dev/null"    ]] || sudo mknod -m 666 "${ROOTFS_DIR}/dev/null" c 1 3
[[ -e "${ROOTFS_DIR}/dev/console" ]] || sudo mknod -m 600 "${ROOTFS_DIR}/dev/console" c 5 1

echo
echo "========================================"
echo "BusyBox instalado em : ${ROOTFS_DIR}/bin/busybox"
echo "Libs em              : ${ROOTFS_DIR}/${LIBDIR}"
echo "Device nodes         : ${ROOTFS_DIR}/dev (null, console)"
echo "========================================"

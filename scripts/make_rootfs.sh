#!/bin/bash
# scripts/make_rootfs.sh
# Cria a hierarquia básica do rootfs em <repo>/rootfs (padrão) ou no caminho passado como 1º argumento.

set -euo pipefail

# Descobre caminhos a partir de /scripts
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

# DESTINO padrão: <repo>/rootfs  (pode sobrescrever com 1º argumento)
TARGET="${1:-${REPO_ROOT}/rootfs}"

echo ">>> Criando rootfs em: ${TARGET}"
mkdir -p "${TARGET}"

# Diretórios básicos
mkdir -p "${TARGET}"/{bin,dev,etc,home,lib64,proc,sbin,sys,tmp,usr,var}
mkdir -p "${TARGET}"/usr/{bin,lib,sbin}
mkdir -p "${TARGET}"/var/log

# Symlink lib -> lib64 (idempotente; faz backup se 'lib' não for link)
if [[ -e "${TARGET}/lib" && ! -L "${TARGET}/lib" ]]; then
  TS=$(date +%Y%m%d-%H%M%S)
  echo ">>> Atenção: ${TARGET}/lib existe e não é symlink. Movendo para lib.backup-${TS}"
  mv "${TARGET}/lib" "${TARGET}/lib.backup-${TS}"
fi
ln -sfn lib64 "${TARGET}/lib"

# Permissões recomendadas
chmod 0755 "${TARGET}"/{bin,dev,etc,home,lib64,proc,sbin,sys,usr,var}
chmod 0755 "${TARGET}"/usr/{bin,lib,sbin}
chmod 0755 "${TARGET}/var/log"
chmod 1777 "${TARGET}/tmp"     # /tmp precisa ser sticky

# Dono root:root (requer sudo)
echo ">>> Ajustando proprietário root:root"
sudo chown -R root:root "${TARGET}"

# Device nodes essenciais (requer sudo). Criados só se não existirem.
echo ">>> Criando device nodes em ${TARGET}/dev (se faltarem)"
sudo mkdir -p "${TARGET}/dev"

create_node() { # path type major minor mode
  local path="$1" type="$2" major="$3" minor="$4" mode="$5"
  [[ -e "${path}" ]] || { sudo mknod "${path}" "${type}" "${major}" "${minor}"; sudo chmod "${mode}" "${path}"; }
}

create_node "${TARGET}/dev/console" c 5 1 600
create_node "${TARGET}/dev/null"    c 1 3 666
create_node "${TARGET}/dev/zero"    c 1 5 666
create_node "${TARGET}/dev/tty"     c 5 0 666
create_node "${TARGET}/dev/ptmx"    c 5 2 666
create_node "${TARGET}/dev/random"  c 1 8 666
create_node "${TARGET}/dev/urandom" c 1 9 666

# Resumo
echo ">>> Estrutura criada:"
if command -v tree >/dev/null 2>&1; then
  sudo tree -d -L 3 "${TARGET}" || true
else
  sudo find "${TARGET}" -maxdepth 3 -type d | sort
fi

echo ">>> Rootfs pronto em: ${TARGET}"

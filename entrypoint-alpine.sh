#!/bin/sh
set -eu

# Password root wajib dari env var yang dibuat bot per VPS.
if [ -z "${SSH_PASSWORD:-}" ]; then
  echo "SSH_PASSWORD belum diisi; container berhenti demi keamanan." >&2
  exit 1
fi

echo "root:${SSH_PASSWORD}" | chpasswd

# Host key dibuat saat container pertama jalan, bukan dibakar ke image.
ssh-keygen -A >/dev/null 2>&1 || true


# --- Boba VPS: SSH key pemilik (opsional, dari env) ---
if [ -n "${SSH_PUBLIC_KEY:-}" ]; then
  mkdir -p /root/.ssh
  printf '%s\n' "$SSH_PUBLIC_KEY" > /root/.ssh/authorized_keys
  chmod 700 /root/.ssh
  chmod 600 /root/.ssh/authorized_keys
fi

# --- Boba VPS: template siap pakai (BOBA_TEMPLATE) ---
# Runtime dipasang saat container pertama jalan. Token bot TIDAK
# diminta/disimpan template; pemilik mengisi sendiri di dalam VPS.
mkdir -p /root/kerja
( case "${BOBA_TEMPLATE:-kosong}" in
  bot-python|python)
    command -v python3 >/dev/null 2>&1 || apk add --no-cache python3 py3-pip
    ;;
  bot-node|node)
    command -v node >/dev/null 2>&1 || apk add --no-cache nodejs npm
    ;;
  web-nginx)
    command -v nginx >/dev/null 2>&1 || apk add --no-cache nginx
    mkdir -p /var/www/html
    printf '<h1>Halo dari Boba VPS</h1><p>Web server nginx jalan. Ganti halaman ini di /var/www/html/index.html</p>\n' > /var/www/html/index.html
    nginx || true
    ;;
esac ) || echo "Template gagal dipasang, SSH tetap jalan." >&2
cat > /root/kerja/README.txt <<'BOBAEOF'
Folder kerja Boba VPS.
Template dan OS tercatat di bot. Filesystem container sementara:
file bisa hilang saat container dibuat ulang, simpan yang penting di luar.
Token bot/aplikasi isi sendiri di sini, jangan dibagikan.
BOBAEOF

mkdir -p /var/run/sshd
exec /usr/sbin/sshd -D -e

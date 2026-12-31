#!/bin/sh
set -eu

# Boba VPS entrypoint. Urutan penting: password + host key + SSH key
# disiapkan, template dipasang di BACKGROUND dengan timeout, lalu
# sshd langsung naik. Pemasangan template (apt/apk/unduhan) tidak
# boleh menahan SSH; log-nya di /root/kerja/template.log.
# File pengguna tidak ditimpa tiap start: authorized_keys digabung,
# index.html dan README hanya dibuat bila belum ada.

install_template() {
  case "${BOBA_TEMPLATE:-kosong}" in
    bot-python|python)
      command -v python3 >/dev/null 2>&1 || apk add --no-cache python3 py3-pip
      ;;
    bot-node|node)
      command -v node >/dev/null 2>&1 || apk add --no-cache nodejs npm
      ;;
    web-nginx)
      command -v nginx >/dev/null 2>&1 || apk add --no-cache nginx
      mkdir -p /var/www/html
      if [ ! -f /var/www/html/index.html ]; then
        printf '<h1>Halo dari Boba VPS</h1><p>Web server nginx jalan. Ganti halaman ini di /var/www/html/index.html</p>\n' > /var/www/html/index.html
      fi
      # Server block sendiri: root bawaan nginx Alpine adalah
      # /var/lib/nginx/html, jadi root /var/www/html dinyatakan
      # eksplisit di sini. Hanya dibuat sekali.
      if [ ! -f /etc/nginx/http.d/boba-vps.conf ]; then
        mkdir -p /etc/nginx/http.d
        cat > /etc/nginx/http.d/boba-vps.conf <<'NGINXEOF'
server {
    listen 80 default_server;
    server_name _;
    root /var/www/html;
    index index.html;
    location / {
        try_files $uri $uri/ =404;
    }
}
NGINXEOF
        rm -f /etc/nginx/http.d/default.conf
      fi
      if [ -f /run/nginx.pid ] && kill -0 "$(cat /run/nginx.pid)" 2>/dev/null; then
        nginx -s reload || true
      else
        nginx -t && nginx || true
      fi
      ;;
    *)
      ;;
  esac
}

if [ "${1:-}" = "--install-template" ]; then
  install_template
  exit 0
fi

# Password root wajib dari env var yang dibuat bot per VPS.
if [ -z "${SSH_PASSWORD:-}" ]; then
  echo "SSH_PASSWORD belum diisi; container berhenti demi keamanan." >&2
  exit 1
fi

# Password pilihan pengguna bebas: cukup tidak kosong dan satu
# baris. Titik dua/spasi/pendek diterima (chpasswd memisah hanya
# titik dua pertama sesudah nama user).
if printf '%s' "$SSH_PASSWORD" | grep -q '[[:cntrl:]]'; then
  echo "SSH_PASSWORD harus satu baris; container berhenti." >&2
  exit 1
fi

# printf %s: backslash/simbol di password tidak ditafsirkan shell.
# -c SHA512 melewati pemeriksaan kualitas PAM supaya password
# lemah pilihan pengguna tetap terpasang; fallback chpasswd biasa
# bila opsi itu tidak didukung.
printf 'root:%s\n' "$SSH_PASSWORD" | chpasswd -c SHA512 2>/dev/null \
  || printf 'root:%s\n' "$SSH_PASSWORD" | chpasswd

# Zona waktu sesi SSH mengikuti env TZ (bot mengisi Asia/Jakarta):
# /etc/localtime + SetEnv untuk sesi SSH berikutnya.
if [ -n "${TZ:-}" ]; then
  case "$TZ" in
    *[!A-Za-z0-9/_+-]*|'') ;;
    *)
      if [ -f "/usr/share/zoneinfo/$TZ" ]; then
        ln -sf "/usr/share/zoneinfo/$TZ" /etc/localtime
        printf '%s\n' "$TZ" > /etc/timezone 2>/dev/null || true
        mkdir -p /etc/ssh/sshd_config.d
        printf 'SetEnv TZ=%s\n' "$TZ" > /etc/ssh/sshd_config.d/boba-tz.conf
        export TZ
      fi
      ;;
  esac
fi

# Host key dibuat saat container pertama jalan, bukan dibakar ke
# image, supaya tiap VPS punya identitas SSH sendiri. Catatan:
# container yang dibuat ulang (redeploy) mendapat host key baru.
ssh-keygen -A >/dev/null 2>&1 || true

# SSH key pemilik (opsional, dari env): DIGABUNG ke authorized_keys,
# kunci yang ditambah pengguna sendiri tidak dihapus tiap start.
mkdir -p /root/.ssh
touch /root/.ssh/authorized_keys
# Cabut key lama yang dipasang bot (ditandai file penanda) supaya
# key yang sudah diganti/dihapus di bot tidak tetap bisa login.
# Key yang ditambah pengguna sendiri tidak disentuh.
if [ -f /root/.ssh/.boba-managed-key ]; then
  OLD_KEY="$(cat /root/.ssh/.boba-managed-key)"
  if [ -n "$OLD_KEY" ] && [ "$OLD_KEY" != "${SSH_PUBLIC_KEY:-}" ]; then
    grep -vxF "$OLD_KEY" /root/.ssh/authorized_keys > /root/.ssh/authorized_keys.tmp || true
    mv /root/.ssh/authorized_keys.tmp /root/.ssh/authorized_keys
  fi
  rm -f /root/.ssh/.boba-managed-key
fi
if [ -n "${SSH_PUBLIC_KEY:-}" ]; then
  case "$SSH_PUBLIC_KEY" in
    ssh-ed25519\ *|ssh-rsa\ *|ecdsa-sha2-nistp256\ *|ecdsa-sha2-nistp384\ *|ecdsa-sha2-nistp521\ *|sk-ssh-ed25519@openssh.com\ *)
      ;;
    *)
      echo "SSH_PUBLIC_KEY tidak sah (harus public key satu baris); container berhenti." >&2
      exit 1
      ;;
  esac
  if printf '%s' "$SSH_PUBLIC_KEY" | grep -q '[[:cntrl:]]'; then
    echo "SSH_PUBLIC_KEY harus satu baris; container berhenti." >&2
    exit 1
  fi
  if ! grep -qxF "$SSH_PUBLIC_KEY" /root/.ssh/authorized_keys; then
    printf '%s\n' "$SSH_PUBLIC_KEY" >> /root/.ssh/authorized_keys
  fi
  printf '%s\n' "$SSH_PUBLIC_KEY" > /root/.ssh/.boba-managed-key
  chmod 600 /root/.ssh/.boba-managed-key
fi
chmod 700 /root/.ssh
chmod 600 /root/.ssh/authorized_keys

mkdir -p /root/kerja
if [ ! -f /root/kerja/README.txt ]; then
  cat > /root/kerja/README.txt <<'BOBAEOF'
Folder kerja Boba VPS.
Template dan OS tercatat di bot. Filesystem container sementara:
file bisa hilang saat container dibuat ulang, simpan yang penting di luar.
Token bot/aplikasi isi sendiri di sini, jangan dibagikan.
Log pemasangan template: /root/kerja/template.log
BOBAEOF
fi

# Template di background dengan timeout 15 menit; sshd naik dulu.
if [ "${BOBA_TEMPLATE:-kosong}" != "kosong" ]; then
  SELF="$(readlink -f "$0" 2>/dev/null || printf '%s' "$0")"
  (
    if command -v timeout >/dev/null 2>&1; then
      timeout 900 "$SELF" --install-template
    else
      "$SELF" --install-template
    fi
  ) >> /root/kerja/template.log 2>&1 &
fi

# Supervisi dasar template web: nginx yang mati dihidupkan lagi.
if [ "${BOBA_TEMPLATE:-kosong}" = "web-nginx" ]; then
  (
    while true; do
      sleep 30
      if [ -f /run/nginx.pid ] && kill -0 "$(cat /run/nginx.pid)" 2>/dev/null; then
        :
      elif command -v nginx >/dev/null 2>&1; then
        nginx -t >/dev/null 2>&1 && nginx >/dev/null 2>&1 || true
        printf '%s nginx dihidupkan ulang oleh supervisi\n' "$(date '+%Y-%m-%d %H:%M:%S')" >> /root/kerja/template.log 2>/dev/null || true
      fi
    done
  ) &
fi

mkdir -p /var/run/sshd
exec /usr/sbin/sshd -D -e

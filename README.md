# Image Boba VPS

Dockerfile per OS (file terpisah, bukan build ARG, supaya pasti):

- `Dockerfile.ubuntu2404` — Ubuntu 24.04 LTS (rekomendasi)
- `Dockerfile.ubuntu2204` — Ubuntu 22.04 LTS (Jammy)
- `Dockerfile.debian12` — Debian 12
- `Dockerfile.alpine` — Alpine (ringan, entrypoint-alpine.sh)
- `Dockerfile` — salinan Ubuntu 24.04 untuk kompatibilitas.

Entrypoint: password root dari env `SSH_PASSWORD` (wajib), host
key dibuat per container (berubah bila container dibuat ulang),
SSH public key opsional dari env `SSH_PUBLIC_KEY` digabung ke
authorized_keys, zona waktu sesi SSH dari env `TZ`. Template dari
env `BOBA_TEMPLATE` menyiapkan runtime (Python/Node 22 LTS/nginx
dengan server block sendiri root `/var/www/html`) di background
dengan timeout 15 menit sesudah sshd naik; log di
`/root/kerja/template.log`. File pengguna (authorized_keys,
index.html, README) tidak ditimpa tiap start.
Token bot tidak diminta/disimpan image.

Repo ini dipakai bot Boba VPS lewat image publik GHCR
`ghcr.io/bobapanas2/boba-vps-image:<os>` (tag ubuntu2404,
ubuntu2204, debian12, alpine), dibangun GitHub Actions
`.github/workflows/build-push.yml`. Railway menarik image itu
langsung; akun pengguna bot tidak perlu menghubungkan GitHub.

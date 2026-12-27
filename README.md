# Image Boba VPS

Dockerfile per OS (file terpisah, bukan build ARG, supaya pasti):

- `Dockerfile.ubuntu2404` — Ubuntu 24.04 LTS (rekomendasi)
- `Dockerfile.ubuntu2204` — Ubuntu 22.04 LTS (Jammy)
- `Dockerfile.debian12` — Debian 12
- `Dockerfile.alpine` — Alpine (ringan, entrypoint-alpine.sh)
- `Dockerfile` — salinan Ubuntu 24.04 untuk kompatibilitas.

Entrypoint: password root dari env `SSH_PASSWORD` (wajib), host
key dibuat per container, SSH public key opsional dari env
`SSH_PUBLIC_KEY`, template dari env `BOBA_TEMPLATE` menyiapkan
runtime (Python/Node/nginx) + folder `/root/kerja` + README.
Token bot tidak diminta/disimpan image.

Repo ini dipakai bot Boba VPS: Railway membangun Dockerfile
per OS dari repo ini saat membuat VPS.

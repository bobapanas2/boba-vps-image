# Image Ubuntu + SSH milik sendiri untuk Boba VPS.
# Taruh folder ini sebagai repo GitHub Marhan (Dockerfile di root repo),
# lalu Railway membangunnya dari repo itu. Pin digest base image saat
# repo dibuat, supaya build bisa direproduksi.
FROM ubuntu:24.04

ENV DEBIAN_FRONTEND=noninteractive

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      openssh-server ca-certificates curl wget git nano htop \
      iproute2 iputils-ping dnsutils unzip zip tmux tzdata \
 && rm -rf /var/lib/apt/lists/* \
 && mkdir -p /var/run/sshd /root/.ssh \
 && chmod 700 /root/.ssh \
 && rm -f /etc/ssh/ssh_host_*_key /etc/ssh/ssh_host_*_key.pub

# Konfigurasi SSH: login root pakai password yang dibuat bot per VPS.
# Password TIDAK ada di image; diisi lewat env var SSH_PASSWORD saat
# container start (lihat entrypoint.sh).
RUN printf '%s\n' \
      'Port 22' \
      'PermitRootLogin yes' \
      'PasswordAuthentication yes' \
      'PubkeyAuthentication yes' \
      'ChallengeResponseAuthentication no' \
      'MaxAuthTries 3' \
      'LoginGraceTime 30' \
      'ClientAliveInterval 60' \
      'ClientAliveCountMax 3' \
      'X11Forwarding no' \
      'AllowTcpForwarding yes' \
      'AllowAgentForwarding no' \
      'PermitTunnel no' \
      'GatewayPorts no' \
      'MaxStartups 3:10:10' \
      'MaxSessions 5' \
      > /etc/ssh/sshd_config.d/boba.conf

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

EXPOSE 22
ENTRYPOINT ["/entrypoint.sh"]

LABEL org.opencontainers.image.source="https://github.com/bobapanas2/boba-vps-image"

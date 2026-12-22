#!/usr/bin/env bash
# PC2 é também o PC de jogo. Antes de reiniciar no Windows: ./scripts/pc2-modo.sh jogo
# Depois de voltar para o Rocky:                         ./scripts/pc2-modo.sh lab
# "jogo": o Ceph não redistribui dados (noout) e o CloudStack tira as VMs do PC2.
set -euo pipefail
PC1=${PC1:-patrick@pc1-mgmt.homelab.lan}
HOST=${HOST:-pc2-kvm.homelab.lan}
case "${1:-}" in
  jogo)
    ssh "$PC1" "sudo ceph osd set noout"
    ssh "$PC1" "id=\$(sudo cmk list hosts name=$HOST type=Routing | jq -r '.host[0].id'); sudo cmk prepare hostformaintenance id=\$id >/dev/null"
    echo "Pode reiniciar o PC2 no Windows quando as VMs saírem dele (painel do CloudStack)."
    ;;
  lab)
    ssh "$PC1" "id=\$(sudo cmk list hosts name=$HOST type=Routing | jq -r '.host[0].id'); sudo cmk cancel hostmaintenance id=\$id >/dev/null"
    ssh "$PC1" "sudo ceph osd unset noout"
    echo "PC2 de volta ao lab. O Ceph copia o que mudou enquanto ele estava fora."
    ;;
  *) echo "uso: $0 jogo|lab"; exit 1 ;;
esac

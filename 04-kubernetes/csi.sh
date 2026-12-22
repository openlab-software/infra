#!/usr/bin/env bash
# Liga o Kubernetes aos discos do Ceph: CSI do CloudStack + StorageClass "ceph-hdd" (padrão).
# Roda no PC de trabalho depois do terraform apply (make k8s chama sozinho). Precisa de kubectl.
# Caminho de um pedido de disco: PVC -> StorageClass ceph-hdd -> CSI -> CloudStack (oferta ceph-hdd)
#   -> volume no pool RBD do Ceph -> aparece ligado no worker que pediu.
set -euo pipefail
cd "$(dirname "$0")"

PC1=${PC1:-patrick@pc1-mgmt.homelab.lan}
CSI_VERSION=${CSI_VERSION:-latest}   # ou uma tag, ex.: v3.0.0
if [ "$CSI_VERSION" = latest ]; then
  CSI_URL=https://github.com/cloudstack/cloudstack-csi-driver/releases/latest/download/manifest.yaml
else
  CSI_URL=https://github.com/cloudstack/cloudstack-csi-driver/releases/download/$CSI_VERSION/manifest.yaml
fi
SNAP=https://raw.githubusercontent.com/kubernetes-csi/external-snapshotter/v8.3.0/client/config/crd

tfvar() { sed -n "s/^$1 *= *\"\(.*\)\".*/\1/p" terraform.tfvars; }
API_KEY=$(tfvar api_key); SECRET_KEY=$(tfvar secret_key)
MGMT_IP=$(terraform output -raw management_ip)
CLUSTER_ID=$(terraform output -raw cluster_id)
pc1cmk() { ssh "$PC1" sudo cmk "$@"; }

# 1. Oferta de disco ceph-hdd no CloudStack (a zona já cria; aqui só garante)
OFFER_ID=$(pc1cmk list diskofferings name=ceph-hdd | jq -r '.diskoffering[0].id // empty')
if [ -z "$OFFER_ID" ]; then
  OFFER_ID=$(pc1cmk create diskoffering name=ceph-hdd 'displaytext="Disco no Ceph (HDs do PC1 e PC2)"' \
    customized=true storagetype=shared provisioningtype=thin | jq -r '.diskoffering.id')
fi
echo "oferta ceph-hdd: $OFFER_ID"

# 2. kubeconfig do cluster criado pelo CKS
mkdir -p ~/.kube
pc1cmk get kubernetesclusterconfig id="$CLUSTER_ID" | jq -r '.clusterconfig.configdata' > ~/.kube/homelab
chmod 600 ~/.kube/homelab
export KUBECONFIG=~/.kube/homelab
kubectl get nodes

# 3. Credenciais que o CSI usa para pedir discos ao CloudStack
kubectl -n kube-system create secret generic cloudstack-secret --dry-run=client -o yaml \
  --from-literal=cloud-config="$(printf '[Global]\napi-url = http://%s:8080/client/api\napi-key = %s\nsecret-key = %s\n' \
    "$MGMT_IP" "$API_KEY" "$SECRET_KEY")" | kubectl apply -f -

# 4. CSI (controller + daemonset nos nós) e CRDs de snapshot
for crd in volumesnapshotclasses volumesnapshots volumesnapshotcontents; do
  kubectl apply -f "$SNAP/snapshot.storage.k8s.io_${crd}.yaml"
done
kubectl apply -f "$CSI_URL"

# 5. StorageClass ceph-hdd, padrão do cluster
sed "s/DISK_OFFERING_ID/$OFFER_ID/" storageclass-ceph-hdd.yaml | kubectl apply -f -
kubectl get storageclass
echo "Teste: kubectl apply -f exemplos/pvc-teste.yaml && kubectl get pvc -w"

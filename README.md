# homelab-iac

Infraestrutura como código do homelab: 3 PCs, MikroTik hEX, switch TL-SG108E,
Apache CloudStack 4.22 (LTS) com KVM e um cluster Kubernetes criado pelo CKS.
Quem tiver o mesmo hardware troca os MACs, define as senhas e roda `make`.

```
Kubernetes (CKS: 1 control plane + 3 workers)   04-kubernetes/   Terraform
CloudStack (zona, redes, pod, cluster, storage)  roles/cloudstack_zone   Ansible + CloudMonkey
PCs (Ubuntu, MySQL, NFS, Mgmt Server, KVM)       roles/, playbooks/site.yml   Ansible
Ubuntu Server 24.04 sem intervenção              00-ubuntu/   autoinstall
Rede (hEX + switch)                              01-network/   RouterOS script + backup
```

## Hardware

| Máquina | Papel | IP gerência | IP storage |
| --- | --- | --- | --- |
| MikroTik hEX RB750Gr3 | Gateway, NAT, VLANs 10 e 30 | 10.10.10.1 | – |
| TP-Link TL-SG108E | Switch 802.1Q | 10.10.10.2 | – |
| PC1 (LGA1156 + Intel 82574L) | Management Server, MySQL, NFS | 10.10.10.11 | 10.10.20.11 |
| PC2 (Oracyn X99 Vortex Plus) | Host KVM | 10.10.10.12 | 10.10.20.12 |
| PC3 (X79 Server V1.2 Dual) | Host KVM | 10.10.10.13 | 10.10.20.13 |

VLANs: 10 gerência, 20 storage (sem gateway), 30 pública, 100–120 guest.
Plano de IPs completo (faixas do CloudStack, DHCP, MetalLB, pods e services):
[docs/plano-ips.md](docs/plano-ips.md).
Cabeamento porta a porta: [01-network/switch/README.md](01-network/switch/README.md).

## O que você precisa editar

1. `inventory/host_vars/pc*.yml`: os MACs das placas de rede (o resto já bate com o hardware).
2. Senhas: `cp secrets.example.yml inventory/group_vars/all/secrets.yml`, preencha e rode
   `ansible-vault encrypt inventory/group_vars/all/secrets.yml`.
3. `04-kubernetes/terraform.tfvars` a partir do `.example` (as chaves saem no passo 6).

Todo o resto (IPs, VLANs, faixas da zona, versões) está em
`inventory/group_vars/all/network.yml`.

## Passo a passo

Num notebook Linux ou macOS com `make`, `ssh` e Python:

| Passo | Comando | O que acontece | Manual? |
| --- | --- | --- | --- |
| 0 | `make deps` | Instala Ansible e coleções | não |
| 1 | `make network` | Reseta o hEX e aplica `hex.rsc` | ligar o notebook no hEX |
| 2 | restaurar `tl-sg108e.cfg` no switch | VLANs e IP do switch | sim, pela web (switch não tem API) |
| 3 | `make usb` | Gera `build/<pc>/autoinstall.yaml` | não |
| 4 | instalar os PCs | Ubuntu instala sozinho | gravar pendrive e dar boot |
| 5 | `make hosts` | Rede/bridges, MySQL, NFS, Management Server, KVM | não |
| 6 | `make zone` | Zona, redes, pod, cluster, hosts, storage, CKS ligado | não |
| 7 | `make api-keys` e `make k8s` | Cluster Kubernetes de 4 nós | colar as chaves no tfvars |

### Passo 4: pendrive do Ubuntu

Grave a ISO do Ubuntu Server 24.04 LTS num pendrive (balenaEtcher ou `dd`).
Copie `build/<pc>/autoinstall.yaml` para a raiz do pendrive. Um pendrive por
PC, ou troque o arquivo entre as instalações. O instalador encontra o arquivo,
pede uma confirmação ("Continue with autoinstall?") e instala sem mais perguntas.

Antes do boot, na BIOS: VT-x e VT-d ligados no PC2 e no PC3.

## Peças que não são 100% automáticas

- **Switch TL-SG108E**: só tem interface web. A config vai versionada como backup (`.cfg`) e é restaurada em um clique.
  Trocar por um MikroTik CRS310-8G+2S+IN deixaria até isso como código.
- **Boot pelo pendrive**: apertar F11/F12 em cada PC.
- **ISO do Kubernetes**: a versão do CKS é escolhida no `terraform.tfvars`.

## Validar sem tocar em nada

`make check` valida a sintaxe dos playbooks e do Terraform.

## Versões

CloudStack 4.22 LTS (`cloudstack_version` em `network.yml`), Ubuntu 24.04 LTS,
RouterOS 7, Terraform provider `cloudstack/cloudstack` ~> 0.6, Kubernetes ≥ 1.33 via CKS.

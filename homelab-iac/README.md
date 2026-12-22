# homelab-iac

Infraestrutura como código do homelab: 3 PCs com Rocky Linux 9, o PC1 como
roteador e DNS do lab, Ceph para os discos das VMs, Apache CloudStack 4.22
(LTS) com KVM e um cluster Kubernetes criado pelo CKS.
Quem tiver o mesmo hardware troca os MACs e os ids dos discos, define as senhas e roda `make`.

```
Kubernetes (CKS: 1 control plane + 3 workers)     04-kubernetes/            Terraform
CloudStack (zona, redes, hosts, storage)           roles/cloudstack_zone     Ansible + CloudMonkey
Management Server, banco, KVM                      roles/, playbooks/site.yml  Ansible
Ceph (discos no PC1 e PC2, 2 cópias)               roles/ceph                Ansible + cephadm
Rede (PC1 roteador, NAT, firewall) e DNS           roles/router, roles/dns   Ansible + nftables + dnsmasq
Rocky Linux 9 sem intervenção                      00-rocky/                 Kickstart
```

## Hardware e papéis

| PC | Hardware | Papel | Gerência | Discos |
| --- | --- | --- | --- | --- |
| PC1 | Core i3-3250, 8 GB DDR3, SSD 120 GB + HDs 2 TB, 1 TB, 500 GB | Roteador, DNS, Management Server, MySQL, Ceph (3 OSDs), NFS do secundário | 10.10.10.11 | 10.10.20.11 |
| PC2 | Oracyn X99, Xeon E5-2680 v4, 16 GB, NVMe 256 GB (com Windows) + 3 HDs 500 GB | Host KVM, Ceph (3 OSDs), PC de jogo | 10.10.10.12 | 10.10.20.12 |
| PC3 | X79 Dual, 2x Xeon E5 v2, 32 GB, SSD 120 GB | Host KVM, monitor do Ceph | 10.10.10.13 | 10.10.20.13 |

Rocky Linux **9**, não 10: o 10 exige CPU x86-64-v3 (AVX2), que o i3-3250 e os
Xeon E5 v2 não têm.

Rede e cabos: [01-network/README.md](01-network/README.md).
Plano de IPs: [docs/plano-ips.md](docs/plano-ips.md).

## Discos e Ceph

- Cada dado fica 2 vezes: 1 cópia no PC1 e 1 no PC2 (`size 2`, falha por host).
  Espaço útil: ~1,5 TB, limitado pelos 3 HDs de 500 GB do PC2. O HD de 2 TB do
  PC1 só tem par até 1,5 TB.
- Monitores nos 3 PCs: com um PC fora, os outros dois mantêm o Ceph de pé.
- `min_size 1`: com o PC2 no Windows, o Ceph continua gravando só no PC1.
  Use `make jogo` antes de reiniciar no Windows e `make lab` na volta.
- Storage primário do CloudStack: pool RBD `cloudstack`. Secundário (templates e
  ISOs): CephFS `secundario` montado no PC1 e exportado por NFS.
- O PC1 tem só 8 GB: cada OSD dele fica limitado a 1 GiB de RAM
  (`ceph_osd_memory_target` em `host_vars/pc1.yml`).

## O que você precisa editar

1. `inventory/host_vars/pc*.yml`:
   - `nics`: os MACs de cada porta (`ip link` no instalador do Rocky ou na BIOS).
   - `os_disk` e `ceph_osd_devices`: ids estáveis de `/dev/disk/by-id/`
     (`ls -l /dev/disk/by-id/` num pendrive de Rocky ao vivo).
2. `inventory/group_vars/all/network.yml`: os IPs reservados na rede da casa (`home:`).
3. Senhas: `cp secrets.example.yml inventory/group_vars/all/secrets.yml`, preencha e rode
   `ansible-vault encrypt inventory/group_vars/all/secrets.yml`.
4. `04-kubernetes/terraform.tfvars` a partir do `.example` (as chaves saem no passo 8).

## Passo a passo

Num notebook Linux ou macOS com `make`, `ssh` e Python, na rede da casa:

| Passo | Comando | O que acontece | Manual? |
| --- | --- | --- | --- |
| 0 | `make deps` | Instala Ansible e coleções | não |
| 1 | reservas no roteador da casa e rota no PC de trabalho | ver `01-network/README.md` | sim, uma vez |
| 2 | `make usb` | Gera `build/<pc>/ks.cfg` | não |
| 3 | instalar o PC1 | Rocky instala sozinho | pendrive e boot |
| 4 | `make pc1` | PC1 vira roteador e DNS; Ceph, banco e Management Server sobem nele | não |
| 5 | instalar PC2 e PC3 | Rocky instala sozinho, com internet pelo PC1 | pendrive e boot |
| 6 | `make hosts` | Rede dos hosts, Ceph completo, KVM | não |
| 7 | `make zone` | Zona, redes, hosts, Ceph como storage, CKS ligado | não |
| 8 | `make api-keys` e `make k8s` | Cluster Kubernetes de 4 nós, CSI e StorageClass `ceph-hdd` | colar as chaves no tfvars; ter `kubectl` |

O PC1 vem antes porque PC2 e PC3 só têm internet através dele.
Tudo é idempotente: rodar de novo não refaz o que já está pronto.

### Passos 3 e 4: pendrive do Rocky com Kickstart

1. Grave a ISO do **Rocky Linux 9** (DVD ou boot) num pendrive.
2. Formate um segundo pendrive (ou uma partição) com o rótulo **OEMDRV** e
   copie `build/<pc>/ks.cfg` para a raiz dele.
3. Ligue os dois pendrives e dê boot pelo do Rocky. O instalador acha o `ks.cfg`
   no volume OEMDRV sozinho e instala sem perguntas.

Antes do boot, na BIOS: VT-x e VT-d ligados no PC2 e no PC3.

**O que o Kickstart nunca apaga:**
- O instalador só enxerga o disco de `os_disk` (`ignoredisk --only-use`). Os HDs ficam
  invisíveis durante a instalação.
- No PC2 (`dual_boot: true`) não há `clearpart`: o Rocky usa só o espaço livre do
  NVMe. Antes, no Windows, encolha a partição em Gerenciamento de Disco e deixe
  ~120 GB livres. Para entrar no Windows, use o menu de boot da placa (F11).
- Os HDs só viram OSD do Ceph se estiverem vazios (sem partições). Disco com
  dados é pulado com aviso. Para usar um disco antigo, apague-o você mesmo
  (`ceph orch device zap <host> <disco> --force`) e rode `make ceph`.

### Passo 8: discos para o Kubernetes (StorageClass `ceph-hdd`)

Depois do Terraform, o `make k8s` roda `04-kubernetes/csi.sh`, que:
1. garante no CloudStack a oferta de disco `ceph-hdd` (tamanho livre, storage
   compartilhado, ou seja, o pool RBD do Ceph);
2. baixa o kubeconfig do cluster para `~/.kube/homelab`;
3. instala o CSI do CloudStack com as chaves de API do `terraform.tfvars`;
4. cria a StorageClass `ceph-hdd` como padrão.

Um PVC sem `storageClassName` vira um volume no Ceph, ligado ao worker do pod.
Teste: `kubectl apply -f 04-kubernetes/exemplos/pvc-teste.yaml`.
Por padrão instala a versão mais nova do CSI; para fixar: `CSI_VERSION=v3.0.0 make csi`.

## Dia a dia

| Comando | Quando |
| --- | --- |
| `make dns` | Depois de mudar `dns_records` |
| `make ceph` | Depois de trocar ou adicionar um HD |
| `make jogo` / `make lab` | Antes de ir para o Windows no PC2 / depois de voltar |

No GitHub, este projeto é a pasta `homelab-iac/` da branch `cloudstack` de
[openlab-software/infra](https://github.com/openlab-software/infra/tree/cloudstack/homelab-iac).

DNS pelo Git: preencha `dns_git_repo_url` no `network.yml`, envie a mudança
para o GitHub e rode `make dns`. O PC1 passa a baixar o repositório a cada
5 minutos (`ansible-pull`) e aplicar só a parte do DNS.

## Peças que não são 100% automáticas

- **Rede da casa**: reserva de IP no roteador da casa e rota no PC de trabalho.
- **Boot pelo pendrive**: apertar F11/F12 em cada PC.
- **Windows do PC2**: encolher a partição antes de instalar o Rocky.
- **ISO do Kubernetes**: a versão do CKS é escolhida no `terraform.tfvars`.

## Validar sem tocar em nada

`make check` valida a sintaxe dos playbooks e do Terraform.

## Versões

Rocky Linux 9, CloudStack 4.22 LTS (repositório EL9), Ceph Squid (19.x) via
cephadm, MySQL 8 do AppStream, Terraform provider `cloudstack/cloudstack` ~> 0.6,
Kubernetes ≥ 1.33 via CKS, CSI do CloudStack (cloudstack/cloudstack-csi-driver).

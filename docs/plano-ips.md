# Plano de IPs do homelab

Regra geral: uma faixa `10.10.X.0/24` por rede, onde o X lembra a função
(10 gerência, 20 discos, 30 internet das VMs). Fica longe de `192.168.0.x` e
`192.168.1.x`, que costumam bater com o roteador de casa.

As três redes andam sem VLAN nos mesmos cabos azuis (PC1 ↔ PC2 e PC1 ↔ PC3),
separadas só pela faixa de IP. O PC1 é o roteador: tem os gateways e faz NAT
para a internet da casa. Desenho e cabos: [01-network/README.md](../01-network/README.md).

Os valores usados pela automação estão em
[`inventory/group_vars/all/network.yml`](../inventory/group_vars/all/network.yml).
Este arquivo explica o plano; se os dois divergirem, o `network.yml` é que vale.

## Gerência: `10.10.10.0/24`

Rede onde você acessa os PCs e o CloudStack.

| Endereço | Uso |
| --- | --- |
| .1 | PC1 como roteador (gateway do lab) |
| .10 | Endereço flutuante do CloudStack (só se houver 2 Management Servers) |
| .11 | PC1 (Management Server, banco, DNS, Ceph) |
| .12 | PC2 (host KVM, Ceph) |
| .13 | PC3 (host KVM, monitor do Ceph) |
| .14 a .19 | Livres para máquinas futuras |
| .100 a .150 | CloudStack: IPs de gerência das VMs de sistema (faixa do pod) |
| .200 a .250 | Reservado (o lab não tem DHCP: tudo é IP fixo) |

## Discos: `10.10.20.0/24`

Tráfego do Ceph e do NFS do storage secundário. Sem gateway: o firewall do PC1
não deixa essa rede sair do lab.

| Endereço | Uso |
| --- | --- |
| .11, .12, .13 | PC1, PC2, PC3 (mesmo final da gerência); monitores do Ceph |
| .100 a .150 | CloudStack: storage network das VMs de sistema |

## Internet das VMs: `10.10.30.0/24`

Os "IPs públicos" do CloudStack, com NAT no PC1 para a internet da casa.

| Endereço | Uso |
| --- | --- |
| .1 | PC1 como roteador |
| .100 a .199 | CloudStack: roteadores virtuais e IPs de serviço (public range da zona) |
| .200 a .220 | Reservado para LoadBalancers do Kubernetes (MetalLB ou similar) |

Nenhuma dessas faixas se sobrepõe: o CloudStack nunca entrega um IP da faixa do
MetalLB.

## Redes das VMs: VLANs 100 a 120

Passam só pelo cabo laranja entre PC2 e PC3 (`cloudbr1`), com tag.
Cada rede isolada de projeto recebe uma faixa privada própria, como
`10.1.1.0/24`, `10.1.2.0/24`. O CloudStack escolhe a VLAN e faz o roteamento
pelo roteador virtual; não há nada para configurar à mão.

## Rede da casa

| Máquina | IP |
| --- | --- |
| PC1 | IP reservado no roteador da casa (`home.pc1_ip`) |
| PC de trabalho | IP reservado no roteador da casa (`home.workstation_ip`), único liberado no firewall do PC1 |

## Nomes (DNS no PC1)

`<pc>.homelab.lan` aponta para a gerência e `<pc>-discos.homelab.lan` para a
rede dos discos. Extras: `cloudstack.homelab.lan` e `ceph.homelab.lan`.
Para criar um nome, edite `dns_records` no `network.yml` e rode `make dns`.

## Dentro do Kubernetes

| Rede | Faixa |
| --- | --- |
| Pods | `172.16.0.0/16` |
| Services | `172.17.0.0/16` |

Escolhidas para não colidir com nada acima.

Atenção: o CKS (CloudStack Kubernetes Service) não tem parâmetro para escolher
essas faixas na API `createKubernetesCluster` nem no recurso Terraform
`cloudstack_kubernetes_cluster`. Com o CKS, o cluster sai com as faixas padrão
do instalador dele. Os valores acima ficam registrados em `network.yml`
(`k8s.pod_cidr` e `k8s.service_cidr`) para quando o cluster for criado de outro
jeito (kubeadm, ou uma configuração de CNI própria do CKS).

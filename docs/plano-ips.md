# Plano de IPs do homelab

Regra geral: uma faixa `10.10.X.0/24` por rede, onde o X lembra a função
(10 gerência, 20 discos, 30 internet das VMs). Fica longe de `192.168.0.x` e
`192.168.1.x`, que costumam bater com o roteador de casa.

Os valores usados pela automação estão em
[`inventory/group_vars/all/network.yml`](../inventory/group_vars/all/network.yml).
Este arquivo explica o plano; se os dois divergirem, o `network.yml` é que vale.

## Gerência: VLAN 10, `10.10.10.0/24`

Rede onde você acessa os PCs, o switch e o CloudStack.

| Endereço | Uso |
| --- | --- |
| .1 | Roteador MikroTik hEX (gateway e DNS) |
| .2 | Switch TL-SG108E |
| .10 | Endereço flutuante do CloudStack (só se houver 2 Management Servers) |
| .11 | PC1 (Management Server, MySQL, NFS) |
| .12 | PC2 (host KVM) |
| .13 | PC3 (host KVM) |
| .14 a .19 | Livres para máquinas futuras |
| .100 a .150 | CloudStack: IPs de gerência das VMs de sistema (faixa do pod) |
| .200 a .250 | DHCP do hEX para o notebook/admin |

## Discos: VLAN 20, `10.10.20.0/24`

Só tráfego de storage (NFS), sem gateway e sem saída para a internet.

| Endereço | Uso |
| --- | --- |
| .11, .12, .13 | PC1, PC2, PC3 (mesmo final da gerência) |
| .100 a .150 | CloudStack: storage network das VMs de sistema |

## Internet das VMs: VLAN 30, `10.10.30.0/24`

Os "IPs públicos" do CloudStack, com NAT no hEX para a internet de casa.

| Endereço | Uso |
| --- | --- |
| .1 | Roteador hEX |
| .100 a .199 | CloudStack: roteadores virtuais e IPs de serviço (public range da zona) |
| .200 a .220 | Reservado para LoadBalancers do Kubernetes (MetalLB ou similar) |

Nenhuma dessas faixas se sobrepõe: o CloudStack nunca entrega um IP da faixa do
MetalLB, e o DHCP do hEX nunca entrega um IP de máquina fixa.

## Redes das VMs: VLANs 100 a 120

O TL-SG108E aceita no máximo 32 VLANs, por isso a faixa é 100–120 (21 redes).
Cada rede isolada de projeto recebe uma faixa privada própria, como
`10.1.1.0/24`, `10.1.2.0/24`. O CloudStack escolhe a VLAN e faz o roteamento
pelo roteador virtual; não há nada para configurar à mão.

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

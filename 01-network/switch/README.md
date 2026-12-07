# TP-Link TL-SG108E

O TL-SG108E é um switch "Easy Smart": só tem interface web, sem SSH nem API.
Por isso ele é a única peça que não é configurada por comando. O caminho
versionado é o backup de configuração do próprio switch.

## Primeira vez (manual, ~5 minutos)

1. Ligue o notebook direto no switch, IP fixo 192.168.0.10/24, abra http://192.168.0.1 (admin/admin).
2. System > IP Setting: IP 10.10.10.2, máscara 255.255.255.0, gateway 10.10.10.1.
3. VLAN > 802.1Q VLAN: Enable, e crie as VLANs conforme a tabela.
4. VLAN > 802.1Q PVID Setting: PVID por porta conforme a tabela.
5. System Tools > Backup and Restore > Backup. Salve como `tl-sg108e.cfg` nesta pasta e faça commit.

| Porta | Liga em | VLAN 10 | VLAN 20 | VLAN 30 | VLANs 100–120 | PVID |
| --- | --- | --- | --- | --- | --- | --- |
| P1 | hEX ether2 (trunk) | T | – | T | – | 1 |
| P2 | PC1 mgmt | U | – | – | – | 10 |
| P3 | PC1 storage | – | U | – | – | 20 |
| P4 | PC2 nic0 (cloudbr0) | U | T | – | – | 10 |
| P5 | PC2 nic1 (cloudbr1) | – | – | T | T | 1 |
| P6 | PC3 nic0 (cloudbr0) | U | T | – | – | 10 |
| P7 | PC3 nic1 (cloudbr1) | – | – | T | T | 1 |
| P8 | livre | – | – | – | – | 1 |

T = tagged, U = untagged.

## Quem replicar o homelab

System Tools > Backup and Restore > Restore, escolha `tl-sg108e.cfg`. O switch
reinicia já com todas as VLANs e o IP 10.10.10.2.

Para tirar até esse passo manual, troque o switch por um gerenciável com CLI
(ex.: MikroTik CRS310-8G+2S+IN, que ainda tem 2.5 GbE para o PC2) e configure
por script como o hEX.

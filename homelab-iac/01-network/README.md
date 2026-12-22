# Rede física do lab

Desenho completo: `topologia/topologia-rede.png` nos arquivos do projeto.
Sem roteador nem switch gerenciável: o **PC1 é o roteador do lab** (configurado
pelo Ansible em `roles/router`), ligado por cabos diretos aos outros dois PCs.

```
 internet ── roteador da casa ── switch comum (100 Mb/s) ──┬── PC1 (porta onboard)
                                                           └── PC de trabalho
 PC1 (placa de 2 portas) ── cabo azul ── PC2 (onboard 1)
                         └─ cabo azul ── PC3 (onboard)
 PC2 (onboard 2) ── cabo laranja ── PC3 (placa)        só as redes das VMs
```

| Cabo | De | Para | Leva |
| --- | --- | --- | --- |
| Cinza | Switch da casa | PC1, porta onboard | Internet da casa |
| Azul | PC1, placa porta 1 | PC2, onboard 1 | Gerência, discos, internet das VMs |
| Azul | PC1, placa porta 2 | PC3, onboard | Gerência, discos, internet das VMs |
| Laranja | PC2, onboard 2 | PC3, placa | Redes das VMs (VLANs 100–120) |
| Roxo | Switch da casa | PC de trabalho | Rede da casa |

Os MACs de cada porta vão em `inventory/host_vars/pc*.yml`: o Ansible acha a
placa pelo MAC, então não importa o nome `enpXsY` que o Rocky der.

## Passos manuais (fora do Git)

1. **Roteador da casa:** reserve um IP fixo para o PC1 e outro para o PC de
   trabalho (DHCP estático). Coloque os dois em `home:` no `network.yml`.
2. **PC de trabalho:** crie uma rota para o lab passando pelo PC1 e use o DNS do lab.
   - Linux: `sudo ip route add 10.10.0.0/16 via <IP do PC1 na casa>` (permanente:
     `nmcli connection modify <conexão> +ipv4.routes "10.10.0.0/16 <IP do PC1>"`)
   - Windows (admin): `route -p add 10.10.0.0 mask 255.255.0.0 <IP do PC1 na casa>`
   - DNS: `10.10.10.11` como DNS da placa (ou só para `homelab.lan`).
   Não coloque o PC1 como DNS no roteador da casa: com o PC1 desligado, a casa
   toda ficaria sem internet.

## Limites desta topologia

- PC1 desligado = lab inteiro sem rede (ele é o roteador e o DNS).
- A rede dos discos (`10.10.20.0/24`) nunca sai do lab: o firewall do PC1 bloqueia.
- Nunca ligue `cloudbr0` e `cloudbr1` entre si nem um cabo a mais entre os PCs:
  faria um laço de rede com o PC1.
- Se um dia houver um switch gigabit comum: PC1, PC2 e PC3 no switch e o PC1
  precisa só de uma placa extra. Mude `roles/router` e `roles/kvm_network`.

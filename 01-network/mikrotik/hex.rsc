# MikroTik hEX (RB750Gr3), RouterOS 7. Aplicar com: make network
# O Makefile copia este arquivo para o hEX (192.168.88.1, config de fábrica) e roda:
#   /system reset-configuration no-defaults=yes skip-backup=yes run-after-reset=hex.rsc
# O hEX reinicia e aplica tudo sozinho. Ligue o notebook na ether3 depois (DHCP na VLAN 10).
# Plano de IPs: docs/plano-ips.md (pool admin .200-.250; .10-.19 e .100-.150 ficam fora do DHCP)
# ether1 = WAN (casa) | ether2 = trunk p/ switch P1 | ether3 = admin (VLAN 10) | ether4 = acesso de emergência

# Espera as interfaces subirem após o reset
:delay 15s

/system identity set name=hex-homelab

/interface bridge add name=br-lan vlan-filtering=no comment="homelab"
/interface bridge port add bridge=br-lan interface=ether2 comment="trunk switch P1"
/interface bridge port add bridge=br-lan interface=ether3 pvid=10 comment="notebook admin"
/interface bridge vlan add bridge=br-lan vlan-ids=10 tagged=br-lan,ether2 untagged=ether3
/interface bridge vlan add bridge=br-lan vlan-ids=30 tagged=br-lan,ether2

/interface vlan add interface=br-lan name=vlan10-mgmt vlan-id=10
/interface vlan add interface=br-lan name=vlan30-pub vlan-id=30

/ip address add address=10.10.10.1/24 interface=vlan10-mgmt
/ip address add address=10.10.30.1/24 interface=vlan30-pub
/ip address add address=192.168.99.1/24 interface=ether4 comment="emergencia"

/ip dhcp-client add interface=ether1 comment="WAN"
/ip dns set servers=1.1.1.1,8.8.8.8 allow-remote-requests=yes
/ip dns static add name=cloudstack.homelab.lan address=10.10.10.11
/ip dns static add name=switch.homelab.lan address=10.10.10.2

/ip pool add name=pool-admin ranges=10.10.10.200-10.10.10.250
/ip dhcp-server add name=dhcp-admin interface=vlan10-mgmt address-pool=pool-admin
/ip dhcp-server network add address=10.10.10.0/24 gateway=10.10.10.1 dns-server=10.10.10.1

/interface list add name=WAN
/interface list add name=LAN
/interface list member add list=WAN interface=ether1
/interface list member add list=LAN interface=vlan10-mgmt
/interface list member add list=LAN interface=vlan30-pub
/interface list member add list=LAN interface=ether4

/ip firewall filter
add chain=input action=accept connection-state=established,related comment="estabelecidas"
add chain=input action=drop connection-state=invalid
add chain=input action=accept protocol=icmp
add chain=input action=accept in-interface-list=LAN
add chain=input action=drop in-interface-list=WAN comment="bloqueia acesso ao router pela WAN"
add chain=forward action=accept connection-state=established,related
add chain=forward action=drop connection-state=invalid
add chain=forward action=accept in-interface-list=LAN
add chain=forward action=drop in-interface-list=WAN connection-nat-state=!dstnat

/ip firewall nat add chain=srcnat out-interface-list=WAN action=masquerade

/system ntp client set enabled=yes servers=a.st1.ntp.br,b.st1.ntp.br
/system clock set time-zone-name=America/Sao_Paulo

# Por último, para não derrubar a sessão no meio do import
/interface bridge set br-lan vlan-filtering=yes

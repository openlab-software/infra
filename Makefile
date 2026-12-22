# homelab-iac: Rocky Linux 9 + PC1 roteador + Ceph + CloudStack + Kubernetes, do zero.
# Ordem: make deps -> make usb -> (instalar PC1) -> make pc1 -> (instalar PC2 e PC3) -> make hosts -> make zone -> make k8s
SHELL := /bin/bash
VAULT ?= --ask-vault-pass
ANSIBLE := ansible-playbook $(VAULT)

.PHONY: help deps usb pc1 hosts dns ceph zone api-keys k8s csi all check jogo lab

help:
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-10s %s\n", $$1, $$2}'

deps: ## Instala Ansible e coleções no notebook
	pip install --user ansible-core
	ansible-galaxy collection install -r requirements.yml

usb: ## Gera build/<pc>/ks.cfg (Kickstart do Rocky 9) para cada PC
	$(ANSIBLE) playbooks/00-kickstart.yml

pc1: ## Só o PC1 (roteador, DNS, Ceph, Management Server), antes de instalar PC2 e PC3
	$(ANSIBLE) playbooks/site.yml --limit management

hosts: ## Configura tudo nos 3 PCs: rede, DNS, Ceph, banco, Management Server, KVM
	$(ANSIBLE) playbooks/site.yml

dns: ## Só o DNS do PC1 (depois de mudar dns_records)
	$(ANSIBLE) playbooks/dns.yml

ceph: ## Só o Ceph (ex.: depois de trocar ou adicionar um HD)
	$(ANSIBLE) playbooks/ceph.yml

zone: ## Cria a zona do CloudStack (Ceph como storage) e liga o CKS
	$(ANSIBLE) playbooks/zone.yml

api-keys: ## Mostra API key/secret do admin para o Terraform
	ssh patrick@pc1-mgmt.homelab.lan "sudo cmk list users username=admin | jq -r '.user[0].id' | xargs -I{} sudo cmk register userkeys id={}"

k8s: ## Cria o cluster Kubernetes (1 control plane + 3 workers) e a StorageClass ceph-hdd
	cd 04-kubernetes && terraform init -upgrade && terraform apply
	./04-kubernetes/csi.sh

csi: ## Só o CSI e a StorageClass ceph-hdd (cluster já criado)
	./04-kubernetes/csi.sh

all: hosts zone k8s ## Tudo depois que o Rocky estiver instalado

jogo: ## Antes de reiniciar o PC2 no Windows
	./scripts/pc2-modo.sh jogo

lab: ## Depois que o PC2 voltar para o Rocky
	./scripts/pc2-modo.sh lab

check: ## Valida sintaxe sem tocar em nada
	ansible-playbook --syntax-check playbooks/site.yml playbooks/zone.yml playbooks/dns.yml playbooks/ceph.yml playbooks/00-kickstart.yml
	cd 04-kubernetes && terraform fmt -check && terraform validate

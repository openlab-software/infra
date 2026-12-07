# homelab-iac: Ubuntu + MikroTik + CloudStack + Kubernetes, do zero.
# Ordem: make deps -> make network -> make usb -> (instalar os PCs) -> make hosts -> make zone -> make k8s
SHELL := /bin/bash
HEX_FACTORY_IP ?= 192.168.88.1
VAULT ?= --ask-vault-pass
ANSIBLE := ansible-playbook $(VAULT)

.PHONY: help deps network usb hosts zone api-keys k8s all check

help:
	@grep -E '^[a-z-]+:.*##' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-10s %s\n", $$1, $$2}'

deps: ## Instala Ansible e coleções no notebook
	pip install --user ansible-core
	ansible-galaxy collection install -r requirements.yml

network: ## Reseta o hEX (config de fábrica) e aplica 01-network/mikrotik/hex.rsc
	scp 01-network/mikrotik/hex.rsc admin@$(HEX_FACTORY_IP):hex.rsc
	ssh admin@$(HEX_FACTORY_IP) '/system reset-configuration no-defaults=yes skip-backup=yes run-after-reset=hex.rsc' || true
	@echo "hEX reiniciando. Ligue o notebook na ether3 e aguarde IP 10.10.10.2xx."
	@echo "Switch: restaure 01-network/switch/tl-sg108e.cfg pela interface web (ver README da pasta)."

usb: ## Gera build/<pc>/autoinstall.yaml para cada PC
	$(ANSIBLE) playbooks/00-autoinstall.yml

hosts: ## Configura PC1 (mgmt/MySQL/NFS) e PC2/PC3 (KVM)
	$(ANSIBLE) playbooks/site.yml

zone: ## Cria a zona do CloudStack e liga o CKS
	$(ANSIBLE) playbooks/zone.yml

api-keys: ## Mostra API key/secret do admin para o Terraform
	ssh patrick@10.10.10.11 "sudo cmk list users username=admin | jq -r '.user[0].id' | xargs -I{} sudo cmk register userkeys id={}"

k8s: ## Cria o cluster Kubernetes (1 control plane + 3 workers)
	cd 04-kubernetes && terraform init -upgrade && terraform apply

all: hosts zone k8s ## Tudo depois que o Ubuntu estiver instalado

check: ## Valida sintaxe sem tocar em nada
	ansible-playbook --syntax-check playbooks/site.yml playbooks/zone.yml playbooks/00-autoinstall.yml
	cd 04-kubernetes && terraform fmt -check && terraform validate

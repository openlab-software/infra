# Camada 4: Kubernetes sobre o CloudStack via CKS. Uso: make k8s
terraform {
  required_version = ">= 1.6"
  required_providers {
    cloudstack = {
      source  = "cloudstack/cloudstack"
      version = "~> 0.6"
    }
  }
}

provider "cloudstack" {
  api_url    = "http://${var.management_ip}:8080/client/api"
  api_key    = var.api_key
  secret_key = var.secret_key
}

data "cloudstack_zone" "homelab" {
  filter {
    name  = "name"
    value = var.zone_name
  }
}

resource "cloudstack_service_offering" "k8s_node" {
  name         = "k8s-node-2c4g"
  display_text = "Nó Kubernetes: 2 vCPU, 4 GB"
  cpu_number   = 2
  cpu_speed    = 2000
  memory       = 4096
}

resource "cloudstack_kubernetes_version" "k8s" {
  semantic_version = var.kubernetes_version
  url              = var.kubernetes_iso_url
  min_cpu          = 2
  min_memory       = 2048
  zone             = data.cloudstack_zone.homelab.name
}

resource "cloudstack_kubernetes_cluster" "homelab" {
  name               = "k8s-homelab"
  description        = "Cluster do homelab: 1 control plane + 3 workers"
  zone               = data.cloudstack_zone.homelab.name
  kubernetes_version = cloudstack_kubernetes_version.k8s.semantic_version
  service_offering   = cloudstack_service_offering.k8s_node.name
  control_nodes_size = 1
  size               = 3
  noderootdisksize   = 20
  keypair            = var.ssh_keypair
}

output "cluster_id" {
  value = cloudstack_kubernetes_cluster.homelab.id
}

output "api_server_ip" {
  value = cloudstack_kubernetes_cluster.homelab.ip_address
}

output "management_ip" {
  value = var.management_ip
}

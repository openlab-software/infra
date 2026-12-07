variable "management_ip" {
  type    = string
  default = "10.10.10.11"
}
variable "zone_name" {
  type    = string
  default = "homelab"
}
variable "api_key" {
  type      = string
  sensitive = true
}
variable "secret_key" {
  type      = string
  sensitive = true
}
variable "kubernetes_version" {
  type        = string
  description = "Versão semântica da ISO do CKS, ex.: 1.33.1"
}
variable "kubernetes_iso_url" {
  type        = string
  description = "URL da ISO em http://download.cloudstack.org/cks/"
}
variable "ssh_keypair" {
  type    = string
  default = null
}

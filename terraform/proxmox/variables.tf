# --- Proxmox API / general ---
variable "pm_api_url" { type = string }
variable "pm_api_token_id" { type = string }
variable "pm_api_token_secret" {
  type      = string
  sensitive = true
}
variable "pm_tls_insecure" {
  type    = bool
  default = true
}
variable "name_prefix" {
  type    = string
  default = "lab"
}

variable "ssh_user" {
  type = string
}

variable "target_node" { type = string }
variable "bridge" {
  type    = string
  default = "vmbr0"
}
variable "vm_template" {
  type    = string
  default = "ubuntu-24.04-cloudinit"
}
variable "storage" {
  type    = string
  default = "local-lvm"
}
variable "ssh_public_keys" { type = list(string) }
variable "dns_servers" {
  type    = string
  default = ""
}

variable "create_wazuh" {
  type    = bool
  default = true
}

variable "wazuh_cpu" {
  type    = number
  default = 6
}
variable "wazuh_ram" {
  type    = number
  default = 12884
} # MB
variable "wazuh_disk" {
  type    = number
  default = 150
} # GB

variable "wazuh_ip" { type = string }
variable "wazuh_gw" { type = string }
variable "wazuh_prefix" {
  type    = number
  default = 24
}

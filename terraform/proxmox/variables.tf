# --- Proxmox API / general ---
variable "pm_api_url" { type = string }
variable "pm_api_token_id" { type = string }
variable "pm_api_token_secret" {
  type      = string
  sensitive = true
}
variable "pm_tls_insecure" {
  type    = bool
  default = false
}
variable "name_prefix" {
  type    = string
  default = "lab"
}
variable "ssh_user" {
  type    = string
  default = "admin"
}
variable "ssh_public_keys" {
  type    = list(string)
  default = []
}
variable "target_node" { type = string }
variable "vm_prefix" {
  type    = number
  default = 24
}

variable "gateway" {
  type    = string
  default = null
}
variable "dns_servers" {
  type    = string
  default = ""
}

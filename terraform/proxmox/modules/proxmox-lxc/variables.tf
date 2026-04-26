variable "name" { type = string }
variable "target_node" { type = string }

# Template to clone (must exist in Proxmox storage content "vztmpl")
# e.g. "local:vztmpl/debian-12-standard_12.2-1_amd64.tar.zst"
variable "ostemplate" { type = string }

variable "cores" {
  type    = number
  default = 8
}
variable "memory_mb" { type = number } # RAM in MB
variable "swap_mb" {
  type    = number
  default = 0
}
variable "storage" { type = string }
variable "disk_size_gb" { type = number }

variable "bridge" { type = string }
variable "vlan" {
  type    = number
  default = null
}
variable "ip_cidr" { type = string }
variable "gw" { type = string }

variable "dns_servers" { type = string }

# Access
variable "ssh_public_keys" {
  type    = list(string)
  default = []
}

variable "tags" {
  type    = list(string)
  default = []
}

# Behavior
variable "start" {
  type    = bool
  default = true
}
variable "unprivileged" {
  type    = bool
  default = true
} # recommended for Docker
variable "features_nesting" {
  type    = bool
  default = true
}
variable "features_keyctl" {
  type    = bool
  default = true
}
variable "features_fuse" {
  type    = bool
  default = true
}

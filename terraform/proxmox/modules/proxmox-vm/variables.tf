variable "name" { type = string }
variable "target_node" { type = string }
variable "clone" { type = string } # cloud-init template name

variable "cores" { type = number }
variable "memory_mb" { type = number }
variable "disk_size_gb" { type = number }
variable "storage" { type = string }

variable "bridge" { type = string }
variable "vlan" {
  type    = number
  default = null
}

variable "ssh_user" {
  type    = string
  default = "admin"
}
variable "ssh_public_keys" {
  type    = list(string)
  default = []
}
variable "ipconfig0" {
  type    = string
  default = "ip=dhcp"
}
variable "dns_servers" {
  type    = string
  default = "10.0.20.30"
} # e.g. "1.1.1.1,9.9.9.9"

variable "tags" {
  type    = list(string)
  default = []
}

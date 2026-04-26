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

variable "vm_instances" {
  type = map(object({
    enabled         = optional(bool, true)
    template        = optional(string, "centos9-cloudinit")
    cpu             = number
    ram             = number
    disk            = number
    storage         = optional(string, "local-lvm")
    bridge          = optional(string, "vmbr0")
    vlan            = optional(number)
    ssh_user        = optional(string)
    ssh_public_keys = optional(list(string))
    ip              = string
    gateway         = string
    dns_servers     = optional(string, "")
    tags            = optional(list(string), [])
  }))
  default = {}
}

variable "lxc_instances" {
  type = map(object({
    enabled          = optional(bool, true)
    template         = optional(string, "local:vztmpl/centos-9-stream-default_20221109_amd64.tar.xz")
    cpu              = number
    ram              = number
    disk             = number
    storage          = optional(string, "local-lvm")
    bridge           = optional(string, "vmbr0")
    vlan             = optional(number)
    ssh_public_keys  = optional(list(string))
    ip_cidr          = string
    gateway          = string
    dns_servers      = optional(string, "")
    start            = optional(bool, true)
    unprivileged     = optional(bool, true)
    features_nesting = optional(bool, true)
    features_keyctl  = optional(bool, true)
    features_fuse    = optional(bool, true)
    tags             = optional(list(string), [])
  }))
  default = {}
}

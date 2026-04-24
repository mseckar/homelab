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
variable "lxc_template" {
  type    = string
  default = "local:vztmpl/centos-9-stream-default_20221109_amd64.tar.xz"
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
variable "vm_gw" { type = string }
variable "vm_prefix" {
  type    = number
  default = 24
}

# --- Wazuh Variables ---
variable "create_wazuh" {
  type    = bool
  default = false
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

# --- K3S Cluster Variables ---
variable "create_k3s" {
  type    = bool
  default = false
}
variable "k3s_cpu" {
  type    = number
  default = 4
}
variable "k3s_ram" {
  type    = number
  default = 4096
} # MB
variable "k3s_disk" {
  type    = number
  default = 100
} # GB
variable "k3s_ip" { type = string }

# --- Antares Variables ---
variable "create_antares" {
  type    = bool
  default = false
}
variable "antares_cpu" {
  type    = number
  default = 4
}
variable "antares_ram" {
  type    = number
  default = 16384
} # MB
variable "antares_disk" {
  type    = number
  default = 300
} # GB
variable "antares_ip" { type = string }

# --- Mira Variables ---
variable "create_mira" {
  type    = bool
  default = false
}
variable "mira_cpu" {
  type    = number
  default = 4
}
variable "mira_ram" {
  type    = number
  default = 4000
} # MB
variable "mira_disk" {
  type    = number
  default = 100
} # GB
variable "mira_ip" { type = string }

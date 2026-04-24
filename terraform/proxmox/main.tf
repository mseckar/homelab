# Wazuh VM
module "wazuh" {
  source          = "./modules/proxmox-vm"
  count           = var.create_wazuh ? 1 : 0
  name            = "${var.name_prefix}-wazuh"
  target_node     = var.target_node
  clone           = var.vm_template
  cores           = var.wazuh_cpu
  memory_mb       = var.wazuh_ram
  disk_size_gb    = var.wazuh_disk
  storage         = var.storage
  bridge          = var.bridge
  ssh_user        = var.ssh_user
  ssh_public_keys = var.ssh_public_keys
  ipconfig0       = local.wazuh_ipconfig0
  dns_servers     = var.dns_servers
  tags            = concat(local.tags_common, ["wazuh"])
}

# K3S VM
module "kepler" {
  source          = "./modules/proxmox-vm"
  count           = var.create_k3s ? 1 : 0
  name            = "${var.name_prefix}-k3s"
  target_node     = var.target_node
  clone           = var.vm_template
  cores           = var.k3s_cpu
  memory_mb       = var.k3s_ram
  disk_size_gb    = var.k3s_disk
  storage         = var.storage
  bridge          = var.bridge
  ssh_user        = var.ssh_user
  ssh_public_keys = var.ssh_public_keys
  ipconfig0       = local.k3s_ipconfig0
  dns_servers     = var.dns_servers
  tags            = concat(local.tags_common, ["kepler"])
}

# Antares LXC
module "antares" {
  source       = "./modules/proxmox-lxc"
  count        = var.create_antares ? 1 : 0
  name         = "${var.name_prefix}-antares"
  target_node  = var.target_node
  ostemplate   = var.lxc_template
  cores        = var.antares_cpu
  memory_mb    = var.antares_ram
  disk_size_gb = var.antares_disk
  storage      = var.storage
  bridge       = var.bridge
  #ssh_user        = var.ssh_user
  ssh_public_keys = var.ssh_public_keys
  ip_cidr         = var.antares_ip
  gw              = var.vm_gw
  dns_servers     = var.dns_servers
  tags            = concat(local.tags_common, ["antares"])
}
# Media LXC 
module "mira" {
  source       = "./modules/proxmox-lxc"
  count        = var.create_mira ? 1 : 0
  name         = "${var.name_prefix}-mira"
  target_node  = var.target_node
  ostemplate   = var.lxc_template
  cores        = var.mira_cpu
  memory_mb    = var.mira_ram
  disk_size_gb = var.mira_disk
  storage      = var.storage
  bridge       = var.bridge
  #ssh_user        = var.ssh_user
  #unprivileged    = false
  ssh_public_keys = var.ssh_public_keys
  ip_cidr         = var.mira_ip
  gw              = var.vm_gw
  dns_servers     = var.dns_servers
  tags            = concat(local.tags_common, ["mira"])
}


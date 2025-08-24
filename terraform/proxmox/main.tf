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


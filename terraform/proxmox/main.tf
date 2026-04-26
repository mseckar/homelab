module "vms" {
  source   = "./modules/proxmox-vm"
  for_each = { for name, config in var.vm_instances : name => config if config.enabled }

  name            = "${var.name_prefix}-${each.key}"
  target_node     = var.target_node
  clone           = each.value.template
  cores           = each.value.cpu
  memory_mb       = each.value.ram
  disk_size_gb    = each.value.disk
  storage         = each.value.storage
  bridge          = each.value.bridge
  vlan            = each.value.vlan
  ssh_user        = coalesce(each.value.ssh_user, var.ssh_user)
  ssh_public_keys = coalesce(each.value.ssh_public_keys, var.ssh_public_keys)
  ipconfig0       = "ip=${each.value.ip}/${var.vm_prefix},gw=${each.value.gateway}"
  dns_servers     = each.value.dns_servers
  tags            = concat(local.tags_common, [each.key], each.value.tags)
}

module "lxcs" {
  source   = "./modules/proxmox-lxc"
  for_each = { for name, config in var.lxc_instances : name => config if config.enabled }

  name             = "${var.name_prefix}-${each.key}"
  target_node      = var.target_node
  ostemplate       = each.value.template
  cores            = each.value.cpu
  memory_mb        = each.value.ram
  disk_size_gb     = each.value.disk
  storage          = each.value.storage
  bridge           = each.value.bridge
  vlan             = each.value.vlan
  ssh_public_keys  = coalesce(each.value.ssh_public_keys, var.ssh_public_keys)
  ip_cidr          = each.value.ip_cidr
  gw               = each.value.gateway
  dns_servers      = each.value.dns_servers
  start            = each.value.start
  unprivileged     = each.value.unprivileged
  features_nesting = each.value.features_nesting
  features_keyctl  = each.value.features_keyctl
  features_fuse    = each.value.features_fuse
  tags             = concat(local.tags_common, [each.key], each.value.tags)
}

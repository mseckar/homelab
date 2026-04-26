resource "proxmox_lxc" "ct" {
  hostname    = var.name
  target_node = var.target_node
  ostemplate  = var.ostemplate

  onboot = true
  start  = var.start

  # Resources
  cores  = var.cores
  memory = var.memory_mb
  swap   = var.swap_mb

  rootfs {
    storage = var.storage
    size    = "${var.disk_size_gb}G"
  }

  # Unprivileged + features suitable for running Docker
  unprivileged = var.unprivileged
  features {
    nesting = var.features_nesting
    keyctl  = var.features_keyctl
    fuse    = var.features_fuse
  }

  network {
    name   = "eth0"
    bridge = var.bridge
    ip     = var.ip_cidr
    gw     = var.gw
    tag    = var.vlan
  }

  lifecycle {
    prevent_destroy = true
  }

  nameserver      = var.dns_servers
  ssh_public_keys = join("\n", var.ssh_public_keys)

  tags = join(",", var.tags)

}

locals {
  server_dir = "${path.module}/../servers"
  servers = {
    for f in fileset(local.server_dir, "*.yaml") :
    trimsuffix(f, ".yaml") => yamldecode(file("${local.server_dir}/${f}"))
  }

  defaults = {
    enabled         = true
    template        = "centos9-cloudinit"
    storage         = "local-lvm"
    bridge          = "vmbr0"
    vlan            = null
    app_disk        = null
    ssh_user        = null
    ssh_public_keys = null
    gateway         = var.gateway
    dns_servers     = var.dns_servers
    tags            = []
  }

  vm_configs = {
    for name, server in local.servers :
    name => merge(local.defaults, { for k, v in server.vm : k => v if v != null }, { ip = server.ip })
    if can(server.vm)
  }
  vms = { for name, vm in local.vm_configs : name => vm if vm.enabled }
}

resource "proxmox_vm_qemu" "vm" {
  for_each = local.vms

  name        = "${var.name_prefix}-${each.key}"
  target_node = var.target_node
  clone       = each.value.template
  full_clone  = true

  # Proxmox owns both disks. Transfer scsi1 before retiring a protected guest.
  protection = each.value.app_disk == null ? null : true

  agent  = 1
  onboot = true

  cpu {
    type    = "host"
    cores   = each.value.cpu
    sockets = 1
  }

  memory = each.value.ram

  os_type = "cloud-init"
  scsihw  = "virtio-scsi-single"

  disks {
    scsi {
      scsi0 {
        disk {
          storage = each.value.storage
          size    = "${each.value.disk}G"
          discard = each.value.app_disk == null ? null : true
        }
      }
      dynamic "scsi1" {
        for_each = each.value.app_disk[*]
        content {
          disk {
            storage = each.value.storage
            size    = "${scsi1.value}G"
            backup  = true
            discard = true
            serial  = "appdata"
          }
        }
      }
    }
    ide {
      ide2 {
        cloudinit {
          storage = each.value.storage
        }
      }
    }
  }

  network {
    model  = "virtio"
    id     = 0
    bridge = each.value.bridge
    tag    = each.value.vlan
  }

  vga {
    type = "std"
  }

  ciuser     = coalesce(each.value.ssh_user, var.ssh_user)
  sshkeys    = join("\n", coalesce(each.value.ssh_public_keys, var.ssh_public_keys))
  ipconfig0  = "ip=${each.value.ip}/${var.vm_prefix},gw=${each.value.gateway}"
  nameserver = each.value.dns_servers
  tags       = join(",", concat(["terraform"], each.value.tags))

  lifecycle {
    prevent_destroy = true

    precondition {
      condition = alltrue([
        for n in [each.value.cpu, each.value.ram, each.value.disk, each.value.app_disk] :
        n == null ? true : n > 0 && floor(n) == n
      ])
      error_message = "VM sizing must use positive whole numbers."
    }
    precondition {
      condition = alltrue([
        for ip in [each.value.ip, each.value.gateway] : can(cidrnetmask("${ip}/32"))
      ])
      error_message = "Set a valid IPv4 address and gateway for ${each.key}."
    }
  }
}

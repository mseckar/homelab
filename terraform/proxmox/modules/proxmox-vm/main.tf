resource "proxmox_vm_qemu" "vm" {
  name        = var.name
  target_node = var.target_node
  clone       = var.clone
  full_clone  = true

  agent  = 1
  onboot = true

  cpu {
    type    = "host"
    cores   = var.cores
    sockets = 1
  }

  memory = var.memory_mb

  os_type = "cloud-init"
  scsihw  = "virtio-scsi-single"

  disks {
    scsi {
      scsi0 {
        disk {
          storage = var.storage
          size    = "${var.disk_size_gb}G"
        }
      }
    }
    ide {
      ide2 {
        cloudinit {
          storage = var.storage
        }
      }
    }
  }

  network {
    model  = "virtio"
    id     = 0
    bridge = var.bridge
    tag    = var.vlan
  }

  vga {
    type = "std"
  }

  ciuser     = var.ssh_user
  sshkeys    = join("\n", var.ssh_public_keys)
  ipconfig0  = var.ipconfig0
  nameserver = var.dns_servers

  # helpful for UI filtering
  tags = join(",", var.tags)
}

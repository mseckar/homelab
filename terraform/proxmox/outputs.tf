output "ansible_vms" {
  description = "Enabled Proxmox VMs formatted for Ansible dynamic inventory."
  value = {
    for key, config in local.vms : key => {
      ansible_host = config.ip
      ansible_user = coalesce(config.ssh_user, var.ssh_user)
      name         = proxmox_vm_qemu.vm[key].name
      tags         = concat(["terraform"], config.tags)
      vm_key       = key
    }
  }

  precondition {
    condition = length(local.servers) > 0 && alltrue([
      for server in local.servers :
      (can(server.vm) || can(server.dns)) &&
      length(setsubtract(keys(server), ["ip", "vm", "dns"])) == 0 &&
      length(setsubtract(try(keys(server.vm), []), concat(keys(local.defaults), ["cpu", "ram", "disk"]))) == 0
    ])
    error_message = "Missing inventory or unknown server/VM key. Check ../servers/*.yaml."
  }
}

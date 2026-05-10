output "ansible_vms" {
  description = "Enabled Proxmox VMs formatted for Ansible dynamic inventory."
  value = {
    for key, config in var.vm_instances : key => {
      ansible_host = config.ip
      ansible_user = coalesce(config.ssh_user, var.ssh_user)
      name         = module.vms[key].name
      tags         = concat(["terraform", key], config.tags)
      vm_key       = key
    } if config.enabled
  }
}

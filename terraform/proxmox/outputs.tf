output "vm_names" {
  value = { for name, mod in module.vms : name => mod.name }
}

output "vm_ids" {
  value = { for name, mod in module.vms : name => mod.vmid }
}

output "lxc_names" {
  value = { for name, mod in module.lxcs : name => mod.name }
}

output "lxc_ids" {
  value = { for name, mod in module.lxcs : name => mod.ctid }
}

output "wazuh_name" {
  value = try(module.vms["wazuh"].name, null)
}

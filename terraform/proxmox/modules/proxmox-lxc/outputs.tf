output "ctid" { value = proxmox_lxc.ct.vmid }
output "name" { value = proxmox_lxc.ct.hostname }
output "node" { value = proxmox_lxc.ct.target_node }
output "tags" { value = proxmox_lxc.ct.tags }

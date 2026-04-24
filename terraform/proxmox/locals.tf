locals {
  tags_common = [
    "terraform"
  ]
  wazuh_ipconfig0 = "ip=${var.wazuh_ip}/${var.vm_prefix},gw=${var.vm_gw}"
  k3s_ipconfig0   = "ip=${var.wazuh_ip}/${var.vm_prefix},gw=${var.vm_gw}"

}

locals {
  tags_common = [
    "terraform"
  ]
  wazuh_ipconfig0 = "ip=${var.wazuh_ip}/${var.wazuh_prefix},gw=${var.wazuh_gw}"
}

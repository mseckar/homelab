output "wazuh_name" { value = try(module.wazuh[0].name, null) }

locals {
  server_dir = "${path.module}/../servers"
  servers = {
    for f in fileset(local.server_dir, "*.yaml") :
    trimsuffix(f, ".yaml") => yamldecode(file("${local.server_dir}/${f}"))
  }

  records = {
    for name, server in local.servers : name => {
      ip           = server.ip
      reverse_name = "${join(".", reverse(split(".", server.ip)))}.in-addr.arpa."
      reverse_zone = try(server.dns.reverse_zone, var.reverse_zone)
      aliases      = try(server.dns.aliases, [])
    } if can(server.dns)
  }
  aliases = {
    for item in flatten([
      for name, record in local.records : [
        for alias in record.aliases : { alias = alias, server = name }
      ]
    ]) : item.alias => item.server
  }
}

resource "dns_a_record_set" "server" {
  for_each = local.records

  zone      = var.zone
  name      = each.key
  addresses = [each.value.ip]
  ttl       = var.ttl
}

resource "dns_ptr_record" "server" {
  for_each = local.records

  zone = each.value.reverse_zone
  name = trimsuffix(each.value.reverse_name, ".${each.value.reverse_zone}")
  ptr  = "${each.key}.${var.zone}"
  ttl  = var.ttl

  lifecycle {
    precondition {
      condition = (
        can(cidrnetmask("${each.value.ip}/32")) &&
        can(regex("^([0-9]{1,3}\\.){1,3}in-addr\\.arpa\\.$", each.value.reverse_zone)) &&
        endswith(each.value.reverse_name, ".${each.value.reverse_zone}")
      )
      error_message = "Check ${each.key}'s IPv4 address and matching /8, /16 or /24 reverse zone."
    }
  }
}

resource "dns_cname_record" "alias" {
  for_each = local.aliases

  zone  = var.zone
  name  = each.key
  cname = "${each.value}.${var.zone}"
  ttl   = var.ttl
}

output "hostnames" {
  value = { for name, record in local.records : "${name}.${var.zone}" => record.ip }

  precondition {
    condition = length(local.servers) > 0 && alltrue([
      for server in local.servers :
      (can(server.vm) || can(server.dns)) &&
      length(setsubtract(keys(server), ["ip", "vm", "dns"])) == 0 &&
      (!can(server.dns) || try(length(setsubtract(keys(server.dns), ["aliases", "reverse_zone"])) == 0, false))
    ])
    error_message = "Check ../servers/*.yaml and the DNS settings. Use dns: {} for a host without aliases."
  }
  precondition {
    condition = (
      length(distinct([for r in local.records : r.ip])) == length(local.records) &&
      length(setintersection(keys(local.records), keys(local.aliases))) == 0 &&
      alltrue([for name in concat(keys(local.records), keys(local.aliases)) :
        can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$", name))
      ])
    )
    error_message = "Use one canonical host per IP and unique lowercase DNS labels for hosts and aliases."
  }
}

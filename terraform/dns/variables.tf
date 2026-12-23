variable "server" {
  description = "Polaris LAN IP for authenticated DNS updates."
  type        = string
  validation {
    condition     = can(cidrnetmask("${var.server}/32"))
    error_message = "Use an IPv4 address to avoid depending on the managed zone."
  }
}

variable "key_name" {
  type = string
  validation {
    condition     = endswith(var.key_name, ".") && length(var.key_name) > 1
    error_message = "Use a fully qualified TSIG key name ending in a dot."
  }
}

variable "key_secret" {
  description = "Base64 TSIG secret supplied through TF_VAR_key_secret."
  type        = string
  sensitive   = true
  validation {
    condition     = length(trimspace(var.key_secret)) > 0
    error_message = "Supply the Technitium TSIG secret."
  }
}

variable "zone" {
  type = string
  validation {
    condition     = endswith(var.zone, ".") && length(var.zone) > 1
    error_message = "Use the existing forward zone with a trailing dot."
  }
}

variable "reverse_zone" {
  description = "Existing IPv4 reverse zone, e.g. 2.0.192.in-addr.arpa."
  type        = string
}

variable "ttl" {
  type    = number
  default = 3600
  validation {
    condition     = var.ttl > 0 && floor(var.ttl) == var.ttl
    error_message = "TTL must be a positive whole number of seconds."
  }
}

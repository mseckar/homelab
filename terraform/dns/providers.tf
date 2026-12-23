terraform {
  required_version = ">= 1.7.0"
  required_providers {
    dns = {
      source  = "hashicorp/dns"
      version = "3.6.2"
    }
  }
}

provider "dns" {
  update {
    server        = var.server
    key_name      = var.key_name
    key_algorithm = "hmac-sha256"
    key_secret    = var.key_secret
  }
}

mock_provider "dns" {}
variables {
  key_secret = "example"
}

run "records" {
  command = plan
  assert {
    condition = (
      length(dns_a_record_set.server) == 3 &&
      length(dns_ptr_record.server) == 3 &&
      length(dns_cname_record.alias) == 4 &&
      dns_cname_record.alias["llm"].cname == "kepler.home.example.com." &&
      dns_cname_record.alias["lens"].cname == "kepler.home.example.com." &&
      one(dns_a_record_set.server["switch"].addresses) == "192.0.2.2" &&
      one(dns_a_record_set.server["polaris"].addresses) == "192.0.2.90" &&
      dns_ptr_record.server["polaris"].name == "90" &&
      dns_ptr_record.server["polaris"].ptr == "polaris.home.example.com." &&
      dns_ptr_record.server["polaris"].zone == "2.0.192.in-addr.arpa." &&
      dns_cname_record.alias["vault"].cname == "polaris.home.example.com."
    )
    error_message = "Check forward, reverse and alias records."
  }
}

run "wider_reverse_zone" {
  command = plan
  variables { reverse_zone = "0.192.in-addr.arpa." }
  assert {
    condition     = dns_ptr_record.server["polaris"].name == "90.2"
    error_message = "Expected the remaining reversed octets for a /16."
  }
}

run "wrong_reverse_zone" {
  command = plan
  variables { reverse_zone = "3.0.192.in-addr.arpa." }
  expect_failures = [dns_ptr_record.server]
}

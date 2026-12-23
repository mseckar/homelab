mock_provider "proxmox" {}

variables {
  ssh_public_keys = []
}

run "inventory" {
  command = plan
  assert {
    condition     = toset(keys(output.ansible_vms)) == toset(["kepler", "polaris", "github-runner"])
    error_message = "Include only enabled VMs in Ansible."
  }
  assert {
    condition = (
      proxmox_vm_qemu.vm["polaris"].ipconfig0 == "ip=192.0.2.90/24,gw=192.0.2.1" &&
      proxmox_vm_qemu.vm["polaris"].name == "lab-polaris" &&
      proxmox_vm_qemu.vm["kepler"].tags == "terraform,server" &&
      output.ansible_vms["github-runner"].vm_key == "github-runner"
    )
    error_message = "VM defaults or inventory identity changed."
  }
}

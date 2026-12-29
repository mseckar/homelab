#!/usr/bin/env python3
"""Ansible dynamic inventory backed by Terraform VM outputs."""

import json
import re
import subprocess
import sys
from pathlib import Path


SCRIPT_DIR = Path(__file__).resolve().parent
REPO_ROOT = SCRIPT_DIR.parents[1]
TERRAFORM_DIR = REPO_ROOT / "terraform" / "proxmox"


def safe_group_name(name):
    return re.sub(r"[^A-Za-z0-9_]", "_", name)


def terraform_output():
    command = [
        "terraform",
        f"-chdir={TERRAFORM_DIR}",
        "output",
        "-json",
        "ansible_vms",
    ]
    try:
        result = subprocess.run(
            command,
            check=True,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
            text=True,
        )
    except FileNotFoundError:
        print("terraform executable was not found in PATH", file=sys.stderr)
        sys.exit(1)
    except subprocess.CalledProcessError as error:
        if 'Output "ansible_vms" not found' in error.stderr:
            print(
                "Terraform output ansible_vms is not in state yet. "
                "Run `terraform -chdir=terraform/proxmox apply` once to record it.",
                file=sys.stderr,
            )
            return {}
        print(error.stderr.strip(), file=sys.stderr)
        sys.exit(error.returncode)

    return json.loads(result.stdout)


def empty_inventory():
    return {
        "_meta": {"hostvars": {}},
        "all": {"children": ["all_vms", "k3s_cluster"]},
        "all_vms": {"hosts": []},
        "k3s_cluster": {"children": ["server", "agent"]},
        "server": {"hosts": []},
        "agent": {"hosts": []},
    }


def build_inventory(vms):
    inventory = empty_inventory()
    vm_groups = {safe_group_name(key): key for key in vms}

    for key, vm in sorted(vms.items()):
        hostname = vm["name"]
        hostvars = {
            "ansible_host": vm["ansible_host"],
            "proxmox_cloudinit_user": vm["ansible_user"],
            "proxmox_vm_key": vm["vm_key"],
            "proxmox_vm_name": vm["name"],
            "proxmox_vm_tags": vm["tags"],
        }

        inventory["_meta"]["hostvars"][hostname] = hostvars
        inventory["all_vms"]["hosts"].append(hostname)

        # Tags and VM keys share a namespace. Never add a host to another VM's group.
        groups = {safe_group_name(name) for name in (key, *vm["tags"])}
        for group in sorted(groups):
            if group in {"", "_meta", "all", "ungrouped", "all_vms", "k3s_cluster"}:
                raise ValueError(f"{key}: reserved inventory group {group!r}")
            if group in vm_groups and vm_groups[group] != key:
                raise ValueError(f"{key}: group {group!r} belongs to VM {vm_groups[group]!r}")
            if group not in inventory:
                inventory[group] = {"hosts": []}
                inventory["all"]["children"].append(group)
            inventory[group]["hosts"].append(hostname)

    return inventory


def main():
    if "--host" in sys.argv:
        print(json.dumps({}))
        return

    try:
        inventory = build_inventory(terraform_output())
    except ValueError as error:
        sys.exit(f"Invalid Terraform inventory: {error}")
    print(json.dumps(inventory, indent=2, sort_keys=True))


if __name__ == "__main__":
    main()

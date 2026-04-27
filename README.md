# Homelab

Infrastructure monorepo for a Proxmox-backed homelab. This repo is organized as a simple pipeline:

1. `terraform/` creates base compute on Proxmox.
2. `ansible/` configures those hosts and installs higher-level platforms.
3. `kubernetes/` contains manifests that are applied as part of the K3s bootstrap.

## Architecture

At a high level, the repo supports three deployment tracks:

- `terraform/proxmox`: provision VMs and LXCs on a target Proxmox node.
- `ansible/playbooks/k3s.yml`: build a K3s cluster using the upstream `k3s.orchestration` collection.
- `ansible/playbooks/polaris.yml`: configure a single Red Hat-family host to run a self-hosted containerized service stack.
- `ansible/playbooks/wazuh-single.yml`: install a single-node Wazuh stack on a target host.

The intended flow is:

```text
Proxmox
  -> Terraform creates VM/LXC instances
  -> Ansible connects over SSH
  -> K3s / Polaris / Wazuh are installed
  -> K3s deploys repo-managed manifests from kubernetes/
```

## Repository Layout

```text
terraform/proxmox/   Proxmox root module plus reusable VM/LXC modules
ansible/inventory/   Inventories and group vars
ansible/playbooks/   K3s, Polaris, and Wazuh playbooks
kubernetes/          Cluster manifests layered onto K3s
```

## Prerequisites

- Terraform `>= 1.6.0`
- Ansible with `ansible-playbook`, `ansible-lint`, and `ansible-galaxy`
- SSH access to target machines
- Proxmox API token with permission to create and manage guests

If the repo is checked out in a world-writable path, Ansible may ignore `ansible.cfg`. Because of that, the commands below pass collection, role, temp, and cache paths explicitly.

## Terraform Pipeline

The Terraform layer provisions two kinds of workloads:

- VMs from cloned cloud-init templates
- LXCs from container templates

Both are tagged with `terraform`, and each instance can override CPU, RAM, disk, network, storage, SSH keys, and tags.

### Required Terraform Inputs

At minimum, set:

- `pm_api_url`
- `pm_api_token_id`
- `pm_api_token_secret`
- `target_node`

Typical workflow:

```bash
cd terraform/proxmox
terraform init
terraform fmt -check -recursive
terraform plan \
  -var 'pm_api_url=https://proxmox.example.com:8006/api2/json' \
  -var 'pm_api_token_id=terraform@pve!homelab' \
  -var 'pm_api_token_secret=REDACTED' \
  -var 'target_node=pve01'
terraform apply
```

You will usually also provide instance definitions via `-var-file` or environment variables such as `TF_VAR_name_prefix`, `TF_VAR_vm_instances`, and `TF_VAR_lxc_instances`.

Useful outputs:

- `vm_names`
- `vm_ids`
- `lxc_names`
- `lxc_ids`

## Ansible Setup

Install collections before running playbooks:

```bash
cd ansible
ansible-galaxy collection install -r collections/requirements.yml -p collections
```

For this repo layout, these environment variables make Ansible behave consistently:

```bash
export HOME=/tmp
export ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp
export XDG_CACHE_HOME=/tmp/.cache
export ANSIBLE_COLLECTIONS_PATH=$PWD/collections
export ANSIBLE_ROLES_PATH=$PWD/roles:$PWD/.deps/wazuh-ansible/roles/wazuh
```

If you do not want to export them globally, prefix them inline on each command.

## Pipeline 1: K3s

The K3s playbook is a thin wrapper around the upstream `k3s.orchestration` collection:

- [ansible/playbooks/k3s.yml](ansible/playbooks/k3s.yml)
- [ansible/collections/requirements.yml](ansible/collections/requirements.yml)

The inventory in [ansible/inventory/k3s.yml](ansible/inventory/k3s.yml) defines:

- the `server` group
- the SSH user
- the K3s version
- the cluster token
- `extra_manifests` pointing at repo-managed Kubernetes manifests

Run it with:

```bash
cd ansible
ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp \
XDG_CACHE_HOME=/tmp/.cache \
ANSIBLE_COLLECTIONS_PATH=$PWD/collections \
ansible-playbook -i inventory/k3s.yml playbooks/k3s.yml
```

## Pipeline 2: Polaris

Polaris configures one host as a Podman Compose appliance. The playbook:

- validates required variables
- installs `podman`, `python3-pip`, and the `podman-compose` provider
- creates data/config directories under `polaris_base_dir`
- renders stack configuration and the systemd unit
- enables and starts `polaris.service`

Inventory:

- [ansible/inventory/polaris.yml](ansible/inventory/polaris.yml)

Secret example:

- [ansible/inventory/group_vars/polaris/secrets.example.yml](ansible/inventory/group_vars/polaris/secrets.example.yml)
- Optional first-use bootstrap: [ansible/playbooks/bootstrap-redhat.yml](ansible/playbooks/bootstrap-redhat.yml)

Recommended setup:

```bash
cd ansible
cp inventory/group_vars/polaris/secrets.example.yml inventory/group_vars/polaris/secrets.yml
```

Then edit the copied file with real values for:

- `polaris_gitlab_root_password`
- `polaris_gitlab_root_email`
- `polaris_gitlab_worker_token` if you enable the GitLab worker
- `polaris_keycloak_admin_user`
- `polaris_keycloak_admin_password`
- `polaris_keycloak_db_password`

```bash
cd ansible
HOME=/tmp \
ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp \
XDG_CACHE_HOME=/tmp/.cache \
ANSIBLE_COLLECTIONS_PATH=$PWD/collections \
ansible-playbook -i inventory/polaris.yml playbooks/bootstrap-redhat.yml \
  -u bootstrap-user
```

What the bootstrap playbook prepares:

- installs Python 3 if the host is too minimal for normal Ansible modules
- upgrades the system with `dnf`
- installs baseline admin packages
- creates the `ansible` user with `wheel` membership
- copies the SSH key tagged `ansible` from the connected user's `authorized_keys` into `ansible`
- grants passwordless sudo to the `ansible` user
- reboots automatically if updates require it

Run it with:

```bash
cd ansible
ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp \
XDG_CACHE_HOME=/tmp/.cache \
ANSIBLE_COLLECTIONS_PATH=$PWD/collections \
ansible-playbook -i inventory/polaris.yml playbooks/polaris.yml
```

For internal lab testing with made-up hostnames such as `gitops.local`, leave
`polaris_traefik_tls_mode: "selfsigned"` in the inventory. Traefik will serve
HTTPS with its default self-signed certificate, so browsers will warn but the
stack will be reachable without public DNS or ACME validation.

## Pipeline 3: Wazuh Single Node

The Wazuh playbook bootstraps its own dependency repo into `ansible/.deps/wazuh-ansible`, registers a target host dynamically, installs Wazuh roles, and optionally sets dashboard credentials with `wazuh-passwords-tool.sh`.

Main inputs come from environment variables:

- `TF_VAR_wazuh_ip`
- `TF_VAR_ssh_user`
- `TF_VAR_name_prefix`
- `WAZUH_NODE_NAME`
- `WAZUH_API_USER`
- `WAZUH_API_PASS`
- `WAZUH_DASH_USER`
- `WAZUH_DASH_PASS`


## Validation and Linting

Terraform:

```bash
cd terraform/proxmox
terraform fmt -check -recursive
terraform validate
```

Ansible:

```bash
cd ansible
HOME=/tmp \
ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp \
XDG_CACHE_HOME=/tmp/.cache \
ANSIBLE_COLLECTIONS_PATH=$PWD/collections \
ANSIBLE_ROLES_PATH=$PWD/roles:$PWD/.deps/wazuh-ansible/roles/wazuh \
ansible-lint playbooks/*.yml
```

```bash
cd ansible
HOME=/tmp \
ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp \
XDG_CACHE_HOME=/tmp/.cache \
ANSIBLE_COLLECTIONS_PATH=$PWD/collections \
ANSIBLE_ROLES_PATH=$PWD/roles:$PWD/.deps/wazuh-ansible/roles/wazuh \
ansible-lint inventory/*.yml
```

Syntax checks:

```bash
cd ansible
HOME=/tmp ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp ANSIBLE_COLLECTIONS_PATH=$PWD/collections ansible-playbook --syntax-check playbooks/k3s.yml -i inventory/k3s.yml
HOME=/tmp ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp ANSIBLE_COLLECTIONS_PATH=$PWD/collections ansible-playbook --syntax-check playbooks/polaris.yml -i inventory/polaris.yml
HOME=/tmp ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp ANSIBLE_COLLECTIONS_PATH=$PWD/collections ANSIBLE_ROLES_PATH=$PWD/roles:$PWD/.deps/wazuh-ansible/roles/wazuh ansible-playbook --syntax-check playbooks/wazuh-single.yml -i inventory/empty.yml
```

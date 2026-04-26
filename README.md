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
ansible-galaxy collection install -r collections/requirements.yml
```

If the repo is checked out in a world-writable path, Ansible may ignore `ansible.cfg`. In that case, it helps to pass temp and cache locations explicitly:

```bash
export HOME=/tmp
export ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp
export XDG_CACHE_HOME=/tmp/.cache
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
HOME=/tmp \
ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp \
XDG_CACHE_HOME=/tmp/.cache \
ansible-playbook -i inventory/k3s.yml playbooks/k3s.yml
```

What it applies from this repo:

- cluster bootstrap configuration from `kubernetes/`
- any manifests referenced in `extra_manifests`

## Pipeline 2: Polaris

Polaris configures one host as a Podman Compose appliance. The playbook:

- validates required variables
- installs `podman` and `podman-compose`
- creates data/config directories under `polaris_base_dir`
- renders stack configuration and the systemd unit
- enables and starts `polaris.service`

Inventory:

- [ansible/inventory/polaris.yml](ansible/inventory/polaris.yml)

Secret example:

- [ansible/inventory/group_vars/polaris/secrets.example.yml](ansible/inventory/group_vars/polaris/secrets.example.yml)

Recommended setup:

```bash
cd ansible
cp inventory/group_vars/polaris/secrets.example.yml inventory/group_vars/polaris/secrets.yml
```

Then edit the copied file with real values for:

- `polaris_gitlab_root_password`
- `polaris_gitlab_root_email`
- `polaris_keycloak_admin_user`
- `polaris_keycloak_admin_password`
- `polaris_keycloak_db_password`

Run it with:

```bash
cd ansible
HOME=/tmp \
ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp \
XDG_CACHE_HOME=/tmp/.cache \
ansible-playbook -i inventory/polaris.yml playbooks/polaris.yml
```

If you keep secrets in a different file, pass them explicitly:

```bash
ansible-playbook -i inventory/polaris.yml playbooks/polaris.yml -e @/path/to/private-vars.yml
```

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

Example run:

```bash
cd ansible
TF_VAR_wazuh_ip=10.0.20.80 \
TF_VAR_ssh_user=ansible \
TF_VAR_name_prefix=lab \
WAZUH_NODE_NAME=node-1 \
WAZUH_DASH_USER=admin \
WAZUH_DASH_PASS='replace-me' \
HOME=/tmp \
ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp \
XDG_CACHE_HOME=/tmp/.cache \
ANSIBLE_ROLES_PATH=$PWD/roles:$PWD/.deps/wazuh-ansible/roles/wazuh \
ansible-playbook -i inventory/empty.yml playbooks/wazuh-single.yml
```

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
ANSIBLE_ROLES_PATH=$PWD/roles:$PWD/.deps/wazuh-ansible/roles/wazuh \
ansible-lint playbooks/*.yml
```

```bash
cd ansible
HOME=/tmp \
ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp \
XDG_CACHE_HOME=/tmp/.cache \
ANSIBLE_ROLES_PATH=$PWD/roles:$PWD/.deps/wazuh-ansible/roles/wazuh \
ansible-lint inventory/*.yml
```

Syntax checks:

```bash
cd ansible
HOME=/tmp ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp ansible-playbook --syntax-check playbooks/k3s.yml -i inventory/k3s.yml
HOME=/tmp ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp ansible-playbook --syntax-check playbooks/polaris.yml -i inventory/polaris.yml
HOME=/tmp ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp ANSIBLE_ROLES_PATH=$PWD/roles:$PWD/.deps/wazuh-ansible/roles/wazuh ansible-playbook --syntax-check playbooks/wazuh-single.yml -i inventory/empty.yml
```

## Suggested Run Order

For a fresh environment, the least surprising order is:

1. Provision compute with Terraform in `terraform/proxmox/`.
2. Install Ansible collections from `ansible/collections/requirements.yml`.
3. Run either:
   - the K3s pipeline for cluster infrastructure
   - the Polaris pipeline for the single-host application stack
   - the Wazuh pipeline for security monitoring
4. Re-run lint and syntax checks after changing inventories, templates, or playbooks.

## Notes

- The K3s pipeline depends on the `k3s.orchestration` collection being installed in your normal Ansible collection path.
- The Wazuh pipeline clones upstream content into `ansible/.deps/` during execution.
- The Polaris playbook is currently targeted at Red Hat-family hosts only.

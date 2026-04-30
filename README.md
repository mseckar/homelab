# Homelab

Infrastructure for a Proxmox-backed homelab.

## Layout

```text
terraform/proxmox/   Proxmox VM/LXC provisioning
Ansible/inventory/   Inventories and group vars
ansible/playbooks/   K3s, Polaris, Wazuh, and bootstrap playbooks
kubernetes/          Manifests reconciled by K3s/Flux
```

## Flow

```text
Terraform -> Proxmox guests -> Ansible -> K3s / Polaris / Wazuh
```

K3s also installs Flux, which reconciles `kubernetes/` from this repo.

## Requirements

- Terraform `>= 1.6.0`
- Ansible with `ansible-playbook`, `ansible-galaxy`, and `ansible-lint`
- SSH access to target hosts
- Proxmox API token with guest management permissions

Install Ansible collections:

```bash
cd ansible
ansible-galaxy collection install -r collections/requirements.yml -p collections
```

Useful Ansible environment:

```bash
export HOME=/tmp
export ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp
export XDG_CACHE_HOME=/tmp/.cache
export ANSIBLE_COLLECTIONS_PATH=$PWD/collections
export ANSIBLE_ROLES_PATH=$PWD/roles:$PWD/.deps/wazuh-ansible/roles/wazuh
```

## Terraform

Set at least:

- `pm_api_url`
- `pm_api_token_id`
- `pm_api_token_secret`
- `target_node`

Then run:

```bash
cd terraform/proxmox
terraform init
terraform fmt -check -recursive
terraform plan
terraform apply
```

Instance definitions can come from `terraform.tfvars`, `-var-file`, or `TF_VAR_*`
variables such as `TF_VAR_name_prefix`, `TF_VAR_vm_instances`, and
`TF_VAR_lxc_instances`.

## K3s and Flux

Configure [ansible/inventory/k3s.yml](ansible/inventory/k3s.yml), especially:

- hosts in the `server` group
- SSH user
- K3s version and token
- `flux_github_repo_url`
- `flux_github_private_key_file`
- `flux_github_branch`
- `flux_cluster_path`

Add the matching public SSH key as a GitHub deploy key, then run:

```bash
cd ansible
ansible-playbook -i inventory/k3s.yml playbooks/k3s.yml
```

Local kubeconfig example:

```bash
mkdir -p ~/.kube
ssh ansible@10.0.20.70 'sudo cat /etc/rancher/k3s/k3s.yaml' \
  | sed 's/127.0.0.1/10.0.20.70/g' > ~/.kube/polaris-k3s.yaml
chmod 600 ~/.kube/polaris-k3s.yaml
export KUBECONFIG=~/.kube/polaris-k3s.yaml
kubectl get nodes
```

## Polaris

Polaris configures one Red Hat-family host as a Podman Compose appliance.

Prepare secrets:

```bash
cd ansible
cp inventory/group_vars/polaris/secrets.example.yml inventory/group_vars/polaris/secrets.yml
```

Edit `secrets.yml`, then optionally bootstrap a fresh host:

```bash
ansible-playbook -i inventory/polaris.yml playbooks/bootstrap-redhat.yml -u bootstrap-user
```

Run Polaris:

```bash
ansible-playbook -i inventory/polaris.yml playbooks/polaris.yml
```

For lab-only hostnames such as `gitops.local`, keep
`polaris_traefik_tls_mode: "selfsigned"`.

## Wazuh

The single-node Wazuh playbook uses these environment variables:

- `TF_VAR_wazuh_ip`
- `TF_VAR_ssh_user`
- `TF_VAR_name_prefix`
- `WAZUH_NODE_NAME`
- `WAZUH_API_USER`
- `WAZUH_API_PASS`
- `WAZUH_DASH_USER`
- `WAZUH_DASH_PASS`

Run:

```bash
cd ansible
ansible-playbook -i inventory/empty.yml playbooks/wazuh-single.yml
```

## Validation

```bash
cd terraform/proxmox
terraform fmt -check -recursive
terraform validate
```

```bash
cd ansible
ansible-lint playbooks/*.yml
ansible-lint inventory/*.yml
ansible-playbook --syntax-check playbooks/k3s.yml -i inventory/k3s.yml
ansible-playbook --syntax-check playbooks/polaris.yml -i inventory/polaris.yml
ansible-playbook --syntax-check playbooks/wazuh-single.yml -i inventory/empty.yml
```

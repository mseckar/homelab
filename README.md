# Homelab

Infrastructure for a Proxmox-backed homelab.

## Layout

```text
terraform/proxmox/   Proxmox VM/LXC provisioning
ansible/inventory/   Dynamic inventory, app vars, group vars
ansible/playbooks/   Bootstrap, updates, K3s, Polaris, Wazuh, apps
kubernetes/          Flux-managed manifests
```

## Setup

```bash
cd ansible
ansible-galaxy collection install -r collections/requirements.yml -p collections

export HOME=/tmp
export ANSIBLE_CONFIG=$PWD/ansible.cfg
export ANSIBLE_LOCAL_TEMP=/tmp/.ansible/tmp
export XDG_CACHE_HOME=/tmp/.cache
export ANSIBLE_COLLECTIONS_PATH=$PWD/collections
export ANSIBLE_ROLES_PATH=$PWD/roles:$PWD/.deps/wazuh-ansible/roles/wazuh
```

Requirements: Terraform `>= 1.6.0`, Ansible, SSH access to target hosts, and a
Proxmox API token with guest management permissions.

## Terraform

```bash
cd terraform/proxmox
cp terraform.tfvars.example terraform.tfvars
# edit terraform.tfvars
terraform init
terraform fmt -check -recursive
terraform plan
terraform apply
```

Terraform VM definitions are the source of truth for Ansible host addresses.
After changing VM definitions or outputs, run `terraform apply` so state includes
fresh inventory data.

## Inventory

Dynamic inventory comes from [ansible/inventory/terraform.py](ansible/inventory/terraform.py),
which reads Terraform output `ansible_vms`.

```bash
cd ansible
ansible-inventory -i inventory/terraform.py --graph
```

Generated groups:

- `all_vms`
- one group per VM key, such as `polaris` or `satisfactory`
- tag groups, such as `tag_podman`, `tag_game`, or `tag_kubernetes`

App inventories layer vars on top of Terraform-discovered hosts:

```bash
ansible-playbook -i inventory/terraform.py playbooks/github-runner.yml
ansible-playbook -i inventory/terraform.py playbooks/polaris.yml
ansible-playbook -i inventory/terraform.py playbooks/satisfactory.yml
```

## Updates

```bash
cd ansible
ansible-playbook -i inventory/terraform.py playbooks/system-update.yml --limit all_vms
```

The update playbook upgrades Red Hat-family VMs with `dnf`, runs one host at a
time by default, and reboots only when a newer installed kernel is not running.

## Bootstrap

```bash
cd ansible
ansible-playbook -i inventory/terraform.py playbooks/bootstrap-redhat.yml --limit HOST_OR_GROUP -u bootstrap-user
```

The bootstrap playbook installs baseline packages, creates the `ansible` user,
installs the SSH key tagged `ansible`, and enables passwordless sudo.

## GitHub Runner

The GitHub runner VM is provisioned from the Terraform `github-runner` VM key,
which appears in Ansible as the `github_runner` group.

```bash
cd ansible
cp inventory/group_vars/github_runner/secrets.example.yml inventory/group_vars/github_runner/secrets.yml
# edit github_runner_url and github_runner_token
ansible-playbook -i inventory/terraform.py playbooks/github-runner.yml
```

The registration token is required only for the first run, before
`/opt/github-runner/.runner` exists. The playbook installs Podman, Buildah, and
Skopeo for rootless container builds without exposing a Docker socket. It also
installs the Docker-compatible Podman wrapper so Docker-based GitHub Actions can
run containers on the runner VM.

## K3s

K3s servers come from Terraform VMs tagged `kubernetes`. K3s vars live under
[ansible/inventory/group_vars/k3s_cluster](ansible/inventory/group_vars/k3s_cluster).

```bash
cd ansible
ansible-playbook -i inventory/terraform.py playbooks/k3s.yml
```

Fetch kubeconfig:

```bash
mkdir -p ~/.kube
K3S_HOST="$(ansible-inventory -i inventory/terraform.py --list | python3 -c 'import json,sys; i=json.load(sys.stdin); h=i[\"server\"][\"hosts\"][0]; print(i[\"_meta\"][\"hostvars\"][h][\"ansible_host\"])')"
ssh "ansible@${K3S_HOST}" 'sudo cat /etc/rancher/k3s/k3s.yaml' \
  | sed "s/127.0.0.1/${K3S_HOST}/g" > ~/.kube/polaris-k3s.yaml
chmod 600 ~/.kube/polaris-k3s.yaml
export KUBECONFIG=~/.kube/polaris-k3s.yaml
```

Bootstrap Flux:

```bash
export GITHUB_TOKEN='<github-token>'
flux bootstrap github \
  --owner=mseckar \
  --repository=homelab \
  --branch=main \
  --path=kubernetes \
  --personal
```

## Polaris

```bash
cd ansible
cp inventory/group_vars/polaris/secrets.example.yml inventory/group_vars/polaris/secrets.yml
ansible-playbook -i inventory/terraform.py playbooks/polaris.yml
```

For lab-only hostnames such as `gitops.local`, keep
`polaris_traefik_tls_mode: "selfsigned"`.

## OpenBao Secrets

Polaris provides OpenBao at `https://bao.gitops.local`; K3s uses External Secrets
Operator manifests under `kubernetes/openbao/`.

Minimum bootstrap flow:

```bash
podman exec openbao bao operator init -key-shares=1 -key-threshold=1
podman exec openbao bao operator unseal '<unseal-key>'
podman exec openbao env BAO_TOKEN='<root-token>' bao secrets enable -path=secret kv-v2
kubectl -n external-secrets create secret generic openbao-token --from-literal=token='<external-secrets-token>'
```

Use [kubernetes/openbao/external-secret.example.yml](kubernetes/openbao/external-secret.example.yml)
as the app secret pattern.

## Wazuh

```bash
cd ansible
ansible-playbook -i inventory/empty.yml playbooks/wazuh-single.yml
```

Required environment variables are documented in [ansible/playbooks/wazuh-single.yml](ansible/playbooks/wazuh-single.yml).

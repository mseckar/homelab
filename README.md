# Homelab

Provision a Proxmox lab with Terraform and Ansible. **Polaris** provides LAN DNS, HTTPS, sign-in and password storage. Add home automation, CI, monitoring, a game server or Kubernetes as needed.

[Overview](#overview) · [Day 0 — Build the lab](#day-0) · [Day 1 — Run the lab](#day-1) · [Service guides](#service-guides)

## Overview

Each server has one private YAML file. In the example zone, `polaris.yaml` defines the VM, the Ansible group `polaris` and the DNS name `polaris.home.example.com`.

```mermaid
flowchart LR
    accTitle: Homelab infrastructure
    accDescr: Terraform provisions Proxmox guests and manages records in Technitium. Ansible configures six guest roles. Flux manages Kepler controllers, secrets, certificate issuers and apps.
    files["Server YAML"] --> vms["Terraform<br/>Proxmox"]
    files --> dns["Terraform<br/>DNS"]
    vms -->|VMs and IPs| ans["Ansible"]
    subgraph pve["Proxmox VE · Cloud-init guests"]
        polaris["<b>Polaris</b><br/>Technitium · Traefik<br/>Authentik · Vaultwarden"]
        hadar["<b>Hadar</b><br/>Home Assistant · Matter Hub · OpenVPN"]
        game["<b>Satisfactory</b><br/>Dedicated game server"]
        runner["<b>GitHub runner</b><br/>Actions · Rootless Podman"]
        wazuh["<b>Wazuh</b><br/>Indexer · Manager · Dashboard"]
        kepler["<b>Kepler</b><br/>K3s · Cilium · Hubble<br/>Traefik · Flux · cert-manager · External Secrets<br/>AFFiNE · LiteLLM · Lens"]
    end
    dns -->|A · PTR · CNAME| polaris
    ans --> polaris & hadar & game & runner & wazuh & kepler
    flux["Flux · main"] -.->|kubernetes/| kepler
    classDef control fill:#16324f,stroke:#42668a,color:#fff
    classDef core fill:#ccfbf1,stroke:#0d9488,color:#134e4a
    classDef guest fill:#e0f2fe,stroke:#0284c7,color:#0c4a6e
    class files,vms,dns,ans,flux control
    class polaris core
    class hadar,game,runner,wazuh,kepler guest
    style pve fill:transparent,stroke:#94a3b8
```

| Change | Edit | What applies it |
| --- | --- | --- |
| VM resources, IPs, DNS names | [`terraform/servers/`](terraform/servers/) | [Two Terraform roots](docs/terraform.md) with separate state |
| Guest OS, Podman Compose and systemd | [Group variables](ansible/inventory/group_vars/), [roles](ansible/roles/) | [Ansible playbooks](ansible/playbooks/) using [VM IPs from Terraform](ansible/inventory/terraform.py) |
| Kepler Flux bootstrap | [Kepler sync root](kubernetes/clusters/kepler/) | [Bootstrap with kubectl](docs/kepler.md#bootstrap-flux), then Flux syncs from `main` |
| Kepler certificates and secrets | [Infrastructure manifests](kubernetes/infrastructure/) | Flux and External Secrets after [Vaultwarden bootstrap](docs/kepler.md#connect-vaultwarden-and-issue-lan-certificates) |

## Day 0

**Deploy Polaris first.** Ansible connects by IP, so it can configure Technitium before Terraform publishes the first DNS record.

```mermaid
sequenceDiagram
    accTitle: First deployment and DNS cutover
    participant C as Controller
    participant P as Proxmox
    participant VM as Polaris
    participant D as Technitium
    Note over C,VM: Keep the existing resolver online
    C->>P: make apply-vms
    P->>VM: Clone template and assign static IP
    C->>VM: Bootstrap by IP and deploy Polaris
    VM->>D: Start DNS and configure zones, key and permissions
    C->>D: make apply-dns
    C->>D: Check forward, reverse and external DNS
    C->>VM: Check HTTPS routes
    Note over C,D: Switch DHCP only after checks pass
```

### Fresh hardware

- **Proxmox** — [Install Proxmox VE](https://www.proxmox.com/en/products/proxmox-virtual-environment/get-started). Configure storage, a LAN bridge, DNS and an [API token](https://pve.proxmox.com/pve-docs/pveum.1.html#pveum_tokens) for cloning and managing guests.
- **Template** — Prepare a CentOS Stream 9 [cloud-init template](https://pve.proxmox.com/pve-docs/qm.1.html#qm_cloud_init) with the QEMU guest agent, OS disk on `scsi0` and cloud-init on `ide2`. [Defaults](terraform/proxmox/main.tf) are `centos9-cloudinit`, `local-lvm` and `vmbr0`.
- **Controller** — Install Git, GNU Make, [Terraform ≥ 1.7](terraform/proxmox/versions.tf), Python 3, Ansible, `dig` and `curl`. Allow HTTPS to Proxmox and SSH to guests.

Start at the repository root. Run the Bash commands in order and replace example IPs and domains.

### Create Polaris

```bash
umask 077
cd terraform
cp -n proxmox/terraform.tfvars.example proxmox/terraform.tfvars
cp -n dns/terraform.tfvars.example dns/terraform.tfvars
cp -n servers/polaris.yaml.example servers/polaris.yaml
```

Edit the private copies.

| File | Settings |
| --- | --- |
| [`proxmox/terraform.tfvars`](terraform/proxmox/terraform.tfvars.example) | API URL, token, node, gateway and `vm_prefix`. Point `dns_servers` at the existing resolver. Add the public key for `~/.ssh/ansible` to `ssh_public_keys` with the comment `ansible`. |
| [`servers/polaris.yaml`](terraform/servers/polaris.yaml.example) | Static IP, CPU, RAM and disk size. Set `dns.aliases` to `[dns, auth, vault]`. Optional `vm.app_disk` adds a data disk in GiB. |
| [`dns/terraform.tfvars`](terraform/dns/terraform.tfvars.example) | Polaris IP, forward zone, reverse zone and key name. Keep trailing dots. Remove `key_secret` because [file values override environment variables](https://developer.hashicorp.com/terraform/language/values/variables#assign-values-to-variables). |

Approve only the Polaris VM.

```bash
make init-vms
make validate-vms
make plan-vms
make apply-vms
```

### Bootstrap

Wait for cloud-init. Use your `ssh_user` (default `admin`) with passwordless sudo. [Bootstrap](ansible/roles/bootstrap/tasks/account.yml) creates the `ansible` account for later runs.

```bash
cd ../ansible
ansible-galaxy install -r requirements.yml
chmod +x inventory/terraform.py
ansible-inventory --graph
ansible-playbook playbooks/bootstrap-redhat.yml --limit polaris -u admin
```

If you added an [application disk](ansible/roles/bootstrap/tasks/app-disk.yml), verify `findmnt --mountpoint /srv/polaris` **on Polaris** before staging files. For existing data, follow the [disk migration guide](utils/appdisk-migration/README.md).

### Deploy Polaris

```bash
cp -n inventory/group_vars/polaris/{secrets.example.yml,secrets.yml}
cp -n roles/polaris/files/{dynamic.example.yml,dynamic.yml}
```

1. **Routes** — In [`secrets.yml`](ansible/inventory/group_vars/polaris/secrets.example.yml), assign `dns`, `auth` and `vault` to Technitium, Authentik and Vaultwarden. Use full hostnames under a domain you control. Set [`dynamic.yml`](ansible/roles/polaris/files/dynamic.example.yml) to `http: {}` unless you need extra routes.
2. **Credentials** — Set the ACME email, Cloudflare token (DNS Edit and Zone Read) and [service passwords and hashes](docs/polaris.md#before-cutover).
3. **DNS updates** — Uncomment [`polaris_terraform_dns`](docs/terraform.md#day-0-bootstrap). Match Terraform’s zones and key name. Set the controller IP. Store a random 32-byte TSIG secret outside Polaris. Export its Base64 value privately as `TF_VAR_key_secret` for both tools.
4. **Backups** — Create an [rclone remote](https://rclone.org/commands/rclone_config/) matching the [backup settings](ansible/inventory/group_vars/polaris/main.yml). On Polaris, place its root-only config at `/srv/polaris/config/vaultwarden-backup/rclone/rclone.conf`. [Deployment requires it](ansible/roles/polaris/tasks/validate.yml).

```bash
ansible-playbook playbooks/polaris.yml --limit polaris
```

### Publish and verify DNS

Once Ansible [configures Technitium](ansible/roles/polaris/tasks/technitium.yml), publish the records. [Import matching records](docs/terraform.md#apply-records) if the zones already contain them.

```bash
cd ../terraform
make init-dns
make validate-dns
# Import here if needed.
make plan-dns
make apply-dns
```

Test from the LAN. `--resolve` sends HTTPS requests directly to Polaris before cutover.

```bash
ip=192.0.2.90
zone=home.example.com
dig @"$ip" "polaris.$zone" A +short
dig @"$ip" -x "$ip" +short
dig @"$ip" example.org A +tcp +short
for app in dns auth vault; do
  host="$app.$zone"
  dig @"$ip" "$host" A +short
  curl --resolve "$host:443:$ip" -sS -o /dev/null -w "$host %{http_code}\n" "https://$host/"
done
```

**Switch DHCP to Polaris only after these checks pass.**

- Local names resolve to Polaris. Its IP resolves back to `polaris.home.example.com`.
- External DNS works over TCP.
- All three HTTPS routes have trusted certificates and return the expected page or redirect.

## Day 1

### Add a VM

From the repository root, copy the [Satisfactory example](terraform/servers/satisfactory.yaml.example).

```bash
cd terraform
(umask 077 && cp -n servers/satisfactory.yaml.example servers/satisfactory.yaml)
```

Set an unused IP, enable the VM and point it at Polaris. Keep the existing sizing and tags.

```yaml
ip: 192.0.2.100
vm:
  enabled: true
  cpu: 6
  ram: 12288
  disk: 100
  dns_servers: 192.0.2.90
  tags: [podman, game]
dns: {}  # A and PTR records
```

Review [player limits and storage](ansible/inventory/group_vars/satisfactory/main.yml). Export `TF_VAR_key_secret` again in a new shell.

```bash
make plan
make apply
# Wait for cloud-init.
cd ../ansible
ansible-inventory --graph
ansible-playbook playbooks/bootstrap-redhat.yml --limit satisfactory -u admin
ansible-playbook playbooks/satisfactory.yml --limit satisfactory
```

Check that `satisfactory.home.example.com` resolves to the new IP and connect on [port 7777](ansible/roles/satisfactory/tasks/main.yml).

The [Makefile](terraform/Makefile) applies VMs before DNS. A DNS failure leaves VM changes intact. Fix the cause and retry `make plan-dns` and `make apply-dns`.

### Service guides

VM keys and tags become [inventory groups](ansible/inventory/terraform.py) with punctuation replaced by underscores. Run playbooks from `ansible/`. Add `--ask-vault-pass` for encrypted variables.

| Workload | Deployment |
| --- | --- |
| [Polaris](docs/polaris.md) | [Deploy and verify](docs/polaris.md#deploy-and-verify) |
| [AFFiNE](kubernetes/apps/affine/README.md) | Stage Kepler storage and [restore PostgreSQL, config and uploads](utils/affine/README.md) before enabling the app. |
| [LiteLLM and Lens](kubernetes/apps/litellm/README.md) | Configure DNS, Authentik and Vaultwarden, then add models in LiteLLM. |
| [Satisfactory](ansible/playbooks/satisfactory.yml) | [Provision and deploy the game server](#add-a-vm). |
| [Hadar](docs/hadar.md) | Enable the VM. Set `hadar_matter_enabled: false` until Home Assistant onboarding finishes. |
| [GitHub runner](ansible/playbooks/github-runner.yml) | Set the [GitHub URL and registration token](ansible/inventory/group_vars/github_runner/secrets.example.yml). Use `--limit github_runner`. |
| [Wazuh](docs/wazuh.md) | Tag `wazuh` with `aio`. Install the upstream playbook, deploy the manager, then [install agents](docs/wazuh.md#deploy-agents) on guests tagged `agents`. |
| [Kepler](docs/kepler.md) | Tag `kepler` with `server`. [Install K3s with Cilium](docs/kepler.md#start-k3s), [verify networking](docs/kepler.md#verify-cilium-and-hubble), then [bootstrap Flux](docs/kepler.md#bootstrap-flux). Supply the [Vaultwarden credentials](docs/kepler.md#bootstrap-credentials) once. |

### Make a change

[Run local checks](docs/terraform.md#local-checks) before deploying.

| Task | Directory | Action |
| --- | --- | --- |
| Resize a VM | `terraform/` | Edit `vm` in the server YAML. Run `make plan-vms` then `make apply-vms`. |
| Grow an application disk | `terraform/` then `ansible/` | Verify a backup, increase `vm.app_disk` and review `make plan-vms` for an in-place `scsi1` resize before `make apply-vms`. Run `ansible-playbook playbooks/bootstrap-redhat.yml --limit kepler --tags bootstrap_grow` (replace `kepler` with the VM key). Verify `df -h /srv/kepler` on the guest. |
| Add a DNS alias | `terraform/` | Append a label to `dns.aliases`. Run `make plan-dns` then `make apply-dns`. |
| Change an IP | `terraform/` | Edit the server IP. Review both roots with `make plan`, then run `make apply`. |
| Update a service | `ansible/` | Edit group variables or review a [Renovate](renovate.json) image update. Rerun its playbook with `--limit`. |
| Repair DNS permissions | `ansible/` | `ansible-playbook playbooks/polaris.yml --limit polaris --tags polaris_dns` |
| Patch a guest | `ansible/` | `ansible-playbook playbooks/system-update.yml --limit polaris` can reboot the VM. |
| Deploy a Kepler app | [Manifest, Helm and operator examples](kubernetes/examples/) | [Copy an example into `kubernetes/apps/`, configure LAN DNS for web apps and verify deployment](kubernetes/apps/README.md). |
| Update Kepler controllers | `kubernetes/` | Review the [chart versions](kubernetes/infrastructure/controllers/charts.yaml), merge to `main` and [verify](docs/kepler.md#install-the-controllers). |

> [!IMPORTANT]
> Keep both Terraform states, private inputs and service backups outside Git. Keep an independent DNS resolver for recovery. A full Polaris restart interrupts DNS. A [Hadar backup](docs/hadar.md#upgrades-and-backups) briefly stops Home Assistant.

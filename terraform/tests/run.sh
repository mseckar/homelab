#!/usr/bin/env bash
# Copy only examples and public configuration. No real state, credentials or hosts.
set -euo pipefail
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/servers"
for file in servers/*.yaml.example; do
    cp "$file" "$work/${file%.example}"
done
for root in proxmox dns; do
    dir="$work/$root"
    mkdir -p "$dir/tests"
    cp "$root"/{main,providers,variables}.tf "$dir/"
    if [[ $root == proxmox ]]; then
        cp "$root"/{outputs,versions}.tf "$dir/"
    fi
    cp "$root/terraform.tfvars.example" "$dir/terraform.tfvars"
    cp "tests/$root.tftest.hcl" "$dir/tests/"
    terraform -chdir="$dir" init -backend=false -input=false
    terraform -chdir="$dir" validate
    terraform -chdir="$dir" test
done

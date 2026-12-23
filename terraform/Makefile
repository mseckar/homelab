# Keep the two interactive Terraform runs sequential, even with make -j.
.NOTPARALLEL:
.PHONY: help init validate plan apply test
.PHONY: init-vms validate-vms plan-vms apply-vms
.PHONY: init-dns validate-dns plan-dns apply-dns

help:
	@echo "make init     Initialize Proxmox and DNS"
	@echo "make validate Check both configurations"
	@echo "make plan     Preview changes to both roots"
	@echo "make apply    Apply Proxmox first, then DNS, with separate approvals"
	@echo "make test     Run isolated tests with example data"
	@echo "Add -vms or -dns for one root, e.g. make plan-dns"

init: init-vms init-dns
validate: validate-vms validate-dns
plan: plan-vms plan-dns
apply: apply-vms apply-dns

init-vms validate-vms plan-vms apply-vms:
	terraform -chdir=proxmox $(@:-vms=)

init-dns validate-dns plan-dns apply-dns:
	terraform -chdir=dns $(@:-dns=)

test:
	bash tests/run.sh

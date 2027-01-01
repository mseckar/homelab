# Deploy an app on Kepler

The [apps Kustomization](../infrastructure/vaultwarden/apps.yaml) waits for
`issuers`, reads `kepler-variables` in `kepler-system` and substitutes
`${DOMAIN}` across this directory. Merge a folder into `main` to deploy it.
The [examples](../examples/) stay outside the watched path.

Flux [discovers manifests recursively](https://fluxcd.io/flux/components/kustomize/kustomizations/#generating-a-kustomizationyaml-file).
Keep this README when the last app is removed so Git retains the directory.
Leave out `apps/kustomization.yaml`, per-app `flux.yaml`, standalone Helm
values files and drafts. One invalid manifest can block updates for all apps.

## 1. Choose an example

Run commands from the repository root. Start with [Kepler's issuer checks](../../docs/kepler.md#verify-flux-and-certificate-issuers).
Give each app its own namespace. Set `metadata.namespace` explicitly on
namespaced resources. Folder names do not set namespaces.

| Example | What to copy |
| --- | --- |
| [Plain manifests](../examples/deployment/) | A Namespace, Deployment, Service and Traefik Ingress for unprivileged NGINX. The commands below rename it to `hello`. |
| [Helm](../examples/helm/) | Copy the directory to `kubernetes/apps/podinfo/`. The [K3s Helm controller](https://docs.k3s.io/add-ons/helm) reads the `HelmChart` in `kube-system` and installs [podinfo](https://github.com/stefanprodan/podinfo) in `spec.targetNamespace`. Pin the version and put overrides in `spec.valuesContent`. |
| [Operator](../examples/operator/) | Copy the directory to `kubernetes/apps/example-certificate/`. The existing cert-manager controller reconciles a [Certificate](https://cert-manager.io/docs/usage/certificate/) and writes a TLS Secret. This example requests a staging certificate without serving a website. |

For a new operator, install its CRDs and controller under
[`infrastructure/`](../infrastructure/) first. Give that stage a readiness
check and add it to the apps [dependencies](https://fluxcd.io/flux/components/kustomize/kustomizations/#dependencies)
before adding custom resources.

```bash
(
  set -e
  mkdir kubernetes/apps/hello
  cp kubernetes/examples/deployment/*.yaml kubernetes/apps/hello/
  sed -i 's/example-app/hello/g' kubernetes/apps/hello/*.yaml
)
```

For another image, match the container port, probes, Service and writable
paths. Keep the Ingress rule and TLS host identical. Leave the literal
`${DOMAIN}` in Git. Keep credentials out of manifests and substitutions.

For app secrets, allow the namespace in [`vaultwarden-apps`](../infrastructure/vaultwarden/cluster-secret-store.yaml).
Give the bridge account read access to a unique Login named `kepler-<namespace>`.
Create an `ExternalSecret` in that namespace referencing the `ClusterSecretStore`
with `remoteRef.key: item`. Use a template with `mergePolicy: Replace` to select
only required fields. Reserve store and generator writes for Flux and cluster administrators.

## 2. Configure LAN DNS for a web app

If the Terraform zone matches `DOMAIN`, append `hello` to `dns.aliases` in
the private `terraform/servers/kepler.yaml`. Preserve existing aliases.
With [DNS credentials](../../docs/terraform.md#apply-records) available,
review the plan before applying it.

```bash
make -C terraform plan-dns
make -C terraform apply-dns
```

If the zones differ, create the alias in the matching LAN zone. DNS-01 uses
public TXT records and needs no inbound port forwarding.

## 3. Preview and merge

With the Flux CLI installed, preview the whole directory offline. Dry-run
skips Secret lookups. The second command supplies example values locally.

```bash
flux build kustomization apps -n kepler-system --dry-run \
  --path kubernetes/apps \
  --kustomization-file kubernetes/infrastructure/vaultwarden/apps.yaml |
  DOMAIN=lab.example.com ACME_EMAIL=acme@example.com flux envsubst --strict
```

Review and merge the app folder into `main`. Flux handles deployment.
Check that the shared revision matches your merge, then verify the actual
workload and the Certificate [created from the Ingress](https://cert-manager.io/docs/usage/ingress/).

```bash
export KUBECONFIG="$HOME/.kube/kepler.yaml"
kubectl -n kepler-system get kustomization/apps
kubectl -n hello rollout status deployment/hello --timeout=300s
kubectl -n hello get services,ingresses,certificates
kubectl -n hello wait --for=create certificate/hello-tls --timeout=180s
kubectl -n hello wait --for=condition=Ready certificate/hello-tls --timeout=600s
```

For podinfo, also check `kubectl -n kube-system get helmchart podinfo` and
the Deployment in `podinfo`. For the operator example, check
`kubectl -n example-certificate get certificate example-certificate-tls`.

## 4. Verify HTTPS

[Staging certificates](https://letsencrypt.org/docs/staging-environment/)
are untrusted by browsers. Once staging succeeds, change the Ingress
annotation to `letsencrypt-production` and merge. Public certificate names
appear in [Certificate Transparency logs](https://letsencrypt.org/docs/ct-logs/).

Wait for the new revision, confirm the production issuer and check HTTPS
from the LAN. Expect the NGINX welcome page for `hello`.

```bash
kubectl -n hello get certificate hello-tls -o jsonpath='{.spec.issuerRef.name}{"\n"}'
host=$(kubectl -n hello get ingress hello -o jsonpath='{.spec.rules[0].host}')
curl -fsS "https://${host:?Ingress host missing}/"
```

## Remove an app

Back up any persistent data first. Remove the app folder and merge.
Flux [prunes](https://fluxcd.io/flux/components/kustomize/kustomizations/#prune)
managed resources and K3s uninstalls removed Helm charts. The examples
disable pruning on namespaces. Check for remaining volumes and Secrets
before retiring the namespace and removing the Terraform alias.

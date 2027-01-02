# AFFiNE on Kepler

## Day 0 — Setup

1. [Check the source](../../../utils/affine/README.md#before-staging). Match the
   running AFFiNE image and confirm the hostname in [Ingress](ingress.yaml)
   and [Deployment](deployment.yaml). Keep `replicas: 0` and leave LAN DNS unchanged.
2. Check free space on Kepler's [app disk](../../../docs/kepler.md#start-k3s).
   Size the local-path claims before the first merge. Allow for indexes, WAL,
   uploads, Redis and growth. The starting requests are 32 GiB for PostgreSQL
   and 64 GiB for files. Both use the same disk.
3. Reuse the [Authentik client](https://integrations.goauthentik.io/chat-communication-collaboration/affine/).
   The [issuer](secrets.yaml) uses the application slug `affine` and Authentik's
   [default per-provider mode](https://docs.goauthentik.io/add-secure-apps/providers/oauth2/#issuer-mode).
   Verify the strict redirect URI `https://docs.<domain>/oauth/callback` and scopes
   `openid email profile offline_access`. Preserve the issuer, client ID and
   `preferred_username` mapping for [linked accounts](https://github.com/toeverything/AFFiNE/blob/v0.27.5/packages/backend/native/src/runtime/backend_runtime/auth_session/oauth_http.rs).
   Authentik must return `email` and `email_verified: true` for verified users.
4. Populate the Vaultwarden Login **kepler-affine** and grant the bridge read
   access including passwords. PostgreSQL sets both passwords on first initialization.
5. [Preview and merge](../README.md#3-preview-and-merge) this folder and the
   [store allowlist](../../infrastructure/vaultwarden/cluster-secret-store.yaml).
   Wait for both PVCs, the restore pod, PostgreSQL and TLS.

| Login field | Value |
| --- | --- |
| Username | `affine` |
| Password | Output of `openssl rand -hex 32` |
| Hidden `postgres_password` | Separate output of `openssl rand -hex 32` |
| Hidden `oidc_client_id` | Existing Authentik client ID |
| Hidden `oidc_client_secret` | Existing Authentik client secret |

```bash
export KUBECONFIG="$HOME/.kube/kepler.yaml"
kubectl -n affine get externalsecret,pods,pvc,certificate
kubectl -n affine rollout status statefulset/affine-db --timeout=300s
kubectl -n affine wait --for=condition=Ready pod/affine-restore certificate/affine-tls --timeout=600s
```

[Restore and verify the data](../../../utils/affine/README.md#restore-on-kepler)
before enabling the app. In one merge, remove `restore.yaml` and set
`replicas: 1` in [deployment.yaml](deployment.yaml). Keep one replica.
The [Redis sidecar](https://kubernetes.io/docs/concepts/workloads/pods/sidecar-containers/)
listens on loopback. Startup checks the restored key and
[Prisma migration status](https://www.prisma.io/docs/orm/reference/prisma-cli-reference#migrate-status)
before [predeploy](https://github.com/toeverything/AFFiNE/blob/v0.27.5/packages/backend/server/scripts/self-host-predeploy.js).
Plan schema upgrades separately with a tested backup.

## Day 1 — Verify

After Flux applies the new revision, test from the LAN with the Kepler IP.

```bash
kubectl -n affine rollout status deployment/affine --timeout=600s
kubectl -n affine get pods,pvc,ingress
host=$(kubectl -n affine get ingress affine -o jsonpath='{.spec.rules[0].host}')
curl -fsS --resolve "$host:443:${KEPLER_IP:?Set Kepler LAN IP}" "https://$host/info"
```

Confirm the server version. Use a temporary local DNS override for `docs.<domain>`.
Select **Continue with OIDC** and confirm the existing account and workspaces.
Open a recent document, download an old attachment and test sync with a second client.
Once accepted, point the
[LAN alias](../README.md#2-configure-lan-dns-for-a-web-app) at Kepler and verify
a new upload. Keep tested off-host backups of PostgreSQL, config and uploads.

The init container merges [OIDC settings](secrets.yaml) into an in-memory copy
of the restored configuration. Private issuer access is enabled only for
`https://auth.<domain>`. After rotating OIDC credentials, wait for the
ExternalSecret to refresh and restart the Deployment to regenerate this file.

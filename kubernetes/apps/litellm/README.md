# LiteLLM and Lens

## Day 0 — Setup

1. Add `llm` and `lens` to Kepler’s [LAN DNS aliases](../README.md#2-configure-lan-dns-for-a-web-app).
2. In `auth.<domain>`, create a confidential [OIDC client](https://docs.litellm.ai/docs/proxy/admin_ui_sso)
   with redirect URI `https://llm.<domain>/sso/callback` and scopes `openid profile email`.

### Vaultwarden Login

Create **`kepler-litellm`** with the Authentik client ID as username and
client secret as password. Grant the Kepler bridge account read access including passwords.

Run `openssl rand -hex 32` separately for each [hidden field](secrets.yaml).
Prefix only `master_key` and `salt_key` with `sk-`.

- LiteLLM — `master_key`, `salt_key`
- PostgreSQL — `postgres_password`, `writer_password`
- Lens — `lens_admin_token`, `lens_gateway_secret`, `lens_service_token`

Keep `salt_key` stable. It encrypts saved provider credentials.

## Day 1 — First use

After [Flux syncs the apps](../README.md#3-preview-and-merge), check that the pods and certificate are ready and all three PVCs are bound.

```bash
kubectl -n litellm get pods,certificates,pvc
```

Sign in at `https://llm.<domain>/fallback/login` with `admin` and `master_key`.
Open **Models + Endpoints → Add Model**.

- **OpenAI** — Select OpenAI and enter your API key.
- **[Venice](https://docs.venice.ai/guides/getting-started/openai-migration)** — Select OpenAI-Compatible Chat Completions, set `https://api.venice.ai/api/v1` as the API base and use your Venice key with `openai/default`.
- **[ChatGPT Subscription](https://docs.litellm.ai/docs/providers/chatgpt#sign-in-before-starting-the-proxy)** — Enable device code login and run this before adding a `chatgpt/` model.

```bash
kubectl -n litellm exec -it deployment/litellm -c proxy -- \
  python -c 'from litellm.llms.chatgpt.authenticator import Authenticator; Authenticator().get_access_token()'
```

Test the model, then give each client a scoped virtual key and the API base `https://llm.<domain>/v1`.
Open **Lens** in LiteLLM and verify a [test trace](https://docs.litellm.ai/docs/proxy/lens/coding-agents).

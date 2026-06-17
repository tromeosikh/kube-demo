# Secrets via Vault + External Secrets Operator

DB credentials live in **Vault** and are pulled into the cluster by the **External Secrets
Operator (ESO)**. ESO authenticates to Vault with its **own ServiceAccount token** via Vault's
**Kubernetes auth** method — there is **no static Vault token** in the cluster or this repo.
This is the same auth model you use against a real external Vault in production.

The DB `StatefulSet` and app `Deployment` are unchanged — they still read a native K8s
`Secret` via `secretKeyRef`. Only the two `Secret` templates are `ExternalSecret`s, which ESO
reconciles into native `Secret`s of the same name and keys.

## Run it locally (Docker Desktop Kubernetes)

From the repo root:

```powershell
# 1. Start + seed Vault (writes the creds to KV v2 at secret/kube-demo/db)
docker compose -f vault/docker-compose.yaml up -d

# 2. Install ESO + configure Vault Kubernetes auth (once per cluster)
.\vault\setup.ps1            # or: ./vault/setup.sh

# 3. Deploy the charts
helm upgrade --install kube-demo-db  helm/database
helm upgrade --install kube-demo-app helm/application
```

Verify the store is wired up and the secret was pulled from Vault (prints `bookkeeper`):

```powershell
kubectl get clustersecretstore vault-backend     # STATUS should be Valid
kubectl get secret books-db-secret -n kube-demo -o jsonpath="{.data.db-username}" | % { [Text.Encoding]::UTF8.GetString([Convert]::FromBase64String($_)) }
```

## Changing a secret

Update it in Vault — no redeploy. ESO re-syncs within `refreshInterval` (1h), or immediately
if you delete the managed `Secret`.

```powershell
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root vault-dev `
  vault kv put secret/kube-demo/db db-username=bookkeeper db-password=NEWPASS db-root-password=NEWPASS
```

## Production

The in-cluster wiring is already production-shaped. To point at a real external Vault, change
only two things in `vault/k8s/secret-store.yaml`:

1. set `server:` to your Vault's `https://…` URL, and
2. uncomment the `caProvider` block to pin its CA.

Then run the same Vault config as `setup.ps1` (enable Kubernetes auth + the `external-secrets`
policy and role) against your production Vault, using its real API server host and CA. The dev
bits — the Docker `vault-dev` server and the seed credentials in `docker-compose.yaml` — are
local bootstrap only; never put real secrets there.

## Tear down

```powershell
helm uninstall kube-demo-app; helm uninstall kube-demo-db
kubectl delete -f vault/k8s/secret-store.yaml
helm uninstall external-secrets -n external-secrets
docker compose -f vault/docker-compose.yaml down
```
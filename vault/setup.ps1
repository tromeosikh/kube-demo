# Install the External Secrets Operator and wire it to Vault via Kubernetes auth.
# ESO authenticates with its own ServiceAccount token — no static Vault token anywhere.
#
# Prerequisite: Vault is running and seeded:
#   docker compose -f vault/docker-compose.yaml up -d
#
# Run from the repo root:  .\vault\setup.ps1
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

Write-Host "==> Installing the External Secrets Operator (namespace: external-secrets)" -ForegroundColor Cyan
helm repo add external-secrets https://charts.external-secrets.io
helm repo update external-secrets
helm upgrade --install external-secrets external-secrets/external-secrets `
  --namespace external-secrets --create-namespace --wait

Write-Host "==> Applying the ClusterSecretStore + RBAC" -ForegroundColor Cyan
kubectl apply -f "$here/k8s/secret-store.yaml"

# The cluster CA (plaintext PEM) that Vault uses to trust the Kubernetes API server.
$caCert = kubectl get configmap kube-root-ca.crt -n external-secrets -o jsonpath='{.data.ca\.crt}'

# Configure Vault's Kubernetes auth + the read-only policy + the role bound to ESO's SA.
# No token_reviewer_jwt: Vault validates logins using the client's own token (allowed by the
# system:auth-delegator binding in secret-store.yaml). Re-running is safe (idempotent).
$vaultScript = @'
set -e
vault auth enable -path=kubernetes kubernetes 2>/dev/null || true
vault write auth/kubernetes/config \
  kubernetes_host="https://kubernetes.docker.internal:6443" \
  kubernetes_ca_cert="$CA_CERT"
vault policy write external-secrets - <<'EOF'
path "secret/data/kube-demo/db" {
  capabilities = ["read"]
}
EOF
vault write auth/kubernetes/role/external-secrets \
  bound_service_account_names=external-secrets \
  bound_service_account_namespaces=external-secrets \
  policies=external-secrets \
  ttl=1h
'@

Write-Host "==> Configuring Vault Kubernetes auth (policy + role)" -ForegroundColor Cyan
docker exec -e VAULT_ADDR=http://127.0.0.1:8200 -e VAULT_TOKEN=root -e CA_CERT="$caCert" `
  vault-dev sh -c $vaultScript

Write-Host ""
Write-Host "Done. The store should report Valid:" -ForegroundColor Green
Write-Host "  kubectl get clustersecretstore vault-backend"
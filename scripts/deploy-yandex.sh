#!/usr/bin/env bash
set -euo pipefail
umask 077

repo_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
cd "$repo_dir"

for tool in tofu yc helm helmfile kubectl curl; do
    command -v "$tool" >/dev/null || { printf 'Missing command: %s\n' "$tool" >&2; exit 1; }
done
helm diff version >/dev/null
: "${DJANGO_SECRET_KEY:?Set DJANGO_SECRET_KEY before deployment}"
: "${TF_VAR_folder_id:?Set TF_VAR_folder_id to the Yandex Cloud folder ID}"
: "${TF_VAR_operator_cidr:?Set TF_VAR_operator_cidr to your public IPv4 CIDR}"

if [ -z "${YC_TOKEN:-}" ]; then
    YC_TOKEN=$(yc iam create-token)
fi
export YC_TOKEN
infra_dir="$repo_dir/infra/yandex"
tofu -chdir="$infra_dir" init
tofu -chdir="$infra_dir" apply "$@"

mkdir -p .local
export KUBECONFIG="$repo_dir/.local/yandex.kubeconfig"
export APP_NAMESPACE="${APP_NAMESPACE:-team-finder}"
env_file="$repo_dir/.local/yandex.env"
printf 'export KUBECONFIG=%q\nexport APP_NAMESPACE=%q\n' "$KUBECONFIG" "$APP_NAMESPACE" > "$env_file"
while read -r env_name output_name; do
    value=$(tofu -chdir="$infra_dir" output -raw "$output_name")
    export "$env_name=$value"
    printf 'export %s=%q\n' "$env_name" "$value" >> "$env_file"
done <<'OUTPUTS'
KUBE_CONTEXT kube_context
YC_FOLDER_ID folder_id
YC_GWIN_NAMESPACE gwin_namespace
YC_GWIN_SERVICE_ACCOUNT_ID gwin_service_account_id
YC_GWIN_SERVICE_ACCOUNT_NAME gwin_service_account_name
YC_ALB_SUBNET_ID alb_subnet_id
YC_ALB_SECURITY_GROUP_ID alb_security_group_id
YC_ALB_IP alb_ip
YC_ALB_GROUP_NAME alb_group_name
YC_FRONTEND_HOST frontend_host
YC_BACKEND_HOST backend_host
OUTPUTS

cluster_id=$(tofu -chdir="$infra_dir" output -raw cluster_id)
yc managed-kubernetes cluster get-credentials "$cluster_id" --external \
    --kubeconfig "$KUBECONFIG" --context-name "$KUBE_CONTEXT" --force
for attempt in {1..18}; do
    if [ -n "$(kubectl --context "$KUBE_CONTEXT" get nodes -o name)" ]; then
        break
    fi
    sleep 10
done
kubectl --context "$KUBE_CONTEXT" wait --for=condition=Ready node --all --timeout=180s
helmfile -e yandex apply --suppress-secrets

kubectl --context "$KUBE_CONTEXT" -n "$APP_NAMESPACE" wait --for=condition=Ready certificate --all --timeout=180s
for attempt in {1..60}; do
    if curl --noproxy "$YC_FRONTEND_HOST" --silent --fail --insecure --max-time 5 \
           --resolve "$YC_FRONTEND_HOST:443:$YC_ALB_IP" "https://$YC_FRONTEND_HOST/admin/login/" --output /dev/null &&
       curl --noproxy "$YC_BACKEND_HOST" --silent --fail --insecure --max-time 5 \
           --resolve "$YC_BACKEND_HOST:443:$YC_ALB_IP" "https://$YC_BACKEND_HOST/admin/login/" --output /dev/null; then
        printf 'HTTPS is ready on %s and %s (%s).\n' "$YC_FRONTEND_HOST" "$YC_BACKEND_HOST" "$YC_ALB_IP"
        kubectl --context "$KUBE_CONTEXT" -n "$APP_NAMESPACE" get ingress
        exit 0
    fi
    sleep 10
done
printf 'The releases are installed, but HTTPS did not become ready through %s.\n' "$YC_ALB_IP" >&2
kubectl --context "$KUBE_CONTEXT" -n "$APP_NAMESPACE" get ingress,certificate
exit 1

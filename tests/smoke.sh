#!/usr/bin/env bash
# shellcheck disable=SC2016 # Single-quoted scripts expand inside the Pod.
set -euo pipefail

if [[ $# -ne 1 ]]; then
  echo "Usage: bash tests/smoke.sh DISPOSABLE_KUBECONFIG" >&2
  exit 2
fi

chart=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
namespace=${VAULTWARDEN_TEST_NAMESPACE:-vaultwarden-chart-smoke}
k() { kubectl --kubeconfig "$1" "${@:2}"; }
kubeconfig=$1
cluster() { k "$kubeconfig" --namespace "$namespace" "$@"; }
release() { helm --kubeconfig "$kubeconfig" --namespace "$namespace" "$@"; }

cluster create namespace "$namespace"
cluster label namespace "$namespace" pod-security.kubernetes.io/enforce=restricted
release upgrade --install vaultwarden "$chart" --set persistence.size=128Mi --wait --timeout 180s
release test vaultwarden --timeout 90s
cluster exec deployment/vaultwarden -- sh -ec 'test "$(id -u)" = 1000; test -s /data/db.sqlite3; echo vaultwarden-smoke >/data/.chart-smoke'

claim_uid=$(cluster get pvc vaultwarden -o jsonpath='{.metadata.uid}')
cluster delete pod --selector app.kubernetes.io/instance=vaultwarden,app.kubernetes.io/name=vaultwarden
cluster rollout status deployment/vaultwarden --timeout=120s
cluster exec deployment/vaultwarden -- grep -Fx vaultwarden-smoke /data/.chart-smoke

release uninstall vaultwarden --wait --timeout 120s
[[ $(cluster get pvc vaultwarden -o jsonpath='{.metadata.uid}') == "$claim_uid" ]]
release upgrade --install vaultwarden "$chart" --set persistence.existingClaim=vaultwarden --wait --timeout 180s
release test vaultwarden --timeout 90s
cluster exec deployment/vaultwarden -- grep -Fx vaultwarden-smoke /data/.chart-smoke
cluster exec deployment/vaultwarden -- /vaultwarden backup
cluster exec deployment/vaultwarden -- sh -ec 'for backup in /data/db_*.sqlite3; do if test -s "$backup"; then exit 0; fi; done; exit 1'
echo "Verified restricted Pod Security, Vaultwarden HTTP health, Pod replacement, retained PVC reattachment, and SQLite backup."

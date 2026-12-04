#!/usr/bin/env bash
# shellcheck disable=SC2054 # Commas separate Helm --set values, not array items.
set -euo pipefail

if [[ $# -ne 3 || ( $2 != guerzon && $2 != gissilabs ) ]]; then
  echo "Usage: bash tests/migrate.sh DISPOSABLE_KUBECONFIG {guerzon|gissilabs} SOURCE_CHART_TGZ" >&2
  exit 2
fi

kubeconfig=$1
source_chart=$2
package=$3
chart=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
namespace="vaultwarden-migrate-$source_chart"
k() { kubectl --kubeconfig "$kubeconfig" --namespace "$namespace" "$@"; }
h() { helm --kubeconfig "$kubeconfig" --namespace "$namespace" "$@"; }

k create namespace "$namespace"
k apply -f - <<'YAML'
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: source-data
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests: {storage: 128Mi}
---
apiVersion: v1
kind: PersistentVolumeClaim
metadata:
  name: restore-data
spec:
  accessModes: [ReadWriteOnce]
  resources:
    requests: {storage: 128Mi}
YAML

if [[ "$source_chart" == guerzon ]]; then
  uid=1000
  source_args=(--set resourceType=Deployment
    --set storage.existingVolumeClaim.claimName=source-data,storage.existingVolumeClaim.dataPath=/data
    --set domain=http://localhost:8080
    --set securityContext.runAsUser=1000,securityContext.runAsGroup=1000,podSecurityContext.fsGroup=1000
    --set service.port=8080)
else
  uid=65534
  source_args=(--set persistence.enabled=true,persistence.existingClaim=source-data
    --set vaultwarden.domain=http://localhost:8080)
fi

h install source "$package" --set fullnameOverride=source "${source_args[@]}" --wait --timeout 240s
[[ $(k get deployment source -o jsonpath='{.spec.template.spec.volumes[?(@.persistentVolumeClaim.claimName=="source-data")].persistentVolumeClaim.claimName}') == source-data ]]
origin_claim=$(k get pvc source-data -o jsonpath='{.metadata.uid}')

cat <<YAML | k apply -f -
apiVersion: v1
kind: Pod
metadata: {name: fixture}
spec:
  restartPolicy: Never
  automountServiceAccountToken: false
  securityContext: {runAsUser: $uid, runAsGroup: $uid, fsGroup: $uid}
  containers:
    - name: fixture
      image: python:3.12-alpine
      command: ["sleep", "1200"]
      volumeMounts:
        - {name: source, mountPath: /source}
        - {name: restore, mountPath: /restore}
  volumes:
    - name: source
      persistentVolumeClaim: {claimName: source-data}
    - name: restore
      persistentVolumeClaim: {claimName: restore-data}
YAML
k wait --for=condition=Ready pod/fixture --timeout=180s
k exec -i fixture -- python3 - <<'PY'
import sqlite3
from pathlib import Path

source = Path("/source")
assert (source / "db.sqlite3").stat().st_size > 0
assert (source / "rsa_key.pem").stat().st_size > 0
with sqlite3.connect(source / "db.sqlite3") as db:
    db.execute("CREATE TABLE chart_migration_fixture (text TEXT NOT NULL)")
    db.execute("INSERT INTO chart_migration_fixture VALUES ('verified-record')")
(source / "attachments" / "migration-fixture").mkdir(parents=True, exist_ok=True)
(source / "attachments" / "migration-fixture" / "sample.txt").write_text("verified-attachment")
PY
k exec deployment/source -- /vaultwarden backup
key_hash=$(k exec fixture -- sha256sum /source/rsa_key.pem | cut -d ' ' -f 1)

k scale deployment/source --replicas=0
k wait --for=delete pod -l app.kubernetes.io/instance=source --timeout=120s
k exec -i fixture -- python3 - <<'PY'
import shutil
import sqlite3
from pathlib import Path

source, target = Path("/source"), Path("/restore")
backups = sorted(source.glob("db_*.sqlite3"))
assert backups, "No upstream SQLite backup was created"
with sqlite3.connect(f"file:{backups[-1]}?mode=ro", uri=True) as backup:
    assert backup.execute("PRAGMA integrity_check").fetchone() == ("ok",)
    assert backup.execute("SELECT text FROM chart_migration_fixture").fetchone() == ("verified-record",)
shutil.copy2(backups[-1], target / "db.sqlite3")
shutil.copy2(source / "rsa_key.pem", target / "rsa_key.pem")
shutil.copytree(source / "attachments", target / "attachments")
PY

for scenario in migrated restored; do
  claim=source-data
  if [[ "$scenario" == restored ]]; then claim=restore-data; fi
  h upgrade --install "$scenario" "$chart" \
    --set "fullnameOverride=$scenario,persistence.existingClaim=$claim" \
    --set "podSecurityContext.runAsUser=$uid,podSecurityContext.runAsGroup=$uid,podSecurityContext.fsGroup=$uid" \
    --wait --timeout 180s
  h test "$scenario" --timeout 90s
  check_path=/source
  if [[ "$scenario" == restored ]]; then check_path=/restore; fi
  k exec -i fixture -- python3 - "$check_path" "$key_hash" <<'PY'
import hashlib
import sqlite3
import sys
from pathlib import Path

root = Path(sys.argv[1])
with sqlite3.connect(f"file:{root / 'db.sqlite3'}?mode=ro", uri=True) as db:
    assert db.execute("SELECT text FROM chart_migration_fixture").fetchone() == ("verified-record",)
assert (root / "attachments" / "migration-fixture" / "sample.txt").read_text() == "verified-attachment"
assert hashlib.sha256((root / "rsa_key.pem").read_bytes()).hexdigest() == sys.argv[2]
PY
done
[[ $(k get pvc source-data -o jsonpath='{.metadata.uid}') == "$origin_claim" ]]
echo "$source_chart: verified existing-PVC cutover and independent restore with SQLite record, fixture attachment, signing key, and HTTP health."

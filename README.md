<p align="center">
  <img src="https://pen-pal.github.io/vaultwarden-helm/chart-icon.png" width="96" height="96" alt="">
</p>

<h1 align="center">vaultwarden-helm</h1>

<p align="center">
  A secure-by-default Helm chart for running <a href="https://github.com/dani-garcia/vaultwarden">Vaultwarden</a>, the Bitwarden-compatible password manager, on Kubernetes.
</p>

<p align="center">
  <a href="https://artifacthub.io/packages/helm/vaultwarden-chart/vaultwarden-helm"><img src="https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/vaultwarden-chart" alt="Artifact Hub"></a>
  <a href="https://github.com/pen-pal/vaultwarden-helm/releases"><img src="https://img.shields.io/github/v/release/pen-pal/vaultwarden-helm?filter=chart-v*&label=chart" alt="Latest chart release"></a>
  <a href="https://github.com/dani-garcia/vaultwarden/releases"><img src="https://img.shields.io/badge/dynamic/yaml?url=https%3A%2F%2Fraw.githubusercontent.com%2Fpen-pal%2Fvaultwarden-helm%2Fmain%2FChart.yaml&query=%24.appVersion&label=vaultwarden" alt="Vaultwarden version"></a>
  <a href="https://github.com/pen-pal/vaultwarden-helm/actions/workflows/validate.yaml"><img src="https://github.com/pen-pal/vaultwarden-helm/actions/workflows/validate.yaml/badge.svg" alt="Validation"></a>
  <a href="https://github.com/pen-pal/vaultwarden-helm/actions/workflows/security.yaml"><img src="https://github.com/pen-pal/vaultwarden-helm/actions/workflows/security.yaml/badge.svg" alt="Security"></a>
  <a href="https://github.com/pen-pal/vaultwarden-helm/blob/main/LICENSE"><img src="https://img.shields.io/github/license/pen-pal/vaultwarden-helm" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://pen-pal.github.io/vaultwarden-helm/">Website</a> ·
  <a href="https://pen-pal.github.io/vaultwarden-helm/values.html">Values reference</a> ·
  <a href="https://github.com/pen-pal/vaultwarden-helm/blob/main/CONFIGURATION.md">Configuration guide</a> ·
  <a href="https://github.com/pen-pal/vaultwarden-helm/blob/main/MIGRATING.md">Migration guide</a> ·
  <a href="https://github.com/pen-pal/vaultwarden-helm/blob/main/CHANGELOG.md">Changelog</a>
</p>

## Features

- **Secure defaults:** non-root, read-only root filesystem, all capabilities dropped, `RuntimeDefault` seccomp, no service-account token, public signups disabled. Passes the Kubernetes `restricted` Pod Security Standard.
- **Data you keep:** SQLite on a PVC that survives `helm uninstall`, a `Recreate` rollout so only one Pod ever writes to it, and support for reattaching an existing claim.
- **Bring your own services:** external PostgreSQL or MySQL/MariaDB, SMTP and the admin token, all read from existing Kubernetes Secrets. The chart never stores credentials in values.
- **HTTPS your way:** a standard Ingress or a Gateway API `HTTPRoute`, plus an optional NetworkPolicy.
- **Validated values:** a JSON schema rejects typos and unsafe combinations before anything reaches the cluster, and is the source of the [searchable values reference](https://pen-pal.github.io/vaultwarden-helm/values.html).
- **Verifiable releases:** signed Helm provenance and cosign-signed OCI artifacts, built by pinned, scanned CI.
- **Tested migrations:** documented cutover from the Guerzon and Gissilabs charts with a rollback path.

## Quick start

You need Helm 3.8+ or 4, a Kubernetes 1.30+ namespace, and a default StorageClass (or an existing PVC: add `--set persistence.existingClaim=CLAIM_NAME`).

```sh
helm repo add vaultwarden-chart https://pen-pal.github.io/vaultwarden-helm/
helm repo update vaultwarden-chart

helm upgrade --install vaultwarden vaultwarden-chart/vaultwarden-helm \
  --namespace vaultwarden --create-namespace --wait --timeout 5m

helm test vaultwarden --namespace vaultwarden
kubectl --namespace vaultwarden port-forward svc/vaultwarden 8080:80
```

Open [localhost:8080](http://localhost:8080) while the port forward runs. In production, pin the chart with `--version` and keep your overrides in a values file.

Releases after `0.2.5` are also published as OCI artifacts, so you can install without adding a repository:

```sh
helm upgrade --install vaultwarden oci://ghcr.io/pen-pal/charts/vaultwarden-helm \
  --namespace vaultwarden --create-namespace --wait --timeout 5m
```

### Create the first account

Public signups are disabled. Either invite the first user from the admin UI (set `vaultwarden.adminToken.existingSecret` to a Secret holding an Argon2 PHC hash), or set `vaultwarden.signupsAllowed=true` while only you can reach the service, register, then turn it off again. Before connecting remote clients, set `vaultwarden.domain` to your public HTTPS origin.

### Verify a release

Chart archives from `0.2.5` onward are signed. Compare the key fingerprint with `66BED9DF572E76706486A8A5DAD434CE34F00733` before trusting it.

```sh
curl -fsSLo helm-signing-key.asc https://pen-pal.github.io/vaultwarden-helm/helm-signing-key.asc
gpg --show-keys --fingerprint helm-signing-key.asc
gpg --dearmor --output vaultwarden-helm.gpg helm-signing-key.asc
helm pull vaultwarden-chart/vaultwarden-helm --verify --keyring ./vaultwarden-helm.gpg
```

OCI artifacts are signed with keyless cosign by the release workflow:

```sh
cosign verify ghcr.io/pen-pal/charts/vaultwarden-helm:VERSION \
  --certificate-identity-regexp '^https://github.com/pen-pal/vaultwarden-helm/\.github/workflows/' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com
```

## Deployment architecture

```mermaid
flowchart TD
    Client["Browser or Bitwarden client"]
    Route["Ingress or Gateway API HTTPRoute"]
    Service["ClusterIP Service · port 80"]
    Pod["Vaultwarden Pod · port 8080"]
    Data[("Retained PVC · /data")]
    Database[("External PostgreSQL or MySQL/MariaDB")]

    Client -->|HTTPS| Route
    Route --> Service
    Service --> Pod
    Pod -->|Mounts| Data
    Pod -. Optional database connection .-> Database
```

The default install skips the route and uses port forwarding. SQLite lives on the PVC. With an external database, the PVC still holds attachments, Sends and signing keys, so keep it with every backend.

## Examples

Each file is a small override of the chart defaults. Combine one routing example with your storage or database settings using several `-f` flags; later files win. Keep credentials in Kubernetes Secrets.

| Example | What it does | What must exist first |
| --- | --- | --- |
| [Private SQLite](https://pen-pal.github.io/vaultwarden-helm/examples/local-sqlite.values.yaml) | One Pod with data on a retained claim, reached by port forwarding. | Default StorageClass |
| [HTTPS via Ingress](https://pen-pal.github.io/vaultwarden-helm/examples/ingress.values.yaml) | Route a public hostname to the chart Service. | Ingress controller, IngressClass, DNS, and a TLS Secret or upstream TLS |
| [HTTPS via Gateway API](https://pen-pal.github.io/vaultwarden-helm/examples/gateway.values.yaml) | Attach the Service to an existing HTTPS Gateway. | Gateway API CRDs, a controller, and a listener that accepts routes from the release namespace |
| [Existing data claim](https://pen-pal.github.io/vaultwarden-helm/examples/existing-pvc.values.yaml) | Reattach a writable PVC for a reinstall or migration. | Bound PVC in the release namespace |
| [PostgreSQL, SMTP and admin](https://pen-pal.github.io/vaultwarden-helm/examples/external-postgresql.values.yaml) | Secret-backed database URL, authenticated mail and an admin token. | External services, a data PVC and the named Secrets |
| [NetworkPolicy](https://pen-pal.github.io/vaultwarden-helm/examples/restricted-network.values.yaml) | Allow ingress only from your proxy and the Helm test Pod. | A CNI that enforces policy |
| [Platform-assigned UID](https://pen-pal.github.io/vaultwarden-helm/examples/platform-uid.values.yaml) | Let an admission policy such as OpenShift's assign the Pod identity. | Storage writable by the assigned identity |

For example, SQLite behind an Ingress (`vaultwarden.values.yaml`):

```yaml
vaultwarden:
  domain: https://vault.example.com
ingress:
  enabled: true
  className: public
  tls:
    secretName: vaultwarden-tls
```

```sh
helm template vaultwarden vaultwarden-chart/vaultwarden-helm -n vaultwarden -f vaultwarden.values.yaml   # preview
helm upgrade --install vaultwarden vaultwarden-chart/vaultwarden-helm -n vaultwarden --create-namespace \
  -f vaultwarden.values.yaml --wait --timeout 5m
```

The [website](https://pen-pal.github.io/vaultwarden-helm/#examples) shows every example with its prerequisites and what to change.

## Configuration

| Setting | Default | How to use it |
| --- | --- | --- |
| `vaultwarden.domain` | `http://localhost:8080` | The exact client-facing HTTPS origin. Required for Ingress or HTTPRoute. |
| `vaultwarden.signupsAllowed` | `false` | Enable only while you intend to accept registrations. |
| `vaultwarden.adminToken.existingSecret` | Unset | Secret with an Argon2 PHC hash under `ADMIN_TOKEN`. Leave unset to disable the admin UI. |
| `database.type` | `sqlite` | `postgresql` or `mysql` for an existing external database. |
| `database.existingSecret` | Unset | Secret holding the connection URL under `DATABASE_URL`. |
| `persistence.size` | `5Gi` | Size of a chart-created claim. Set `persistence.existingClaim` to reuse a PVC. |
| `persistence.retain` | `true` | Keep the chart-created PVC on `helm uninstall`. |
| `smtp.enabled` | `false` | Relay host and sender, with optional credentials from a Secret. |
| `image.tag` | Chart `appVersion` | Pin an upstream release when migrating or testing an upgrade. |

Every key, type and default is in the [values reference](https://pen-pal.github.io/vaultwarden-helm/values.html), or run `helm show values vaultwarden-chart/vaultwarden-helm`. Use `env` for other non-sensitive [upstream settings](https://github.com/dani-garcia/vaultwarden/blob/main/.env.template), `extraEnv` or `envFrom` for Secrets, and `extraVolumes` with `extraVolumeMounts` for files. Restart the Pod after changing a Secret consumed as an environment variable; settings saved in the admin UI override Helm-provided values.

The [configuration guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/CONFIGURATION.md) has complete HTTPS, existing-PVC, PostgreSQL, SMTP and Secret examples. A few things to get right:

- Route the whole origin to the chart Service; HTTP and WebSocket share one port. Set upload limits, timeouts and trusted proxies on your edge controller, and restrict `/admin` if you enable it. [Upstream proxy examples](https://github.com/dani-garcia/vaultwarden/wiki/Proxy-examples)
- Switching `database.type` does not migrate existing records.
- On clusters that assign UIDs, use the platform UID example. For IPv6-only Pods, set `vaultwarden.bindAddress: "::"` and the Service IP families.

## Upgrade, migrate and recover

| Task | What to do |
| --- | --- |
| **Upgrade** | Back up the database and `/data`, read the [upstream release notes](https://github.com/dani-garcia/vaultwarden/releases) and the [changelog](https://github.com/pen-pal/vaultwarden-helm/blob/main/CHANGELOG.md), then `helm upgrade` with your values and an explicit `--version`. `Recreate` means a short interruption. |
| **Move an existing vault** | Follow the [migration guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/MIGRATING.md). Stop the old workload before attaching its claim, and keep the old release for rollback. |
| **From the old `vaultwarden` chart name** | Upgrade the same release in the same namespace to `vaultwarden-chart/vaultwarden-helm` with your existing values. Resource names and selectors are unchanged. |
| **Back up and recover** | For SQLite, run `/vaultwarden backup` and copy the result off the PVC. For an external database, use its native tooling. Test restores on separate storage. [Upstream backup guide](https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault) |
| **Uninstall and reinstall** | The chart-created PVC is kept. Set `persistence.existingClaim` to its name to attach it again. |

## Troubleshooting

| Symptom | Check |
| --- | --- |
| Pod stays Pending | `kubectl -n vaultwarden get pvc` and Pod events. The PVC needs a compatible StorageClass or a bound volume. |
| Vaultwarden cannot write to `/data` | The storage driver's `fsGroup` support, and that the Pod UID and group can write to the claim. |
| Local access works but the public URL fails | DNS, the certificate, `vaultwarden.domain`, and the Ingress or HTTPRoute status. |
| `helm test` times out with NetworkPolicy enabled | The policy must allow the Helm test Pod to reach the Service. |

Start with `kubectl -n vaultwarden logs deployment/vaultwarden` before changing the release.

## How it's tested

- Every change renders the chart and all examples on Kubernetes 1.35, 1.36 and 1.37, validates them against the Kubernetes schemas, and checks the security and durability defaults and nine invalid configurations.
- Every change is scanned with gitleaks, zizmor, actionlint and Trivy.
- Live Kubernetes 1.37 tests covered restricted Pod Security, SQLite and PostgreSQL startup, Pod replacement and reattaching a retained PVC.
- SQLite cutover and restore were tested with synthetic data from Guerzon 0.46.4 and Gissilabs 1.4.2, checking database contents, an attachment, the signing key and HTTP health.

## Contributing

Issues and pull requests are welcome. Read the [contributing guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/CONTRIBUTING.md) for the local checks and commit conventions, and the [code of conduct](https://github.com/pen-pal/vaultwarden-helm/blob/main/CODE_OF_CONDUCT.md). Releases are automated; see [RELEASING.md](https://github.com/pen-pal/vaultwarden-helm/blob/main/RELEASING.md).

Report security issues privately as described in the [security policy](https://github.com/pen-pal/vaultwarden-helm/blob/main/SECURITY.md). Vaultwarden application issues belong in the [upstream project](https://github.com/dani-garcia/vaultwarden/issues).

## License

[MIT](https://github.com/pen-pal/vaultwarden-helm/blob/main/LICENSE). This is an independent community chart and is not affiliated with Vaultwarden or Bitwarden, Inc.

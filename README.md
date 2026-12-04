# vaultwarden-helm

[![Artifact Hub](https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/vaultwarden-chart)](https://artifacthub.io/packages/search?repo=vaultwarden-chart)

Deploy the upstream Vaultwarden password manager on Kubernetes. The chart starts one non-root replica with SQLite on a retained PVC, a private ClusterIP Service, and public registration disabled.

**Chart:** `0.2.5` · **Vaultwarden:** `1.37.5` · **Kubernetes:** `1.30+` · **License:** MIT

**[Install](#install-and-verify)** · **[Move an existing vault](https://github.com/pen-pal/vaultwarden-helm/blob/main/MIGRATING.md)** · [Architecture](#deployment-architecture)

[Helm repository](https://pen-pal.github.io/vaultwarden-helm/) · [Artifact Hub package](https://artifacthub.io/packages/helm/vaultwarden-chart/vaultwarden-helm) · [Values reference](https://pen-pal.github.io/vaultwarden-helm/values.html) · [GitHub releases](https://github.com/pen-pal/vaultwarden-helm/releases) · [Configuration guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/CONFIGURATION.md)

## Install and verify

On Artifact Hub, **Install** shows the Helm repository command. **Default values** and **Values Schema** in the package sidebar show the defaults and a searchable reference for this chart version.

You need Helm 3 or 4, access to a Kubernetes namespace, and a default StorageClass or an existing writable PVC. For an existing claim, add `--set persistence.existingClaim=CLAIM_NAME` to the install command.

```sh
helm repo add vaultwarden-chart https://pen-pal.github.io/vaultwarden-helm/ --force-update
helm repo update vaultwarden-chart

helm upgrade --install vaultwarden vaultwarden-chart/vaultwarden-helm \
  --version 0.2.5 \
  --namespace vaultwarden --create-namespace --wait --timeout 5m

helm test vaultwarden --namespace vaultwarden
kubectl --namespace vaultwarden port-forward svc/vaultwarden 8080:80
```

Open [localhost:8080](http://localhost:8080) while the port forward runs. To create the first account, invite it from an admin UI configured with an Argon2 token, or enable `vaultwarden.signupsAllowed` temporarily while access is limited to the bootstrap user. Disable public signups afterward. For remote clients, set `vaultwarden.domain` to your public HTTPS origin before registering or connecting clients.

### Verify chart provenance

GitHub Actions signs chart releases starting with `0.2.5`. Download the [public signing key](https://github.com/pen-pal/vaultwarden-helm/blob/main/helm-signing-key.asc) and compare its fingerprint with `66BED9DF572E76706486A8A5DAD434CE34F00733` before using it.

```sh
curl -fsSLo helm-signing-key.asc https://pen-pal.github.io/vaultwarden-helm/helm-signing-key.asc
gpg --show-keys --fingerprint helm-signing-key.asc
gpg --dearmor --output vaultwarden-helm.gpg helm-signing-key.asc
helm pull vaultwarden-chart/vaultwarden-helm --version 0.2.5 --verify --keyring ./vaultwarden-helm.gpg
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

This path applies when you enable HTTPS routing. The default install uses port forwarding for local access. SQLite stores its database on the PVC by default. With an external database, the PVC still stores attachments, Sends, and signing keys.

## Values examples

The files below are small overrides for the chart defaults. Copy the values you need into `vaultwarden.values.yaml` and commit that file with your deployment configuration. Put database and SMTP credentials and admin tokens in Kubernetes Secrets.

| Example | What it does | What must exist first |
| --- | --- | --- |
| [Private SQLite](https://pen-pal.github.io/vaultwarden-helm/examples/local-sqlite.values.yaml) | Run one Pod and keep its data on a retained claim. Use port forwarding for access. | Default StorageClass |
| [HTTPS via Ingress](https://pen-pal.github.io/vaultwarden-helm/examples/ingress.values.yaml) | Route a public hostname to the chart Service. | Ingress controller, IngressClass, DNS, and TLS Secret or upstream TLS termination |
| [HTTPS via Gateway API](https://pen-pal.github.io/vaultwarden-helm/examples/gateway.values.yaml) | Attach the chart Service to an existing HTTPS Gateway. | Gateway API CRDs, a controller, and a listener that accepts routes from the release namespace |
| [Existing data claim](https://pen-pal.github.io/vaultwarden-helm/examples/existing-pvc.values.yaml) | Reattach a writable PVC for a reinstall or migration. | Bound PVC in the release namespace |
| [PostgreSQL, SMTP, and admin](https://pen-pal.github.io/vaultwarden-helm/examples/external-postgresql.values.yaml) | Use a Secret-backed database URL, authenticated mail, and an admin token. | External services, a data PVC, and the named Secrets |
| [NetworkPolicy](https://pen-pal.github.io/vaultwarden-helm/examples/restricted-network.values.yaml) | Allow ingress from your proxy and Helm test Pods. | CNI that enforces policy and the proxy namespace |
| [Platform-assigned UID](https://pen-pal.github.io/vaultwarden-helm/examples/platform-uid.values.yaml) | Let an admission policy allocate the Pod's identity. | Platform-assigned identity and writable PVC permissions |

### Example with SQLite and HTTPS Ingress

Save as `vaultwarden.values.yaml`. Use your real HTTPS origin, installed IngressClass, and TLS Secret in the release namespace.

```yaml
vaultwarden:
  domain: https://vault.example.com
  signupsAllowed: false
persistence:
  size: 5Gi
  retain: true
ingress:
  enabled: true
  className: public
  tls:
    secretName: vaultwarden-tls
```

With the Helm repository already added, preview and install the configuration.

```sh
helm template vaultwarden vaultwarden-chart/vaultwarden-helm \
  --version 0.2.5 --namespace vaultwarden -f vaultwarden.values.yaml

helm upgrade --install vaultwarden vaultwarden-chart/vaultwarden-helm \
  --version 0.2.5 --namespace vaultwarden --create-namespace \
  -f vaultwarden.values.yaml --wait --timeout 5m

helm test vaultwarden --namespace vaultwarden
```

To use PostgreSQL, layer the external services file with one HTTPS example using multiple `-f` arguments. Later files override earlier ones. Adjust the names and settings before applying, and ensure all referenced PVCs and Secrets exist. [Interactive examples and full values reference](https://pen-pal.github.io/vaultwarden-helm/#examples)

## Configuration reference

| Setting | Default | How to use it |
| --- | --- | --- |
| `vaultwarden.domain` | `http://localhost:8080` | Set the exact client-facing HTTPS origin for Ingress or HTTPRoute. |
| `vaultwarden.signupsAllowed` | `false` | Enable only when you intend to accept new registrations. |
| `vaultwarden.adminToken.existingSecret` | Unset | Reference a Secret with an Argon2 PHC hash. The default key is `ADMIN_TOKEN`. |
| `database.type` | `sqlite` | Select `postgresql` or `mysql` for an existing PostgreSQL or MySQL/MariaDB service. |
| `database.existingSecret` | Unset | Supply the database URL through a Secret. The default key is `DATABASE_URL`. |
| `persistence.size` | `5Gi` | Size for a chart-created claim. Set `persistence.existingClaim` to reuse a PVC. |
| `persistence.retain` | `true` | Keep the chart-created PVC on Helm uninstall. |
| `service.type` | `ClusterIP` | Internal service on port 80, forwarding to the unprivileged container port 8080. |
| `smtp.enabled` | `false` | Set the relay details and reference a Secret for authenticated SMTP. |
| `image.tag` | Chart app version | Pin an upstream release when migrating or testing an upgrade. |

Use the [searchable values reference](https://pen-pal.github.io/vaultwarden-helm/values.html) for keys, types, defaults, and descriptions. To retrieve the original defaults, run `helm show values vaultwarden-chart/vaultwarden-helm --version 0.2.5`. Use `env` for non-sensitive settings, `extraEnv` or `envFrom` for existing Secrets, and `extraVolumes` and `extraVolumeMounts` for mounted files. Restart the Pod after updating a Secret consumed through environment variables. Settings saved in the admin UI can override Helm-provided environment values. [Upstream environment reference](https://github.com/dani-garcia/vaultwarden/blob/1.37.5/.env.template)

For complete HTTPS, existing-PVC, PostgreSQL, SMTP, and Secret examples, see the [configuration guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/CONFIGURATION.md).

### HTTPS and existing services

- Route the entire origin to the chart Service. HTTP and WebSocket connections use the same port. Set upload limits, timeouts, and trusted proxy addresses on your actual edge controller. Restrict access to `/admin` if you enable it. [Upstream proxy examples](https://github.com/dani-garcia/vaultwarden/wiki/Proxy-examples) · [Admin setup](https://github.com/dani-garcia/vaultwarden/wiki/Enabling-admin-page)
- Supply a dedicated external database and a connection URL with the TLS options required by your provider. Switching `database.type` does not migrate existing records. Keep persistent `/data` with any database backend because it also contains attachments, Sends, configuration, and signing keys.
- Match PVC permissions to your Pod identity. On clusters that assign UIDs, use the platform UID example and verify access under the actual admission policy. For IPv6-only Pods, set `vaultwarden.bindAddress: "::"` and configure the Service IP families.

## Migrate, upgrade, and recover

If you configured the previous Helm feed URL or installed our earlier `vaultwarden` chart, update the feed and upgrade the same Helm release in the same namespace. Keep your existing values, including any name overrides and PVC settings. The chart retains the workload resource names and selectors.

```sh
helm repo add vaultwarden-chart https://pen-pal.github.io/vaultwarden-helm/ --force-update
helm repo update vaultwarden-chart
helm upgrade vaultwarden vaultwarden-chart/vaultwarden-helm \
  --version 0.2.5 --namespace vaultwarden --wait --timeout 5m
```

Use your actual release name and namespace. Add `-f vaultwarden.values.yaml` if you manage overrides in a file.


| Task | What to do |
| --- | --- |
| **Move an existing vault** | Follow the [migration guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/MIGRATING.md). Stop the old workload before attaching its claim to the new release. Keep the original release available for rollback during cutover. |
| **Upgrade** | Back up the database and `/data`, read the upstream release notes, then run `helm upgrade` with your values file and an explicit chart version. The chart uses `Recreate`, so expect a short interruption. |
| **Recover** | For SQLite, use `/vaultwarden backup` and copy the backup off the PVC. For an external database, use its native backup tooling. Restore to separate storage and verify before relying on the backup. |
| **Uninstall and reinstall** | With default settings, Helm keeps a chart-created PVC. To attach it on reinstall, set `persistence.existingClaim`. The storage provider controls the lifecycle of the underlying volume. |

[Vaultwarden backup and restore guide](https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault)

## Troubleshoot

| Symptom | Check |
| --- | --- |
| Pod stays Pending | Check `kubectl -n vaultwarden get pvc` and Pod events. A PVC needs a compatible StorageClass or a bound volume. |
| Vaultwarden cannot write to `/data` | Check the storage driver's `fsGroup` behavior and verify that the Pod UID and group can write to the claim. |
| Local access works and the public URL fails | Check DNS, the HTTPS certificate, the public origin, and Ingress or Gateway route status. |
| `helm test` times out with NetworkPolicy enabled | Verify the policy allows the Helm test Pod to reach the Service. The test checks in-cluster HTTP only. |

For startup failures, inspect `kubectl -n vaultwarden logs deployment/vaultwarden` before changing the release.

## Validation, support, and contributing

- Render and schema tests cover Kubernetes 1.35, 1.36, and 1.37.
- Live Kubernetes 1.37 tests covered restricted Pod Security, SQLite and PostgreSQL startup, Pod replacement, and reattaching a retained PVC.
- SQLite cutover and independent restore were tested with synthetic data from Guerzon 0.46.4 and Gissilabs 1.4.2. The tests checked database contents, a fixture attachment, the signing key, and HTTP health. Client login, sync, and provider-specific routing were outside those tests.

This is an independent community chart for the upstream Vaultwarden image. Use the chart repository for packaging and Kubernetes issues, and the upstream project for Vaultwarden application issues. [Chart issues](https://github.com/pen-pal/vaultwarden-helm/issues) · [Security policy](https://github.com/pen-pal/vaultwarden-helm/blob/main/SECURITY.md) · [Contributing](https://github.com/pen-pal/vaultwarden-helm/blob/main/CONTRIBUTING.md) · [Release process](https://github.com/pen-pal/vaultwarden-helm/blob/main/RELEASING.md)

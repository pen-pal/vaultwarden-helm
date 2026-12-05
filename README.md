<p align="center">
  <img src="https://pen-pal.github.io/vaultwarden-helm/chart-icon.png" width="96" height="96" alt="">
</p>

<h1 align="center">vaultwarden-helm</h1>

<p align="center">
  A secure-by-default Helm chart for running <a href="https://github.com/dani-garcia/vaultwarden">Vaultwarden</a>, the Bitwarden-compatible password manager, on Kubernetes.
</p>

<p align="center">
  <a href="https://artifacthub.io/packages/helm/vaultwarden-chart/vaultwarden-helm"><img src="https://img.shields.io/endpoint?url=https://artifacthub.io/badge/repository/vaultwarden-chart&logo=artifacthub" alt="Artifact Hub"></a>
  <a href="https://github.com/pen-pal/vaultwarden-helm/releases"><img src="https://img.shields.io/github/v/release/pen-pal/vaultwarden-helm?filter=chart-v*&label=chart&logo=helm" alt="Latest chart release"></a>
  <a href="https://github.com/dani-garcia/vaultwarden/releases"><img src="https://img.shields.io/badge/dynamic/yaml?url=https%3A%2F%2Fraw.githubusercontent.com%2Fpen-pal%2Fvaultwarden-helm%2Fmain%2FChart.yaml&query=%24.appVersion&label=vaultwarden&logo=vaultwarden" alt="Vaultwarden version"></a>
  <a href="https://github.com/pen-pal/vaultwarden-helm/actions/workflows/validate.yaml"><img src="https://github.com/pen-pal/vaultwarden-helm/actions/workflows/validate.yaml/badge.svg" alt="Validation"></a>
  <a href="https://kubernetes.io/releases/"><img src="https://img.shields.io/badge/kubernetes-1.30%2B-326CE5?logo=kubernetes&logoColor=white" alt="Kubernetes 1.30+"></a>
  <a href="https://helm.sh/docs/intro/install/"><img src="https://img.shields.io/badge/helm-3.8%2B%20%7C%204-0F1689?logo=helm&logoColor=white" alt="Helm 3.8+ or 4"></a>
  <a href="https://github.com/pen-pal/vaultwarden-helm/actions/workflows/security.yaml"><img src="https://github.com/pen-pal/vaultwarden-helm/actions/workflows/security.yaml/badge.svg" alt="Security"></a>
  <a href="https://github.com/pen-pal/vaultwarden-helm/blob/main/LICENSE"><img src="https://img.shields.io/github/license/pen-pal/vaultwarden-helm" alt="MIT license"></a>
</p>

<p align="center">
  <a href="https://pen-pal.github.io/vaultwarden-helm/">🌐 Website</a> ·
  <a href="https://pen-pal.github.io/vaultwarden-helm/values.html">🔎 Searchable values</a> ·
  <a href="https://github.com/pen-pal/vaultwarden-helm/blob/main/CONFIGURATION.md">⚙️ Configuration guide</a> ·
  <a href="https://github.com/pen-pal/vaultwarden-helm/blob/main/DATABASES.md">🗄️ Database guide</a> ·
  <a href="https://github.com/pen-pal/vaultwarden-helm/blob/main/MIGRATING.md">🚚 Migration guide</a> ·
  <a href="https://github.com/pen-pal/vaultwarden-helm/blob/main/CHANGELOG.md">📝 Changelog</a>
</p>

## ⚡ TL;DR

```sh
helm repo add vaultwarden-chart https://pen-pal.github.io/vaultwarden-helm/
helm upgrade --install vaultwarden vaultwarden-chart/vaultwarden-helm \
  --namespace vaultwarden --create-namespace --wait
kubectl --namespace vaultwarden port-forward svc/vaultwarden 8080:80   # then open http://localhost:8080
```

> ℹ️ **Note:** The default install is private and durable: one Pod with SQLite on a **5Gi PVC that is kept when you uninstall**, a ClusterIP Service reached by port forwarding, and **public signups disabled**. Read [Create the first account](#create-the-first-account) before you open it to anyone.

**Contents:** [Features](#-features) · [Prerequisites](#-prerequisites) · [Installing](#-installing) · [Uninstalling](#-uninstalling) · [Upgrading](#-upgrading) · [Architecture](#-architecture) · [Examples](#-examples) · [Existing Secrets](#-existing-secrets) · [Configuration](#-configuration) · [Parameters](#-parameters) · [Backup and recovery](#-backup-and-recovery) · [Troubleshooting](#-troubleshooting)

## ✨ Features

- 🔒 **Secure defaults:** the Alpine image, with far fewer known OS vulnerabilities than Debian, non-root, read-only root filesystem, all capabilities dropped, `RuntimeDefault` seccomp, no service-account token, public signups disabled. Passes the Kubernetes `restricted` Pod Security Standard.
- 💾 **Data you keep:** SQLite on a PVC that survives `helm uninstall`, a `Recreate` rollout so only one Pod ever writes to it, support for reattaching an existing claim, and optional continuous backup to S3 with a [Litestream](https://github.com/pen-pal/vaultwarden-helm/blob/main/DATABASES.md#continuous-backup-with-litestream) sidecar.
- 🗄️ **Every Vaultwarden database:** SQLite, PostgreSQL and MySQL/MariaDB, each tested on a cluster, with a [database guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/DATABASES.md) covering verified TLS and operators such as CloudNativePG and mariadb-operator.
- 🔑 **Credentials stay in Secrets:** the database URL, SMTP and the admin token are read from existing Kubernetes Secrets. The chart never puts credentials in values.
- 🌐 **HTTPS your way:** a standard Ingress or a Gateway API `HTTPRoute`.
- 🧱 **NetworkPolicy presets:** allow only your proxy in, and only DNS, public web, the database and SMTP out, with private ranges and cloud metadata blocked.
- ✅ **Validated values:** a JSON schema rejects typos and unsafe combinations before anything reaches the cluster.
- ✍️ **Verifiable releases:** signed Helm provenance and cosign-signed OCI artifacts, built by pinned, scanned CI.
- 🚚 **Tested migrations:** documented cutover from the Guerzon and Gissilabs charts with a rollback path.

## 📋 Prerequisites

- Kubernetes 1.30+
- Helm 3.8+ or Helm 4
- A default StorageClass, or an existing writable PVC in the release namespace
- For public access: an Ingress controller or a Gateway API implementation, DNS, and a TLS certificate

## 🚀 Installing

<!-- x-release-please-start-version -->

### From the Helm repository

```sh
helm repo add vaultwarden-chart https://pen-pal.github.io/vaultwarden-helm/
helm repo update vaultwarden-chart

helm upgrade --install vaultwarden vaultwarden-chart/vaultwarden-helm \
  --version 1.2.0 \
  --namespace vaultwarden --create-namespace \
  -f vaultwarden.values.yaml --wait --timeout 5m

helm test vaultwarden --namespace vaultwarden
```

Leave out `-f vaultwarden.values.yaml` to install the defaults. To reuse a PVC, add `--set persistence.existingClaim=CLAIM_NAME`.

> 💡 **Tip:** Pin `--version` and keep your overrides in a values file under version control. `helm template` with the same arguments previews every manifest before you apply it.

### From the OCI registry

Every release is also published to GHCR, so no repository needs to be added:

```sh
helm upgrade --install vaultwarden oci://ghcr.io/pen-pal/charts/vaultwarden-helm \
  --version 1.2.0 --namespace vaultwarden --create-namespace --wait --timeout 5m
```

### Create the first account

Public signups are disabled. Choose one way to create the first user:

- **Admin UI invitation:** create an [admin token Secret](#-existing-secrets), set `vaultwarden.adminToken.existingSecret`, then invite users from `/admin`.
- **Temporary signups:** while only you can reach the service (for example through the port forward), set `vaultwarden.signupsAllowed=true`, register, then set it back to `false`.

Before connecting remote clients, set `vaultwarden.domain` to your public HTTPS origin, such as `https://vault.example.com`.

### Verify a release

Every chart archive is signed. Compare the key fingerprint with `BB3DACD8392CCF518243C1D00418024E75ABC2FC` before trusting it.

```sh
curl -fsSLo helm-signing-key.asc https://pen-pal.github.io/vaultwarden-helm/helm-signing-key.asc
gpg --show-keys --fingerprint helm-signing-key.asc
gpg --dearmor --output vaultwarden-helm.gpg helm-signing-key.asc
helm pull vaultwarden-chart/vaultwarden-helm --version 1.2.0 --verify --keyring ./vaultwarden-helm.gpg
```

OCI artifacts are signed with keyless cosign by the release workflow. Verify with cosign v3 or later; v2 cannot read the signature format and reports `no signatures found`:

```sh
cosign verify ghcr.io/pen-pal/charts/vaultwarden-helm:1.2.0 \
  --certificate-identity-regexp '^https://github.com/pen-pal/vaultwarden-helm/\.github/workflows/' \
  --certificate-oidc-issuer https://token.actions.githubusercontent.com
```

<!-- x-release-please-end -->

## 🧹 Uninstalling

```sh
helm uninstall vaultwarden --namespace vaultwarden
```

> ⚠️ **Important:** The data PVC is **kept** (`persistence.retain: true`), so uninstalling never deletes your vault. To reinstall on the same data, set `persistence.existingClaim` to the claim name. To delete the data for good, back it up first, then run `kubectl --namespace vaultwarden delete pvc vaultwarden`.

## 🔄 Upgrading

1. Back up the database and `/data` (see [Backup and recovery](#-backup-and-recovery)).
2. Read the [chart changelog](https://github.com/pen-pal/vaultwarden-helm/blob/main/CHANGELOG.md), the notes below and the [upstream release notes](https://github.com/dani-garcia/vaultwarden/releases).
3. Run `helm upgrade` with your values file and an explicit `--version`. The Deployment uses `Recreate`, so expect a short interruption.

### To 1.0.1

When `image.tag` is empty, the chart now runs the Alpine image (`1.37.5-alpine`) instead of the Debian one. It is the same Vaultwarden build, and the data in `/data` and the database work unchanged, but it carries far fewer OS packages with known vulnerabilities. To stay on Debian, set `image.tag` to the bare version, such as `1.37.5`. A pinned `image.tag` is not affected.

### To 1.0.0

1.0.0 is the first stable release. Earlier 0.x pre-releases were withdrawn and are no longer served. If you installed one, run `helm upgrade` to 1.0.0 with the same release name, namespace and values; resource names, selectors and the PVC are unchanged.

## 🧱 Architecture

```mermaid
flowchart TB
    Users(["Browsers and Bitwarden clients"])

    subgraph Cluster["Kubernetes cluster"]
        Proxy["Ingress controller or Gateway"]
        subgraph VWNS["Release namespace"]
            Test["Helm test Pod"]
            Service["Service · ClusterIP 80"]
            Secrets[["Existing Secrets<br/>DB URL · admin token · SMTP"]]
            subgraph Pod["Vaultwarden Pod · uid 1000 · read-only root"]
                VW["Vaultwarden · 8080"]
                LS["Litestream sidecar"]
            end
            PVC[("Retained PVC /data<br/>SQLite · attachments · Sends · rsa_key.pem")]
            OpDB[("CloudNativePG or mariadb-operator")]
        end
        DNS["CoreDNS · 53"]
    end

    subgraph Outside["Outside the cluster"]
        S3[("S3-compatible storage")]
        Web["Push relay · icons · HIBP"]
        SMTP["SMTP relay"]
        ExtDB[("Managed PostgreSQL<br/>or MySQL/MariaDB")]
    end

    Users -->|HTTPS| Proxy
    Proxy -->|"80 · ingress.from"| Service
    Test -.->|"/alive"| Service
    Service -->|8080| VW
    Secrets -.-> VW
    LS --- PVC
    VW --- PVC
    VW -.->|"5432 · 3306"| OpDB
    VW -.->|"5432 · 3306"| ExtDB
    VW -.->|"587 · 465 · 25"| SMTP
    VW -.->|"443 · 80 · egress.web"| Web
    LS -.->|443| S3
    VW -->|"53 · egress.dns"| DNS

    classDef app fill:#175DDC,stroke:#0B3B91,color:#fff
    classDef data fill:#2E7D32,stroke:#1B5E20,color:#fff
    classDef optional fill:#ECEFF1,stroke:#607D8B,color:#263238,stroke-dasharray:4 3
    classDef ext fill:#FFF3E0,stroke:#EF6C00,color:#3E2723
    class VW,Service,Proxy app
    class PVC,Secrets data
    class LS,OpDB,Test optional
    class Users,Web,SMTP,S3,ExtDB ext
```

- **Solid lines** exist in every install with HTTPS routing; **dashed lines** and grey nodes are optional. The default install skips the route and uses port forwarding.
- **Labels** give the port and, when [`networkPolicy`](#-configuration) presets are enabled, the setting that allows the flow. The database and SMTP ports open automatically when those features are configured, and `egress.web` reaches public addresses only.
- **The PVC stays** with every backend: it holds attachments, Sends and the `rsa_key.pem` signing key, plus the database when you use SQLite. See the [database guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/DATABASES.md).

## 🧩 Examples

Each file is a small override of the chart defaults. Combine one routing example with your storage or database settings using several `-f` flags; later files win.

| Example | What it does | What must exist first |
| --- | --- | --- |
| [Private SQLite](https://pen-pal.github.io/vaultwarden-helm/examples/local-sqlite.values.yaml) | One Pod with data on a retained claim, reached by port forwarding. | Default StorageClass |
| [HTTPS via Ingress](https://pen-pal.github.io/vaultwarden-helm/examples/ingress.values.yaml) | Route a public hostname to the chart Service. | Ingress controller, IngressClass, DNS, and a TLS Secret or upstream TLS |
| [HTTPS via Gateway API](https://pen-pal.github.io/vaultwarden-helm/examples/gateway.values.yaml) | Attach the Service to an existing HTTPS Gateway. | Gateway API CRDs, a controller, and a listener that accepts routes from the release namespace |
| [Existing data claim](https://pen-pal.github.io/vaultwarden-helm/examples/existing-pvc.values.yaml) | Reattach a writable PVC for a reinstall or migration. | Bound PVC in the release namespace |
| [Litestream backups](https://pen-pal.github.io/vaultwarden-helm/examples/litestream.values.yaml) | Stream SQLite to S3 with a native sidecar and restore it onto an empty volume. | An S3 bucket, a `litestream-s3` credentials Secret, Kubernetes 1.29+ |
| [PostgreSQL, SMTP and admin](https://pen-pal.github.io/vaultwarden-helm/examples/external-postgresql.values.yaml) | Secret-backed database URL, authenticated mail and an admin token. | External services, a data PVC and the [Secrets](#-existing-secrets) |
| [CloudNativePG](https://pen-pal.github.io/vaultwarden-helm/examples/cloudnativepg.values.yaml) | Use the connection Secret of an in-cluster [CloudNativePG](https://github.com/pen-pal/vaultwarden-helm/blob/main/DATABASES.md#postgresql-with-cloudnativepg) database. | The CloudNativePG operator and a Ready `Cluster` named `vaultwarden-db` |
| [MySQL or MariaDB](https://pen-pal.github.io/vaultwarden-helm/examples/mysql.values.yaml) | Connect to MySQL or MariaDB over verified TLS with a mounted CA. | A `utf8mb4` database, the URL Secret and the CA Secret, as in the [database guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/DATABASES.md#mysql-and-mariadb) |
| [NetworkPolicy](https://pen-pal.github.io/vaultwarden-helm/examples/restricted-network.values.yaml) | Allow ingress only from your proxy; limit egress to DNS, public web, the database and SMTP. | A CNI that enforces policy |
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

The [website](https://pen-pal.github.io/vaultwarden-helm/#examples) shows every example with its prerequisites and what to change.

## 🔐 Existing Secrets

The chart never creates Secrets; it reads keys from Secrets you create in the release namespace. Key names are configurable with the matching `*Key` value.

| Purpose | Values | Required keys |
| --- | --- | --- |
| External database | `database.type`, `database.existingSecret` | `DATABASE_URL` (`database.key`) |
| Admin UI | `vaultwarden.adminToken.existingSecret` | `ADMIN_TOKEN` (`vaultwarden.adminToken.key`), an Argon2 PHC hash |
| SMTP authentication | `smtp.enabled`, `smtp.existingSecret` | `SMTP_USERNAME` and `SMTP_PASSWORD` (`smtp.usernameKey`, `smtp.passwordKey`) |

```sh
kubectl --namespace vaultwarden create secret generic vaultwarden-database \
  --from-literal=DATABASE_URL='postgresql://vaultwarden:PASSWORD@db.example.com:5432/vaultwarden?sslmode=require'

# Generate the hash with: docker run --rm -it vaultwarden/server /vaultwarden hash
kubectl --namespace vaultwarden create secret generic vaultwarden-admin \
  --from-literal=ADMIN_TOKEN='$argon2id$v=19$m=65540,t=3,p=4$...'

kubectl --namespace vaultwarden create secret generic vaultwarden-smtp \
  --from-literal=SMTP_USERNAME='vaultwarden@example.com' --from-literal=SMTP_PASSWORD='PASSWORD'
```

Keep the single quotes: the hash and URLs contain `$` and `?`. Restart the Pod after changing a Secret, because Vaultwarden reads it at startup.

## 🔧 Configuration

The settings most installs change:

| Setting | Default | How to use it |
| --- | --- | --- |
| `vaultwarden.domain` | `http://localhost:8080` | The exact client-facing HTTPS origin. Required for Ingress or HTTPRoute. |
| `vaultwarden.signupsAllowed` | `false` | Enable only while you intend to accept registrations. |
| `vaultwarden.adminToken.existingSecret` | Unset | Turns on the admin UI. See [Existing Secrets](#-existing-secrets). |
| `database.type` | `sqlite` | `postgresql` or `mysql` for an existing external database. |
| `persistence.size` | `5Gi` | Size of a chart-created claim. Set `persistence.existingClaim` to reuse a PVC. |
| `ingress.enabled` / `httpRoute.enabled` | `false` | Publish the service over HTTPS. |
| `smtp.enabled` | `false` | Send invitation and verification email through a relay. |
| `image.tag` | `<appVersion>-alpine` | Pin an upstream release when migrating or testing an upgrade. Set the bare version, such as `1.37.5`, for the Debian image. |

Use `env` for other non-sensitive [upstream settings](https://github.com/dani-garcia/vaultwarden/blob/main/.env.template), `extraEnv` or `envFrom` for more Secrets, and `extraVolumes` with `extraVolumeMounts` for files. Settings saved in the admin UI override Helm-provided values.

- Route the whole origin to the chart Service; HTTP and WebSocket share one port. Set upload limits, timeouts and trusted proxies on your edge controller, and restrict `/admin` if you enable it. [Upstream proxy examples](https://github.com/dani-garcia/vaultwarden/wiki/Proxy-examples)
- Switching `database.type` does not migrate existing records.
- On clusters that assign UIDs, use the platform UID example. For IPv6-only Pods, set `vaultwarden.bindAddress: "::"` and the Service IP families.

The [configuration guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/CONFIGURATION.md) has complete HTTPS, existing-PVC, PostgreSQL and SMTP walkthroughs. The [database guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/DATABASES.md) covers SQLite, PostgreSQL and MySQL/MariaDB, including TLS and operators.

## 📖 Parameters

Every value the chart accepts, generated from `values.yaml` and `values.schema.json`. The schema rejects unknown keys. A [searchable version](https://pen-pal.github.io/vaultwarden-helm/values.html) is on the website, or run `helm show values vaultwarden-chart/vaultwarden-helm`.

<!-- values:start (generated by scripts/render-docs.rb --readme; do not edit) -->

### Application and image

| Key | Default | Type | Description |
| --- | --- | --- | --- |
| `nameOverride` | `""` | string | Override the workload base name used in resource names and selector labels. Keep the same value when upgrading. |
| `fullnameOverride` | `""` | string | Override the full resource name. Keep the same value when upgrading an existing release. |
| `commonLabels` | `{}` | object | Additional labels for the resources rendered by this chart. |
| `replicaCount` | `1` | integer | Number of Vaultwarden Pods. Keep one replica for normal operation or use zero for offline maintenance. |
| `image.repository` | `"docker.io/vaultwarden/server"` | string | Container registry and repository for Vaultwarden. |
| `image.tag` | `""` | string | Vaultwarden image tag. Leave empty to use the Alpine image for the chart application version (`<appVersion>-alpine`), which carries far fewer OS packages than the Debian image. Set the bare version, such as `1.37.5`, for the Debian image. Pin a tag when migrating an existing installation. |
| `image.digest` | `""` | string | Optional SHA-256 image digest. A digest takes precedence over the image tag. |
| `image.pullPolicy` | `"IfNotPresent"` | "Always" / "IfNotPresent" / "Never" | When Kubernetes should pull the Vaultwarden image. |
| `imagePullSecrets` | `[]` | array | Names of existing image registry Secrets in the release namespace, supplied as Kubernetes local object references. |

### Vaultwarden and credentials

| Key | Default | Type | Description |
| --- | --- | --- | --- |
| `vaultwarden.domain` | `"http://localhost:8080"` | string | Client-facing origin, including the scheme. Use the exact public HTTPS origin when enabling an Ingress or HTTPRoute. |
| `vaultwarden.bindAddress` | `"0.0.0.0"` | string | Address Rocket listens on inside the Pod. Choose :: for an IPv6-only Pod network. |
| `vaultwarden.signupsAllowed` | `false` | boolean | Allow public account registration. WARNING: anyone who can reach the service can create an account. Enable only while bootstrapping the first user. |
| `vaultwarden.invitationsAllowed` | `true` | boolean | Allow organization administrators to invite users when public registration is disabled. |
| `vaultwarden.webVaultEnabled` | `true` | boolean | Serve Vaultwarden’s browser UI. Leave enabled for browser-based access. |
| `vaultwarden.adminToken.existingSecret` | `""` | string | Name of an existing Secret holding the admin token as an Argon2 PHC hash (generate one with vaultwarden hash). Leave empty to disable the admin UI. |
| `vaultwarden.adminToken.key` | `"ADMIN_TOKEN"` | string | Key containing the admin token in the existing Secret. |
| `database.type` | `"sqlite"` | "sqlite" / "postgresql" / "mysql" | Database backend. SQLite stores the database under /data. PostgreSQL and MySQL/MariaDB require an external service and a Secret-backed URL. |
| `database.existingSecret` | `""` | string | Name of the existing Secret holding the PostgreSQL or MySQL/MariaDB connection URL, such as postgresql://user:password@host:5432/vaultwarden. |
| `database.key` | `"DATABASE_URL"` | string | Key holding the connection URL in the database Secret. |
| `smtp.enabled` | `false` | boolean | Send outgoing email through an SMTP relay. Provide the host and sender address when enabled. |
| `smtp.host` | `""` | string | Hostname of the SMTP relay. Required when SMTP is enabled. |
| `smtp.from` | `""` | string | Sender email address accepted by the relay. Required when SMTP is enabled. |
| `smtp.security` | `"starttls"` | "starttls" / "force_tls" / "off" | SMTP transport security mode supported by Vaultwarden. The default mode is starttls. WARNING: off sends credentials and mail unencrypted. |
| `smtp.port` | `null` | null / integer | Explicit SMTP port. Null lets Vaultwarden select its default for the configured security mode. |
| `smtp.existingSecret` | `""` | string | Optional existing Secret containing SMTP credentials. Leave empty for a relay that does not require authentication. |
| `smtp.usernameKey` | `"SMTP_USERNAME"` | string | Key containing the username in the SMTP credentials Secret. |
| `smtp.passwordKey` | `"SMTP_PASSWORD"` | string | Key containing the password in the SMTP credentials Secret. |
| `env` | `{}` | object | Non-sensitive Vaultwarden environment overrides. Values are converted to strings. Use Secret references for credentials. |
| `extraEnv` | `[]` | array | Additional native Kubernetes env entries, including Secret and ConfigMap key references. |
| `envFrom` | `[]` | array | Native Kubernetes envFrom entries that import variables from existing Secrets or ConfigMaps. |

### Storage

| Key | Default | Type | Description |
| --- | --- | --- | --- |
| `persistence.enabled` | `true` | boolean | Keep /data on a PVC. WARNING: when disabled, /data is an emptyDir and every vault, attachment and signing key is lost when the Pod is replaced. |
| `persistence.existingClaim` | `""` | string | Name of an existing PVC in the release namespace. The chart mounts this claim without managing its lifecycle. |
| `persistence.storageClass` | `null` | string / null | StorageClass for a new claim. Null selects the cluster default. An empty string explicitly requests no StorageClass. |
| `persistence.accessModes` | `["ReadWriteOnce"]` | array | Kubernetes access modes requested for a new data claim. Use a mode supported by the storage driver. |
| `persistence.size` | `"5Gi"` | string | Requested capacity for a chart-created PVC. Changing this value does not resize an existing claim on storage that disallows expansion. |
| `persistence.retain` | `true` | boolean | Keep the chart-created PVC after Helm uninstall. Backups are still required. |
| `persistence.annotations` | `{}` | object | Additional annotations on the PVC created by the chart. |
| `extraVolumes` | `[]` | array | Additional Kubernetes volumes for configuration, certificates, or CSI Secret mounts. |
| `extraVolumeMounts` | `[]` | array | Additional Vaultwarden container mounts. Give volumes and mount paths unique names. |

### Service and routing

| Key | Default | Type | Description |
| --- | --- | --- | --- |
| `service.type` | `"ClusterIP"` | "ClusterIP" / "NodePort" / "LoadBalancer" | Service exposure type. Keep ClusterIP when an Ingress or Gateway routes traffic to the Service. |
| `service.port` | `80` | integer | Port exposed by the Kubernetes Service. Ingress and HTTPRoute forward to this Service port. |
| `service.targetPort` | `8080` | integer | Unprivileged HTTP and WebSocket port on the Vaultwarden container. |
| `service.nodePort` | `null` | null / integer | Fixed node port for a NodePort or LoadBalancer Service. Leave null to use Kubernetes allocation when applicable. |
| `service.annotations` | `{}` | object | Annotations on the Service for integrations such as managed load balancers. |
| `service.spec` | `{}` | object | Extra native Service fields such as ipFamilies or externalTrafficPolicy. The chart supplies the type, selector, and ports. |
| `ingress.enabled` | `false` | boolean | Create a standard Kubernetes Ingress. Requires an Ingress controller and a public HTTPS domain. |
| `ingress.className` | `""` | string | Name of an installed IngressClass. Leave empty to let the cluster select its default class. |
| `ingress.host` | `""` | string | Optional Ingress host override. Leave empty to use the hostname from vaultwarden.domain. |
| `ingress.annotations` | `{}` | object | Controller-specific Ingress annotations, such as a certificate issuer. |
| `ingress.tls.secretName` | `""` | string | Name of the TLS Secret in the release namespace. Leave empty when HTTPS terminates upstream. |
| `httpRoute.enabled` | `false` | boolean | Create a Gateway API HTTPRoute for an existing HTTPS Gateway listener. |
| `httpRoute.annotations` | `{}` | object | Additional annotations on the Gateway API HTTPRoute. |
| `httpRoute.hostnames` | `[]` | array | Hostnames the HTTPRoute accepts. An empty list uses the hostname from vaultwarden.domain. |
| `httpRoute.parentRefs` | `[]` | array | Gateway listener references. Include the Gateway namespace and listener sectionName when needed. |
| `networkPolicy.enabled` | `false` | boolean | Create a NetworkPolicy for Vaultwarden Pods. Enforcement requires a compatible CNI. |
| `networkPolicy.ingress.from` | `[]` | array | NetworkPolicy peers allowed to reach the http port, such as the ingress controller's namespace. Empty allows any source. The Helm test Pod is always allowed. |
| `networkPolicy.egress.enabled` | `true` | boolean | Restrict outbound traffic. The database and SMTP ports are allowed when those features are configured. |
| `networkPolicy.egress.dns` | `true` | boolean | Allow DNS on UDP and TCP port 53. |
| `networkPolicy.egress.web` | `true` | boolean | Allow TCP 80 and 443 to public addresses for icons, the push relay and HIBP. Private ranges, link-local addresses and cloud metadata stay blocked. |
| `networkPolicy.egress.extra` | `[]` | array | Additional native NetworkPolicy egress rules, such as an in-cluster service on a non-default port. |
| `networkPolicy.spec` | `{}` | object | A complete NetworkPolicy spec that replaces every preset. The chart supplies the workload selector; include policyTypes. |

### Pod identity and scheduling

| Key | Default | Type | Description |
| --- | --- | --- | --- |
| `serviceAccount.create` | `true` | boolean | Create a ServiceAccount for this release. |
| `serviceAccount.name` | `""` | string | Custom ServiceAccount name. With creation disabled, references an existing account or uses the namespace default. |
| `serviceAccount.automountServiceAccountToken` | `false` | boolean | Mount Kubernetes API credentials in the Pod. Vaultwarden does not normally need them. |
| `serviceAccount.annotations` | `{}` | object | Additional annotations on the ServiceAccount created by this chart. |
| `resources` | `{"requests":{"cpu":"50m","memory":"128Mi"},"limits":{"memory":"512Mi"}}` | object | Native Kubernetes CPU and memory requests and limits for Vaultwarden. |
| `podSecurityContext` | `{"runAsNonRoot":true,"runAsUser":1000,"runAsGroup":1000,"fsGroup":1000,"fsGroupChangePolicy":"OnRootMismatch","seccompProfile":{"type":"RuntimeDefault"}}` | object | Pod identity and filesystem group. Match the effective UID/GID and volume permissions when reusing a claim. |
| `securityContext` | `{"allowPrivilegeEscalation":false,"readOnlyRootFilesystem":true,"capabilities":{"drop":["ALL"]}}` | object | Security settings applied to the Vaultwarden container, including dropped capabilities and read-only root filesystem. |
| `podAnnotations` | `{}` | object | Extra Pod template annotations. A changed annotation can trigger a rollout. |
| `podLabels` | `{}` | object | Extra Pod template labels. The chart preserves its workload selector labels. |
| `nodeSelector` | `{}` | object | Node labels that must match for Kubernetes to schedule the Pod. |
| `tolerations` | `[]` | array | Native Kubernetes tolerations for node taints. |
| `affinity` | `{}` | object | Native node and Pod affinity or anti-affinity rules. |
| `priorityClassName` | `""` | string | Name of an existing PriorityClass for the Pod. |
| `terminationGracePeriodSeconds` | `30` | integer | Seconds Kubernetes allows the Pod to stop cleanly. |

### Health checks

| Key | Default | Type | Description |
| --- | --- | --- | --- |
| `startupProbe` | `{"httpGet":{"path":"/alive","port":"http"},"periodSeconds":5,"failureThreshold":30}` | object / null | Kubernetes startup probe. Defaults to /alive. Set null to disable it. |
| `readinessProbe` | `{"httpGet":{"path":"/alive","port":"http"},"periodSeconds":10}` | object / null | Kubernetes readiness probe. Defaults to /alive. Set null to disable it. |
| `livenessProbe` | `{"httpGet":{"path":"/alive","port":"http"},"periodSeconds":30}` | object / null | Kubernetes liveness probe. Defaults to /alive. Set null to disable it. |
| `tests.enabled` | `true` | boolean | Render a Helm test that checks the Vaultwarden Service health endpoint from inside the cluster. |
| `tests.image` | `"docker.io/busybox:1.37.0"` | string | Image for the Helm test Pod. It must provide wget on its executable search path. |

### Other settings

| Key | Default | Type | Description |
| --- | --- | --- | --- |
| `initContainers` | `[]` | array | Native init containers. Set restartPolicy: Always on one to run it as a sidecar for the Pod's lifetime, such as Litestream replicating SQLite. The chart's data volume is named data. |

<!-- values:end -->

## 💾 Backup and recovery

- **SQLite:** run `kubectl --namespace vaultwarden exec deployment/vaultwarden -- /vaultwarden backup`, then copy the new `db_*.sqlite3` file and the rest of `/data` off the PVC.
- **Continuous SQLite backup:** run [Litestream](https://github.com/pen-pal/vaultwarden-helm/blob/main/DATABASES.md#continuous-backup-with-litestream) as a sidecar to stream the database to S3 and restore it automatically onto an empty volume. It replicates only the database, so keep backing up `/data` as well.
- **External database:** use the database's native backup tooling, and still back up `/data` for attachments, Sends and keys.
- **Restore test:** restore to separate storage and start a throwaway release on it before relying on the backup. [Upstream backup guide](https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault)
- **Moving from another chart or host:** follow the [migration guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/MIGRATING.md). Stop the old workload before attaching its claim, and keep the old release for rollback.

## 🩺 Troubleshooting

| Symptom | Check |
| --- | --- |
| Pod stays Pending | `kubectl -n vaultwarden get pvc` and Pod events. The PVC needs a compatible StorageClass or a bound volume. |
| Vaultwarden cannot write to `/data` | The storage driver's `fsGroup` support, and that the Pod UID and group can write to the claim. |
| `Error: values don't meet the specifications of the schema` | A misspelled or unsupported key. Compare it with [Parameters](#-parameters). |
| Local access works but the public URL fails | DNS, the certificate, `vaultwarden.domain`, and the Ingress or HTTPRoute status. |
| The admin page says it is disabled | `vaultwarden.adminToken.existingSecret` is unset, or the Secret key is missing. |
| `helm test` times out with NetworkPolicy enabled | The presets allow the Helm test Pod. A custom `networkPolicy.spec` must allow it explicitly. |

Start with `kubectl -n vaultwarden logs deployment/vaultwarden` before changing the release.

## 🧪 How it's tested

- Every change renders the chart and all examples on Kubernetes 1.35, 1.36 and 1.37, validates them against the Kubernetes schemas, and checks the security and durability defaults and nine invalid configurations.
- Every change is scanned with gitleaks, zizmor, actionlint and Trivy.
- Live Kubernetes 1.37 tests covered restricted Pod Security, SQLite and PostgreSQL startup, Pod replacement and reattaching a retained PVC.
- SQLite cutover and restore were tested with synthetic data from Guerzon 0.46.4 and Gissilabs 1.4.2, checking database contents, an attachment, the signing key and HTTP health.

## 🤝 Contributing

Issues and pull requests are welcome. Read the [contributing guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/CONTRIBUTING.md) for the local checks and commit conventions, and the [code of conduct](https://github.com/pen-pal/vaultwarden-helm/blob/main/CODE_OF_CONDUCT.md). Releases are automated; see [RELEASING.md](https://github.com/pen-pal/vaultwarden-helm/blob/main/RELEASING.md).

Report security issues privately as described in the [security policy](https://github.com/pen-pal/vaultwarden-helm/blob/main/SECURITY.md). Vaultwarden application issues belong in the [upstream project](https://github.com/dani-garcia/vaultwarden/issues).

## 📄 License

[MIT](https://github.com/pen-pal/vaultwarden-helm/blob/main/LICENSE). This is an independent community chart and is not affiliated with Vaultwarden or Bitwarden, Inc.

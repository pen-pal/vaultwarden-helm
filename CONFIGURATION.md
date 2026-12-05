# Configure Vaultwarden on Kubernetes

Use this guide with the [searchable values reference](https://pen-pal.github.io/vaultwarden-helm/values.html), [live examples](https://pen-pal.github.io/vaultwarden-helm/#examples), and [published default values](https://pen-pal.github.io/vaultwarden-helm/values.yaml). On Artifact Hub, **Default values** shows the complete file, and **Values Schema** lets you search the inputs accepted by this release.

## Keep the values for your release

Save overrides in a team-managed `vaultwarden.values.yaml`. Keep credentials in Kubernetes Secrets or an external provider and put only their Kubernetes names and keys in values. Add and update the chart repository before fetching a chart version.

```sh
helm repo add vaultwarden-chart https://pen-pal.github.io/vaultwarden-helm/ --force-update
helm repo update vaultwarden-chart
helm show values vaultwarden-chart/vaultwarden-helm
```

Render your overrides before applying them. When you pass several `-f` files, Helm merges maps and applies later inputs last. Lists such as `httpRoute.parentRefs` and `envFrom` are replaced as a unit.

```sh
helm template vaultwarden vaultwarden-chart/vaultwarden-helm \
  --namespace vaultwarden -f vaultwarden.values.yaml
```

## Set up HTTPS

Use either a standard Ingress or an HTTPRoute on an existing Gateway. Use the same public origin in Vaultwarden and its clients.

### Standard Ingress

The IngressClass must exist and the TLS Secret must be present in the release namespace, or provisioned by your certificate controller.

```yaml
vaultwarden:
  domain: https://vault.example.com
ingress:
  enabled: true
  className: public
  tls:
    secretName: vaultwarden-tls
```

### Gateway API

For a shared Gateway, ensure its HTTPS listener allows routes from the release namespace.

```yaml
vaultwarden:
  domain: https://vault.example.com
httpRoute:
  enabled: true
  parentRefs:
    - name: public
      namespace: gateway-system
      sectionName: https
```

Keep `service.type: ClusterIP` behind the ingress or gateway. Route the entire origin to the `http` Service port. HTTP requests and WebSocket notifications use the same backend. Check upload limits, proxy timeouts, trusted client-IP headers, and access to `/admin` on your controller. [Upstream proxy examples](https://github.com/dani-garcia/vaultwarden/wiki/Proxy-examples)

## Store data and reference credentials

| What you configure | Values | What must already exist |
| --- | --- | --- |
| SQLite on a chart-managed PVC | Leave `database.type: sqlite`. Set `persistence.storageClass` and `persistence.size` if needed. | A suitable StorageClass |
| Reuse existing storage | `persistence.existingClaim` | A writable PVC in the release namespace |
| PostgreSQL | `database.type: postgresql`, `database.existingSecret`, `database.key` | An external database and a Secret containing a `postgresql://` URL |
| MySQL or MariaDB | `database.type: mysql`, `database.existingSecret`, `database.key` | An external database and a Secret containing a `mysql://` URL |
| Admin UI | `vaultwarden.adminToken.existingSecret` and optional `key` | A Secret containing an Argon2 PHC hash. The default key is `ADMIN_TOKEN`. |
| Authenticated SMTP | `smtp.enabled`, `smtp.host`, `smtp.from`, `smtp.security`, `smtp.existingSecret` | A relay and a Secret containing `SMTP_USERNAME` and `SMTP_PASSWORD`, unless you set alternate key names |

A Secret-backed PostgreSQL and SMTP configuration can use these values once the referenced Secrets exist.

```yaml
database:
  type: postgresql
  existingSecret: vaultwarden-db
  key: DATABASE_URL
persistence:
  existingClaim: vaultwarden-data
vaultwarden:
  adminToken:
    existingSecret: vaultwarden-admin
smtp:
  enabled: true
  host: smtp.example.com
  from: vault@example.com
  security: starttls
  existingSecret: vaultwarden-smtp
```

Even with an external database, keep persistent storage for `/data`. It holds attachments, Sends, configuration, and the server signing key. The chart runs one replica and uses the `Recreate` Deployment strategy. Applying a new image or configuration normally causes a short interruption. Helm keeps chart-created PVCs by default, while the storage provider controls the lifecycle of the underlying volume.

### PostgreSQL with CloudNativePG

[CloudNativePG](https://cloudnative-pg.io/) runs PostgreSQL in the cluster and writes a ready connection URL to a Secret, so the chart can use it without copying credentials. The chart does not create the database itself: the operator stays optional, and the database keeps its own lifecycle when you upgrade or uninstall Vaultwarden.

1. [Install the operator](https://cloudnative-pg.io/documentation/current/installation_upgrade/).
2. Create a cluster in the release namespace:

   ```yaml
   apiVersion: postgresql.cnpg.io/v1
   kind: Cluster
   metadata:
     name: vaultwarden-db
     namespace: vaultwarden
   spec:
     instances: 2 # A primary and one replica for failover.
     storage:
       size: 5Gi
     bootstrap:
       initdb:
         database: vaultwarden
         owner: vaultwarden
   ```

3. Wait until `kubectl -n vaultwarden wait cluster/vaultwarden-db --for=condition=Ready --timeout=5m` succeeds. The operator creates the `vaultwarden-db-app` Secret, whose `uri` key holds `postgresql://vaultwarden:...@vaultwarden-db-rw.vaultwarden:5432/vaultwarden`.
4. Install the chart with the [CloudNativePG example](https://pen-pal.github.io/vaultwarden-helm/examples/cloudnativepg.values.yaml), which sets `database.type: postgresql`, `database.existingSecret: vaultwarden-db-app` and `database.key: uri`. Vaultwarden creates its tables on first start.

The `-rw` Service always points at the current primary, so failover needs no chart change. Configure [backups](https://cloudnative-pg.io/documentation/current/backup/) for the cluster, for example scheduled backups to object storage, and keep backing up the `/data` PVC as well. With `networkPolicy` presets enabled, Vaultwarden's egress to port 5432 is already allowed.

Use `env` for non-sensitive app settings. Use `extraEnv` or `envFrom` for Secret and ConfigMap references, or `extraVolumes` and `extraVolumeMounts` for mounted files. Restart the workload when a Secret consumed as environment variables changes. Changes saved in Vaultwarden's admin UI can override environment values. [Upstream settings](https://github.com/dani-garcia/vaultwarden/blob/1.37.5/.env.template)

## Operate the release

- **First account:** Invite the bootstrap user through a configured admin UI, or temporarily enable `vaultwarden.signupsAllowed` while the service is private. Reset it after registration.
- **Network policy:** Set `networkPolicy.ingress.from` to your proxy's namespace. The presets allow the Helm test Pod, DNS, public HTTP and HTTPS (icons, push relay, HIBP), and the database and SMTP ports when configured; private ranges and cloud metadata stay blocked on the web ports. Add `networkPolicy.egress.extra` rules for anything else, such as a database on a non-default port, or replace everything with `networkPolicy.spec`.
- **Pod identity:** Verify `/data` is writable by the chart's default UID/GID 1000 or by the UID your platform allocates. See the [platform UID values](https://pen-pal.github.io/vaultwarden-helm/examples/platform-uid.values.yaml) for an override.
- **Health:** Use `helm test vaultwarden -n vaultwarden` to check Service reachability and `kubectl -n vaultwarden logs deployment/vaultwarden` for application startup errors.
- **Upgrade and restore:** Back up the database and `/data` before changing versions. Read the upstream release notes and test restoration on separate storage. See the [tested migration guide](https://github.com/pen-pal/vaultwarden-helm/blob/main/MIGRATING.md) to move an existing vault.

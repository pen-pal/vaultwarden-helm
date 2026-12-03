# Vaultwarden Helm Chart

Run [Vaultwarden](https://github.com/dani-garcia/vaultwarden) on Kubernetes with persistent data, a Secret-backed configuration, and your choice of HTTPS entry point. This is a community Helm chart for the upstream Vaultwarden image. Vaultwarden is an independent project.

| Chart | Default Vaultwarden | Kubernetes |
| --- | --- | --- |
| `0.1.0` | `1.37.5` | Helm requires Kubernetes 1.30+. Render and schema tests cover 1.35–1.37. |

The chart defaults to one non-root replica, a retained PVC, SQLite, a ClusterIP Service, and closed public registration. It deploys no database or ingress controller. [Upstream release notes](https://github.com/dani-garcia/vaultwarden/releases/tag/1.37.5)

## Quick start

Add the public chart repository.

```sh
helm repo add vaultwarden-chart https://pen-pal.github.io/vault-warden-helm-chart/
helm repo update vaultwarden-chart
```

Install into a cluster with a default StorageClass. If you have an existing PVC in the release namespace, set `persistence.existingClaim`.

```sh
helm upgrade --install vaultwarden vaultwarden-chart/vaultwarden \
  --namespace vaultwarden --create-namespace --wait

helm test vaultwarden --namespace vaultwarden
kubectl -n vaultwarden port-forward svc/vaultwarden 8080:80
```

Open [localhost:8080](http://localhost:8080) while port-forwarding. To create the first account, either invite it through an admin UI configured with an Argon2 token or temporarily set `vaultwarden.signupsAllowed: true` with access limited to the bootstrap user. Turn it off after registration. For remote access, set `vaultwarden.domain` to the public HTTPS origin before configuring clients.

## Choose how to run it

| Need | Values or example |
| --- | --- |
| Local cluster, K3s, bare metal, or managed Kubernetes | Defaults use any compatible default StorageClass. Set `persistence.storageClass` to pick one explicitly. |
| Bring your own storage | Set `persistence.existingClaim` in the release namespace. Keep the claim when reinstalling. |
| Standard Ingress | [Ingress example](examples/ingress.values.yaml) with your IngressClass and TLS Secret. |
| Existing Gateway API controller | [HTTPRoute example](examples/gateway.values.yaml) attaches to an HTTPS listener on your Gateway. |
| Existing database and SMTP service | [PostgreSQL example](examples/external-postgresql.values.yaml) references Secret-backed credentials and an existing PVC. For MySQL or MariaDB, set `database.type: mysql` and provide a `mysql://` URL. |
| Namespace traffic isolation | [NetworkPolicy example](examples/restricted-network.values.yaml) allows proxy and test traffic. Adapt its source namespace to your installation. |
| OpenShift or another cluster that assigns UIDs | [Platform UID example](examples/platform-uid.values.yaml) removes fixed IDs. Verify SCC admission and volume permissions on your cluster. |

Values files can be combined. For example, a managed database and an HTTPS Gateway each supply a different section of the release configuration.

```sh
helm template vaultwarden . --namespace vaultwarden \
  -f examples/external-postgresql.values.yaml \
  -f examples/gateway.values.yaml
```

Copy the example files and replace their placeholder names before installing. See [values.yaml](values.yaml) for all chart options.

## Exposure and credentials

- **HTTPS:** Supply the full public origin, such as `https://vault.example.com`. Route every path to the same chart Service. Standard HTTP and WebSocket notifications share the Vaultwarden port. Set your proxy's WebSocket support, timeouts, and upload limits for your clients and attachments. When using a forwarded client IP header, configure only the trusted proxies that actually terminate or forward your traffic. [Proxy examples](https://github.com/dani-garcia/vaultwarden/wiki/Proxy-examples) · [WebSocket notifications](https://github.com/dani-garcia/vaultwarden/wiki/Enabling-WebSocket-notifications)
- **Admin UI:** Set `vaultwarden.adminToken.existingSecret` and optionally `key`. The default key is `ADMIN_TOKEN`. Use Vaultwarden's Argon2 hash generator and store the PHC string in your Secret provider. Restrict access to `/admin` at your ingress or proxy if you enable it. [Vaultwarden admin documentation](https://github.com/dani-garcia/vaultwarden/wiki/Enabling-admin-page)
- **External database:** Set `database.existingSecret` and `database.key`. Use a dedicated database and a connection URL compatible with your server, including TLS options specified by your provider. The chart does not change or migrate an existing vault's database backend when you switch the setting. [Upstream database configuration](https://github.com/dani-garcia/vaultwarden/wiki/Using-the-PostgreSQL-Backend)
- **Other app settings:** Use `env` for non-sensitive options and `extraEnv` or `envFrom` for Secret and ConfigMap references. Use `extraVolumes` and `extraVolumeMounts` for certificates or other files. External Secrets Operator or a CSI driver can supply these resources independently. After changing a Secret consumed as environment variables, restart the Pods. Settings saved in Vaultwarden's admin panel can take precedence over Helm environment settings. [Upstream environment reference](https://github.com/dani-garcia/vaultwarden/blob/1.37.5/.env.template)

For IPv6-only Pod networks, configure `vaultwarden.bindAddress: "::"` and the Service IP family settings appropriate to your cluster.

The generated Pod is compatible with Kubernetes restricted Pod Security defaults. If your storage ignores `fsGroup`, prepare writable ownership on the mounted volume or adapt the Pod identity to your storage policy.

## Data, upgrades, and recovery

Moving from Guerzon or Gissilabs? Read the [migration and restore guide](MIGRATING.md) before changing your release or storage.

The chart deliberately runs at most one Vaultwarden replica. An upgrade uses `Recreate` so two Pods do not overlap on the SQLite volume. Expect a short interruption during an upgrade. An external database still needs persistent `/data` for files such as attachments, Sends, configuration and key material.

- **Before an upgrade:** Back up your data and read the upstream release notes. Verify restore on a separate instance before depending on the backup. Review compatibility before rolling back to an older image after database migrations.
- **SQLite:** Run `/vaultwarden backup` in the healthy container for a consistent SQLite database backup, then copy it off the volume. Also back up the remaining `/data` contents. For a cold backup, scale the release to zero and use your storage platform's snapshot or backup tooling before restoring replicas.
- **PostgreSQL or MySQL:** Back up the database with its native tooling and separately protect `/data`. Keep recoverable copies of external Secrets and configuration.
- **Uninstall:** Helm keeps chart-created claims by default. Reinstall with `persistence.existingClaim` to attach the retained PVC. The storage provider still controls PV lifecycle and snapshot support. Setting `persistence.enabled: false` uses ephemeral storage and is intended for throwaway deployments.

[Official Vaultwarden backup and restore guide](https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault)

## Develop and validate

```sh
helm lint --strict .
ruby tests/render.rb --schemas
bash tests/smoke.sh /path/to/disposable-kubeconfig
helm package .
```

The live smoke test creates its own namespace, enforces restricted Pod Security, tests Service reachability, and checks data after Pod replacement and uninstall/reinstall. The CI workflow in this directory is ready to run when the directory is used as the root of a GitHub repository. The chart can be packaged and hosted in a Helm repository or OCI registry independently of the parent project.

[Release and update process](RELEASING.md) · [Security reporting](SECURITY.md)

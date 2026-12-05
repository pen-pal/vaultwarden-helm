# Move an existing Vaultwarden deployment

This is a side-by-side Helm release cutover. Keep the old release and its values available until the new release is verified. Use the same Vaultwarden version on both sides for the cutover when possible, then upgrade Vaultwarden separately. The chart's image tag can be overridden for that purpose. Read upstream release notes before changing application versions.

This chart runs the Alpine image by default. Moving from a Debian image, which Gissilabs uses by default, needs no data change: the migration drill moves a vault created by Gissilabs on Debian 1.37.2 to this chart on 1.37.5-alpine. To stay on Debian, set `image.tag` to the bare version, such as `1.37.5`.

Keep the database backend during the cutover. Changing backends is a separate, unsupported step; see [switching backends](DATABASES.md#switching-backends).

## Inventory and back up

1. Identify the running image, database backend, public `DOMAIN`, writable `/data` location, PVC owner, and any separate attachments or sends mounts. Record the old values securely. Values can contain credentials.
2. Verify a backup before stopping the old deployment. With SQLite, `/vaultwarden backup` produces a consistent database file. For PostgreSQL or MySQL/MariaDB, use your database backup tooling. Also back up the files in `/data`, including attachments, Sends, signing keys, and `config.json` when present. Copy backups off the source volume.
3. Verify a restore to separate storage. For SQLite use the backed-up database as `/data/db.sqlite3` and restore the other files beside it. Do not copy old `db.sqlite3-wal` or `db.sqlite3-shm` files over a backup database. Use a separate origin and disable outbound SMTP and integrations during the restore drill.

[Upstream Vaultwarden backup and restore guide](https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault)

## Map the source settings

| Setting | Guerzon | Gissilabs | This chart |
| --- | --- | --- | --- |
| Public URL | `domain` | `vaultwarden.domain` | `vaultwarden.domain` |
| Existing data claim | `storage.existingVolumeClaim.claimName` | `persistence.existingClaim` | `persistence.existingClaim` |
| Non-root filesystem identity | Pod or container security context | `securityContext.runAsUser` and `runAsGroup`, plus Pod `fsGroup` | `podSecurityContext.runAsUser`, `runAsGroup`, and `fsGroup` |
| External DB URL | Database URL or Secret reference | Database URL or Secret reference | `database.type`, `database.existingSecret`, `database.key` |
| Admin token | `adminToken.existingSecret` and `existingSecretKey`, or `adminToken.value` | `vaultwarden.admin.enabled` and `existingSecret` | `vaultwarden.adminToken.existingSecret` and `key` |
| Public signups | `signupsAllowed`, default `true` | `vaultwarden.allowSignups`, default `true` | `vaultwarden.signupsAllowed`, default `false` |
| SMTP | `smtp.host`, `security`, `from`, and `existingSecret` | `vaultwarden.smtp.enabled`, `host`, `security`, `from`, and `existingSecret` | `smtp.enabled`, `host`, `security`, `from`, and `existingSecret` with `SMTP_USERNAME` and `SMTP_PASSWORD` keys |
| Ingress | `ingress.enabled`, `class`, `hostname` | `ingress.enabled`, `className`, `host` | `ingress.enabled`, `className`, `host` (defaults to the domain's hostname), `tls.secretName`; or `httpRoute` |

Use the actual bound PVC name from the source Pod. If its chart created the claim, keep the old release installed and scaled to zero until that claim is protected independently. This chart references existing claims without assuming ownership. For separate attachments or Sends storage, restore it into the data volume or configure the equivalent mounts under `extraVolumes` and `extraVolumeMounts`. If the source uses ephemeral storage, copy the data out before stopping its Pod.

Signups default to off in this chart. If the source allowed them and you still want open registration, set `vaultwarden.signupsAllowed: true`; otherwise invite users from the admin page. SMTP credentials must come from a Secret; [Existing Secrets](README.md#-existing-secrets) lists the keys.

Match the existing filesystem UID and GID during cutover. A Gissilabs install using its defaults uses 65534. Guerzon's effective UID depends on the source values and image, so inspect the running Pod before choosing a destination identity. If changing filesystem ownership is necessary, rehearse it with a restored copy and follow the storage driver's access policy.

## Cut over and verify

1. Stop the old workload and confirm that its Pods have terminated. Disable any GitOps or other controller that would restart it during the cutover.
2. Take a final backup. Install this chart as a different release with the same backend and existing claim, using a values file that also restores the original domain and references your pre-existing Secrets.
3. Run `helm test` and check the Vaultwarden logs. Switch routing only after the health check passes. Verify client login, sync, and an attachment download against the new release before removing the old deployment. Keep only one Vaultwarden instance writing to the original database and volume.
4. To roll back, stop the new release first. Restart the old one using its previous storage and database. If application schema migrations have made the data incompatible with the older image, restore the pre-cutover backups before restarting it.

## After the cutover

Once the new release has served users for a while and the old one is removed:

- Enable the [NetworkPolicy presets](CONFIGURATION.md#operate-the-release) with `networkPolicy.ingress.from` set to your proxy's namespace.
- For SQLite, add [continuous backup with Litestream](DATABASES.md#continuous-backup-with-litestream), and keep a volume backup for attachments and the signing key.
- For PostgreSQL or MySQL/MariaDB, check the [TLS settings](DATABASES.md) for your server.

## Reproduce the drill

The migration drill can be reproduced with `bash tests/migrate.sh DISPOSABLE_KUBECONFIG {guerzon|gissilabs} SOURCE_CHART_TGZ`. It checks an existing-claim cutover and an independent restore, including a fixture database record, an attachment file, the server signing key, and HTTP health. The source chart's own Vaultwarden creates the database and signing key, so the drill also covers a version and image change (Gissilabs 1.4.2 on Debian 1.37.2, Guerzon 0.46.4 on 1.37.5-alpine). The drill uses synthetic data and does not exercise Bitwarden client login or sync.

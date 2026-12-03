# Move an existing Vaultwarden deployment

This is a side-by-side Helm release cutover. Keep the old release and its values available until the new release is verified. Use the same Vaultwarden version on both sides for the cutover when possible, then upgrade Vaultwarden separately. The chart's image tag can be overridden for that purpose. Read upstream release notes before changing application versions.

## Inventory and back up

1. Identify the running image, database backend, public `DOMAIN`, writable `/data` location, PVC owner, and any separate attachments or sends mounts. Record the old values securely. Values can contain credentials.
2. Verify a backup before stopping the old deployment. With SQLite, `/vaultwarden backup` produces a consistent database file. For PostgreSQL or MariaDB, use your database backup tooling. Also back up the files in `/data`, including attachments, Sends, signing keys, and `config.json` when present. Copy backups off the source volume.
3. Verify a restore to separate storage. For SQLite use the backed-up database as `/data/db.sqlite3` and restore the other files beside it. Do not copy old `db.sqlite3-wal` or `db.sqlite3-shm` files over a backup database. Use a separate origin and disable outbound SMTP and integrations during the restore drill.

[Upstream Vaultwarden backup and restore guide](https://github.com/dani-garcia/vaultwarden/wiki/Backing-up-your-vault)

## Map the source settings

| Setting | Guerzon | Gissilabs | This chart |
| --- | --- | --- | --- |
| Public URL | `domain` | `vaultwarden.domain` | `vaultwarden.domain` |
| Existing data claim | `storage.existingVolumeClaim.claimName` | `persistence.existingClaim` | `persistence.existingClaim` |
| Non-root filesystem identity | Pod or container security context | `securityContext.runAsUser` and `runAsGroup`, plus Pod `fsGroup` | `podSecurityContext.runAsUser`, `runAsGroup`, and `fsGroup` |
| External DB URL | Database URL or Secret reference | Database URL or Secret reference | `database.type`, `database.existingSecret`, `database.key` |
| Admin token | Source chart settings or Secret reference | Source chart settings or Secret reference | `vaultwarden.adminToken.existingSecret` and `key` |

Use the actual bound PVC name from the source Pod. If its chart created the claim, keep the old release installed and scaled to zero until that claim is protected independently. This chart references existing claims without assuming ownership. For separate attachments or Sends storage, restore it into the data volume or configure the equivalent mounts under `extraVolumes` and `extraVolumeMounts`. If the source uses ephemeral storage, copy the data out before stopping its Pod.

Match the existing filesystem UID and GID during cutover. A Gissilabs install using its defaults uses 65534. Guerzon's effective UID depends on the source values and image, so inspect the running Pod before choosing a destination identity. If changing filesystem ownership is necessary, rehearse it with a restored copy and follow the storage driver's access policy.

## Cut over and verify

1. Stop the old workload and confirm that its Pods have terminated. Disable any GitOps or other controller that would restart it during the cutover.
2. Take a final backup. Install this chart as a different release with the same backend and existing claim, using a values file that also restores the original domain and references your pre-existing Secrets.
3. Run `helm test` and check the Vaultwarden logs. Switch routing only after the health check passes. Verify client login, sync, and an attachment download against the new release before removing the old deployment. Keep only one Vaultwarden instance writing to the original database and volume.
4. To roll back, stop the new release first. Restart the old one using its previous storage and database. If application schema migrations have made the data incompatible with the older image, restore the pre-cutover backups before restarting it.

The migration drill can be reproduced with `bash tests/migrate.sh DISPOSABLE_KUBECONFIG {guerzon|gissilabs} SOURCE_CHART_TGZ`. It checks an existing-claim cutover and an independent restore, including a fixture database record, an attachment file, the server signing key, and HTTP health. The drill uses synthetic data and does not exercise Bitwarden client login or sync.

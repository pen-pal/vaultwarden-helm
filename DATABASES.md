# Choose and connect a database

Vaultwarden supports three database backends, and the chart supports all of them through `database.type`. Every recipe in this guide was run on a kind cluster with the chart's default Alpine image and its non-root, read-only security context.

| Backend | `database.type` | Choose it when | What must exist first |
| --- | --- | --- | --- |
| [SQLite](#sqlite) | `sqlite` (default) | One instance for a person, family or small team. Nothing else to run or patch. | A writable PVC |
| [PostgreSQL](#postgresql) | `postgresql` | You already operate PostgreSQL, or want replicas, failover and point-in-time recovery from an operator or a managed service. Upstream's recommended server database. | A database, a user and a Secret with the URL |
| [MySQL or MariaDB](#mysql-and-mariadb) | `mysql` | You already operate MySQL or MariaDB. | A `utf8mb4` database, a user, a Secret with the URL, and usually a CA certificate |

Whichever backend you choose, keep the `/data` PVC. It holds attachments, Sends, icon caches and the server's `rsa_key.pem` signing key. Losing that key signs every user out.

The chart runs one replica with every backend. A server database removes the single-file database from the PVC, not the single Pod.

## Connection URL

PostgreSQL and MySQL/MariaDB read their URL from an existing Secret: `database.existingSecret` names it and `database.key` names the key, `DATABASE_URL` by default. The chart never puts credentials in values.

| Backend | URL |
| --- | --- |
| PostgreSQL | `postgresql://USER:PASSWORD@HOST:5432/DATABASE` |
| MySQL or MariaDB | `mysql://USER:PASSWORD@HOST:3306/DATABASE` |

Percent-encode reserved characters in the user name and password, or the URL parses wrongly:

| Character | `@` | `:` | `/` | `#` | `%` | `?` | `&` | `+` | space |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Write | `%40` | `%3A` | `%2F` | `%23` | `%25` | `%3F` | `%26` | `%2B` | `%20` |

```sh
kubectl --namespace vaultwarden create secret generic vaultwarden-db \
  --from-literal=DATABASE_URL='postgresql://vaultwarden:p%40ss%3Aword@db.example.com:5432/vaultwarden'
```

```yaml
database:
  type: postgresql # or mysql
  existingSecret: vaultwarden-db
  key: DATABASE_URL
```

Vaultwarden creates and migrates its tables on startup, so the database only needs to exist and be owned by, or fully granted to, the Vaultwarden user. When `networkPolicy` presets are enabled, egress to port 5432 or 3306 is already allowed. Add a `networkPolicy.egress.extra` rule for a server on another port.

## SQLite

The default needs no configuration: the database is `/data/db.sqlite3` on the chart's PVC.

- **Storage:** use block storage (`ReadWriteOnce`). SQLite's write-ahead log needs file locking and shared memory that network file systems such as NFS or SMB do not provide reliably. If `/data` must live on one, set `env.ENABLE_DB_WAL: "false"` before the first start, following [upstream's notes](https://github.com/dani-garcia/vaultwarden/wiki/Running-without-WAL-enabled).
- **Backup:** run `kubectl --namespace vaultwarden exec deployment/vaultwarden -- /vaultwarden backup`. It writes a consistent copy next to the database in `/data`; copy that and the rest of `/data` off the cluster. See [Backup and recovery](README.md#-backup-and-recovery).

### Continuous backup with Litestream

[Litestream](https://litestream.io/) runs beside Vaultwarden, streams every SQLite change to S3-compatible storage within seconds, and restores the database automatically when `/data` is empty. The [Litestream example](https://pen-pal.github.io/vaultwarden-helm/examples/litestream.values.yaml) adds it through `initContainers`:

1. `litestream-restore` runs first. On an empty volume it restores the latest replica; with an existing database, or no replica yet, it does nothing.
2. `litestream` has `restartPolicy: Always`, so it runs as a native sidecar for the Pod's lifetime, starts before Vaultwarden and stops after it.

Create a bucket and a Secret named `litestream-s3` with `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY` (and `AWS_REGION` if your provider needs it), then replace the replica URL in the example. Keep `?endpoint=https://...` for other S3-compatible services and drop it for AWS S3. With `networkPolicy` presets, egress to public HTTPS endpoints is already allowed; add a `networkPolicy.egress.extra` rule for an in-cluster or private object store.

- **Point-in-time restore:** scale the Deployment to zero, then run `litestream restore -timestamp 2026-01-01T00:00:00Z -o /data/db.sqlite3 REPLICA_URL` in a Pod that mounts the claim, after moving the current database files aside.
- **What it does not cover:** only the database is replicated. Attachments, Sends, icon caches and `rsa_key.pem` stay on the PVC, so keep backing up the volume too. Restoring the database alone keeps every vault item, but users must log in again and attachments are missing.
- **Requirements:** keep WAL enabled (the default), run one replica (the chart's only mode), and use Kubernetes 1.29 or later for native sidecars.

## PostgreSQL

Create a database owned by a dedicated user:

```sql
CREATE USER vaultwarden WITH ENCRYPTED PASSWORD 'yourpassword';
CREATE DATABASE vaultwarden OWNER vaultwarden;
```

### TLS

The client tries TLS first (`sslmode=prefer`), so a server that offers TLS is already encrypted without any setting. That mode does not check the server's identity. To verify it, mount the server's CA certificate and set the standard libpq variables, which leaves the URL untouched:

```yaml
env:
  PGSSLMODE: verify-full
  PGSSLROOTCERT: /etc/vaultwarden-db-ca/ca.crt
extraVolumes:
  - name: db-ca
    secret:
      secretName: vaultwarden-db-ca
      items: [{key: ca.crt, path: ca.crt}] # Mount only the certificate.
extraVolumeMounts:
  - {name: db-ca, mountPath: /etc/vaultwarden-db-ca, readOnly: true}
```

`?sslmode=verify-full&sslrootcert=/etc/vaultwarden-db-ca/ca.crt` in the URL works the same way. The host in the URL must match a name in the server certificate.

> ⚠️ **Important:** Some CA Secrets, including CloudNativePG's `<cluster>-ca`, also contain the CA private key. Mount only `ca.crt` with `items`, as above.

### Operators

An operator that writes a complete URL to a Secret can be used directly:

| Operator | Secret | Key | Use |
| --- | --- | --- | --- |
| [CloudNativePG](#postgresql-with-cloudnativepg) | `<cluster>-app` | `uri` | `database.existingSecret: <cluster>-app`, `database.key: uri` |
| [Crunchy Postgres for Kubernetes](https://github.com/CrunchyData/postgres-operator) | `<cluster>-pguser-<user>` | `uri` | `database.existingSecret: <cluster>-pguser-<user>`, `database.key: uri` |
| [Percona Operator for PostgreSQL](https://github.com/percona/percona-postgresql-operator) | `<cluster>-pguser-<user>` | `uri` | Same as Crunchy |
| [Zalando Postgres Operator](https://github.com/zalando/postgres-operator) | `<user>.<cluster>.credentials.postgresql.acid.zalan.do` | `username` and `password` only | Build the URL into your own Secret |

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

The connection is encrypted by default. To verify the server too, add the [TLS](#tls) settings with `secretName: vaultwarden-db-ca`. The `-rw` Service always points at the current primary, so failover needs no chart change. Configure [backups](https://cloudnative-pg.io/documentation/current/backup/) for the cluster, for example scheduled backups to object storage, and keep backing up the `/data` PVC as well.

### Backup

Use your operator's or provider's backups, or `pg_dump --format=custom vaultwarden`. Restore into an empty database before starting Vaultwarden against it.

## MySQL and MariaDB

Create a `utf8mb4` database and a user ([upstream reference](https://github.com/dani-garcia/vaultwarden/wiki/Using-the-MariaDB-(MySQL)-Backend)):

```sql
CREATE DATABASE vaultwarden CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
CREATE USER 'vaultwarden'@'%' IDENTIFIED BY 'yourpassword';
GRANT ALL ON `vaultwarden`.* TO 'vaultwarden'@'%';
```

### TLS

Vaultwarden's images use MariaDB Connector/C 3.4 for both MySQL and MariaDB. By default it requires an encrypted connection to a verified server, and it ignores `ssl_mode=disabled` and `ssl_mode=required`. What that means for each server:

| Server | What works |
| --- | --- |
| MariaDB 11.4 or later | Works without any setting. The client verifies the server's certificate through the password exchange, so no CA file is needed. |
| MySQL, or MariaDB before 11.4 | The server needs a certificate whose names include the host in the URL, and Vaultwarden needs its CA: `?ssl_ca=/etc/vaultwarden-db-ca/ca.pem`. MySQL's auto-generated certificate is rejected. |

Mount the CA as in the [MySQL example](https://pen-pal.github.io/vaultwarden-helm/examples/mysql.values.yaml). `ssl_mode=verify_identity` together with `ssl_ca` states the same check explicitly. The other URL options are `ssl_cert` and `ssl_key` for client certificates, and `unix_socket`.

> ⚠️ **Important:** `env.MARIADB_TLS_DISABLE_PEER_VERIFICATION: "1"` also makes the connection work with an unverifiable certificate, but it turns encryption off entirely: credentials and vault data cross the network in plain text. Use it only for a short test on a trusted network.

### Operators

[mariadb-operator](https://github.com/mariadb-operator/mariadb-operator) writes a Secret from a `Connection` resource. Give it a `format` in Vaultwarden's URL form, and escape the password with `urlquery`, because generated passwords can contain reserved characters:

```yaml
apiVersion: k8s.mariadb.com/v1alpha1
kind: Connection
metadata:
  name: vaultwarden-db
  namespace: vaultwarden
spec:
  mariaDbRef:
    name: vaultwarden-db
  username: vaultwarden
  passwordSecretKeyRef:
    name: vaultwarden-db-password
    key: password
  database: vaultwarden
  secretName: vaultwarden-db-connection
  secretTemplate:
    key: uri
    format: mysql://{{ .Username }}:{{ urlquery .Password }}@{{ .Host }}:{{ .Port }}/{{ .Database }}
```

Then set `database.type: mysql`, `database.existingSecret: vaultwarden-db-connection` and `database.key: uri`. mariadb-operator 26.10 deploys MariaDB 12 with TLS enabled by default, so no CA mount is needed.

### Backup

Use your operator's or provider's backups, or `mariadb-dump --single-transaction vaultwarden` (`mysqldump` on MySQL).

## Tuning

These upstream settings apply to every backend. Set them under `env`; the defaults suit most installations.

| Setting | Default | Purpose |
| --- | --- | --- |
| `DATABASE_MAX_CONNS` | `10` | Largest connection pool. Keep it below the server's per-user limit. |
| `DATABASE_MIN_CONNS` | `2` | Connections kept open. |
| `DATABASE_TIMEOUT` | `30` | Seconds to wait for a pooled connection. |
| `DATABASE_IDLE_TIMEOUT` | `600` | Seconds before an idle connection closes. |
| `DB_CONNECTION_RETRIES` | `15` | Startup attempts, one second apart, before the Pod exits. `0` retries forever. |
| `DATABASE_CONN_INIT` | backend default | SQL run on each new connection. |
| `ENABLE_DB_WAL` | `true` | SQLite only. See [SQLite](#sqlite). |

## Switching backends

Vaultwarden has no supported tool to move data between backends. Choosing the backend before the first account is created is by far the simplest path. Upstream documents an [unsupported SQLite to PostgreSQL or MySQL migration with pgloader](https://github.com/dani-garcia/vaultwarden/wiki/Using-the-PostgreSQL-Backend). If you use it, rehearse on a restored copy, use the same Vaultwarden version on both sides, keep the `/data` PVC (it holds the signing key), and keep the old database until users have logged in and synced.

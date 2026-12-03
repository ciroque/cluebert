# Cluebert Helm chart

Deploys Cluebert to the existing Kubernetes cluster: one pod, a ClusterIP
Service, a Traefik Ingress with a cert-manager Certificate, and a Job that
migrates the database on every install and upgrade.

**Always exactly one pod.** Games live only in the pod's memory (ADR 4), so
there is no `replicaCount` and no autoscaling, and the Deployment uses the
`Recreate` strategy. **Every upgrade ends the games in progress**, so
upgrade between game sessions. Boards are in Postgres and are kept.

## Before the first install

1. **An image.** Each GitHub Release (ADR 12) has its image digest and
   this chart packaged with that digest set. The *Build image* workflow
   also pushes `ghcr.io/ciroque/cluebert` when a PR is merged into main,
   or when run by hand; its run summary shows the digest.
2. **A database and its roles.** As `postgres`, run
   [`sql/create_roles.sql`](sql/create_roles.sql). It creates the database
   and two roles, so nothing connects as `postgres`:

   - `cluebert_rw`, which the app uses: it owns the database and its
     `public` schema, so the migrate Job can create tables.
   - `cluebert_r`, read-only, for people and tools. The app never uses it.

   The passwords come from the environment, never the command line:

   ```bash
   export CLUEBERT_RW_PASSWORD=...   # also passed to helm below
   export CLUEBERT_R_PASSWORD=...
   psql -h "$DB_HOST" -U postgres -d postgres -X -f charts/cluebert/sql/create_roles.sql
   ```

   It is safe to re-run, and each run resets both passwords from the
   environment, which is how to rotate one (then `helm upgrade`). Set
   `CLUEBERT_DB_NAME` if you use another `app.database.name`. It needs
   psql 15 or later.

3. **No pull secret.** The ghcr package is public, so `imagePullSecrets`
   is empty. If it is ever made private, create a `docker-registry` Secret
   whose token can read `ghcr.io/ciroque/cluebert` and set
   `imagePullSecrets`. A token that can't read this package makes the pull
   fail with 403, even though the image is public.
4. **DNS** for `cluebert.stochastica.xyz` (the `host` value), pointing at
   the cluster's Traefik. The certificate is issued by `letsencrypt-dns`,
   which must be able to answer DNS challenges for `stochastica.xyz`.
5. **A password for the host's pages** (ADR 13): New game, Boards and the
   host screen ask for it, and the player screen and manual don't. Generate
   one of 12 characters or more, for example `openssl rand -base64 18`, keep
   it with the other secrets as `CLUEBERT_HOST_PASSWORD`, and share it with
   the hosts. The username is `host` unless `app.hostAuth.username` says
   otherwise. To change it, `helm upgrade` with the new one: browsers that
   knew the old one are asked again.

## Making a release

Releases are tags `vX.Y.Z` on main (ADR 12). The version is kept in
`mix.exs` and `Chart.yaml`, and `mix cluebert.version` sets all three
fields at once:

```bash
git switch main && git pull
git switch -c chore/release-1.2.3
mix cluebert.version minor            # or patch, major, or 1.2.3
git commit -am "chore(release): 1.2.3"
git push -u origin chore/release-1.2.3
gh pr create --fill                   # and merge it
```

Then tag **main**, not the branch: PRs are squash-merged, so the
branch's commit never reaches main, and the release refuses a tag that
isn't on it.

```bash
git fetch origin main
git tag -a v1.2.3 -m "v1.2.3" origin/main
git push origin v1.2.3                # this tag only, not --tags
```

The *Release* workflow checks the tag, runs CI, pushes the image and
publishes the GitHub Release with the chart attached.

## Before upgrading

Games live only in memory (ADR 4), so an upgrade or restart ends any game
being played. Check first:

```bash
kubectl -n cluebert exec deploy/cluebert -- \
  /app/bin/cluebert rpc "IO.puts(Cluebert.Release.games_in_progress())"
```

`0` means nobody is playing. Finished games don't count.

## Install or upgrade a release

A release's `cluebert-X.Y.Z.tgz` already has its image digest, so
`image.digest` isn't needed. Its notes show the same command:

```bash
gh release download v1.2.3 -R ciroque/cluebert -p 'cluebert-*.tgz'

helm upgrade --install cluebert ./cluebert-1.2.3.tgz \
  --set app.secretKeyBase="$CLUEBERT_SECRET_KEY_BASE" \
  --set app.database.hostname="$DB_HOST" \
  --set app.database.username=cluebert_rw \
  --set app.database.password="$CLUEBERT_RW_PASSWORD" \
  --set app.hostAuth.password="$CLUEBERT_HOST_PASSWORD" \
  --timeout 12m \
  -n cluebert \
  --create-namespace
```

To roll back, deploy an earlier release's package the same way.
Migrations are not undone.

## Install or upgrade from a checkout

```bash
source ~/.config/devenvs/prod-cluster-db.env
source ~/.config/devenvs/secret-key-bases.env

export DIGEST=<digest from a release, or a Build image run>

helm upgrade --install cluebert ./charts/cluebert \
  --set image.digest="$DIGEST" \
  --set app.secretKeyBase="$CLUEBERT_SECRET_KEY_BASE" \
  --set app.database.hostname="$DB_HOST" \
  --set app.database.username=cluebert_rw \
  --set app.database.password="$CLUEBERT_RW_PASSWORD" \
  --set app.hostAuth.password="$CLUEBERT_HOST_PASSWORD" \
  --timeout 12m \
  -n cluebert \
  --create-namespace
```

Generate a secret key base once with `mix phx.gen.secret` and keep it with
the others (`CLUEBERT_SECRET_KEY_BASE` above is a suggested name). Changing
it later only drops open sessions and LiveView connections, and hosts are
asked for the password again; there are no accounts (ADR 13).

On a first install the migrate Job also imports `priv/boards/*.json` (the
Sampler board). Upgrades only migrate, so boards edited in the app are left
alone. Set `migrate.seedOnInstall=false` to skip it. `--timeout` must be
longer than the Job's 600s deadline.

## Status

```bash
kubectl -n cluebert rollout status deployment/cluebert
kubectl -n cluebert logs -l app.kubernetes.io/name=cluebert
kubectl -n cluebert get jobs,pods
```

## Running a release task by hand

```bash
kubectl -n cluebert exec deploy/cluebert -- /app/bin/cluebert eval "Cluebert.Release.migrate()"
kubectl -n cluebert exec deploy/cluebert -- /app/bin/cluebert eval "Cluebert.Release.seed()"
```

`seed` replaces the Sampler board, undoing edits made to it in the app.
Load other boards at `/boards/import` (ADR 9).

## Uninstall

```bash
helm uninstall cluebert -n cluebert
```

The database is not touched.

## Values

| Value | Description | Default |
| --- | --- | --- |
| `host` | Public host name: ingress rule, certificate and `PHX_HOST` | `cluebert.stochastica.xyz` |
| `image.repository` | Image repository | `ghcr.io/ciroque/cluebert` |
| `image.digest` | Image digest (`sha256:...`). **Required** | `""` |
| `image.pullPolicy` | Image pull policy | `IfNotPresent` |
| `imagePullSecrets` | Pull secrets, only if the package is made private | `[]` |
| `ingress.enabled` | Create the Ingress (and Certificate) | `true` |
| `ingress.className` | Ingress class | `traefik` |
| `ingress.annotations` | Ingress annotations | Traefik `web,websecure` entrypoints |
| `ingress.tlsSecretName` | Secret the certificate is stored in | `cluebert-tls` |
| `certificate.enabled` | Create a cert-manager Certificate | `true` |
| `certificate.issuerName` | Issuer name | `letsencrypt-dns` |
| `certificate.issuerKind` | Issuer kind | `ClusterIssuer` |
| `app.secretKeyBase` | Phoenix secret key base. **Required** | `""` |
| `app.database.hostname` | Postgres host. **Required** | `""` |
| `app.database.port` | Postgres port | `5432` |
| `app.database.name` | Database name | `cluebert` |
| `app.database.username` | Database user, `cluebert_rw` from `sql/create_roles.sql`. **Required** | `""` |
| `app.database.password` | Database password. **Required** | `""` |
| `app.poolSize` | Database connection pool size | `10` |
| `app.hostAuth.username` | Username for the host's pages (ADR 13) | `host` |
| `app.hostAuth.password` | Password for the host's pages, 12 characters or more. **Required** | `""` |
| `migrate.enabled` | Run the migrate Job on install and upgrade | `true` |
| `migrate.seedOnInstall` | Also seed the boards on a first install | `true` |
| `migrate.backoffLimit` | Retries after the migrate container fails | `1` |
| `migrate.activeDeadlineSeconds` | Kill the migrate Job after this many seconds | `600` |
| `service.type` / `service.port` | Service type and port | `ClusterIP` / `80` |
| `resources` | Pod resources | 100m–500m CPU, 256–512Mi memory |
| `podSecurityContext`, `securityContext` | Non-root uid 1000, no privilege escalation, no capabilities | |
| `nodeSelector`, `tolerations`, `affinity`, `podAnnotations` | Scheduling and annotations | empty |

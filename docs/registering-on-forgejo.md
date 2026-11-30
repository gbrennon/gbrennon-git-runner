# Registering runners on any Forgejo instance

This guide turns your machine into a persistent Forgejo Actions runner for any Forgejo
instance and scope. `gbre register` creates the runner through the Forgejo HTTP API, and
`gbre daemon` serves every registered target from one process.

For fast local iteration without a server, see the "Running workflows locally" section in
the [README](../README.md) instead.

## Prerequisites

- `forgejo-runner` on your `PATH` (v12 or newer; multiple `server.connections` are used).
- A running rootless podman socket (`systemctl --user status podman.socket`).
- A Forgejo personal access token (PAT) with the `write:actions` scope for the scope you
  target. Admin scope requires an admin token.

## Runner scopes

The scope decides which repositories dispatch jobs to the runner:

| Scope   | Flags                                   | Serves                              |
| ------- | --------------------------------------- | ----------------------------------- |
| `user`  | `--scope user`                          | Every repo owned by the token user  |
| `org`   | `--scope org --owner ORG`               | Every repo in the organization      |
| `repo`  | `--scope repo --owner OWNER --repo REPO`| One repository                      |
| `admin` | `--scope admin`                         | Every repo on the instance          |

## Step 1: Register one or more targets

```bash
gbre register codeberg-app \
  --instance https://codeberg.org \
  --scope repo --owner myuser --repo myapp \
  --name my-machine \
  --token <forgejo-pat-with-write:actions>
```

`gbre register` calls the matching Forgejo API endpoint, receives the runner `uuid` and
`token`, and writes them to `${GBRE_HOME:-~/.config/gbre}/targets/<name>.yaml`
with `600` permissions. The PAT is used only for this request and is never stored.

Repeat `gbre register` for every instance, organization, or repository you want to serve.

### Account-wide user registration

To serve every repository owned by the authenticated user with one target, use the
account-wide command:

```bash
gbre register-all-repos codeberg-account \
  --instance https://codeberg.org \
  --name my-machine \
  --token <codeberg-pat-with-write:actions>
```

This calls the `user` runner-registration endpoint and serves every repository owned by
the PAT's user. The PAT is used only for registration; the returned runner token is stored
in the target file. Organizations, admin-wide repositories, and individually shared
repositories require the existing `gbre register` command with the matching scope.

## Step 2: Review the registered targets

```bash
gbre list-targets
```

This prints one row per target with its instance, scope, owner, repo, and runner name.

## Step 3: Run the daemon for all targets

```bash
gbre daemon
```

`gbre daemon` generates a combined `forgejo-runner` config containing one
`server.connections` entry per target and runs a single daemon that connects to all of
them over the rootless podman socket. The process stays in the foreground; leave it
running.

## Step 4: Trigger a job

Push a commit or open a pull request on any registered repository. Any job whose
`runs-on:` label the runner advertises runs on your machine. Watch progress in the
repository's `Actions` tab and in the daemon's terminal output.

## Labels

Each target stores its labels (set with `GBRE_LABELS` at registration time, or the built-in
default). Labels are emitted per connection, so different targets can advertise different
labels. The `runs-on:` label in a workflow must match one advertised by the runner.

## Removing a target

```bash
gbre remove-target codeberg-app
```

This deletes the target file. The next `gbre daemon` run no longer connects to it. Delete
the runner in the Forgejo UI as well if you want it gone server-side.

## Keeping it running with systemd (optional)

After registering at least one target, install the user service from the repository:

```bash
just install-service
```

This installs `gbre` if needed, writes `gbre-runner.service`, and starts it. Check the
service and follow its logs with:

```bash
systemctl --user status gbre-runner.service
just logs
```

User services normally start when you log in. To start the runner at boot even when you
do not log in, enable lingering for your user:

```bash
loginctl enable-linger "$USER"
```

To stop or disable the service:

```bash
systemctl --user disable --now gbre-runner.service
```

## Disk cleanup (automatic)

Workflow jobs accumulate stopped containers, unused images/volumes/networks,
and stale entries in `~/.cache/act`. Two independent layers keep them from
filling the disk; either one alone is enough:

- `gbre daemon` runs `gbre gc` in-process every `GBRE_GC_INTERVAL` (default `1h`;
  set `0`/`off` to disable). Tune with `GBRE_GC_KEEP` (default `72h`),
  `GBRE_GC_ACT_TTL_DAYS` (default `14`), `GBRE_ACT_CACHE_DIR`, and
  `GBRE_GC_PRUNE_IMAGES`.
- `just install-service` installs an hourly `gbre-prune.timer` that runs
  `gbre gc`. Re-run it after upgrading to replace the old dangling timer with
  the working one.

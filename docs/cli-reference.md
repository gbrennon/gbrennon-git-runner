# `gbre` CLI reference

`gbre` runs Forgejo and GitHub Actions workflows locally and manages self-hosted
runners. Run `gbre --help` for the command summary.

## Local workflow execution

These commands operate on the current checkout:

```text
gbre list
    List jobs in .forgejo/workflows/.
gbre run [forgejo-runner options...]
    Run all Forgejo workflow jobs.
gbre job JOB [forgejo-runner options...]
    Run one Forgejo job by id.
gbre github list
    List jobs in .github/workflows/.
gbre github run [act options...]
    Run all GitHub workflow jobs locally with `act`.
gbre github job JOB [act options...]
    Run one GitHub job by id.
```

`GBRE_WORKFLOWS` and `GBRE_GITHUB_WORKFLOWS` override the workflow directories.
`GBRE_IMAGE` and `GBRE_PODMAN_SOCKET` configure the local container image and
rootless Podman socket.

## Runner registration

### Forgejo

```text
gbre register NAME --instance URL --scope SCOPE --name RUNNER_NAME \
  [--owner OWNER] [--repo REPO] [--description DESCRIPTION] \
  --token FORGEJO_PAT
```

`SCOPE` is `user`, `org`, `repo`, or `admin`. `org` requires `--owner`; `repo`
requires both `--owner` and `--repo`. The PAT must have the required Actions
permission for the selected scope.

To register one account-wide Forgejo target:

```text
gbre register-all-repos NAME --instance URL --name RUNNER_NAME \
  [--description DESCRIPTION] --token FORGEJO_PAT
```

### GitHub

GitHub personal accounts do not provide an account-wide runner scope. This
command enumerates repositories owned by the authenticated account and creates
one managed runner target per repository:

```text
gbre register-all-repos github GROUP [--name RUNNER_NAME] \
  [--labels LABELS] [--token GITHUB_TOKEN]
```

Authentication uses `--token`, then `GITHUB_TOKEN`, then `gh auth token` from
an authenticated `gh` session. The current implementation does not provide a
single-repository GitHub registration command.

By default, only repositories created within the last two years are selected.
Set `GBRE_GITHUB_REPO_MAX_AGE_YEARS=0` to include all owned repositories. While
`gbre daemon` runs, new repositories are discovered every hour by default;
set `GBRE_GITHUB_SYNC_INTERVAL=0` to disable synchronization.

## Target management and daemon

```text
gbre list-targets
    List registered targets.
gbre remove-target NAME
    Remove a target record.
gbre daemon
    Serve all registered Forgejo and GitHub targets in the foreground.
```

Target records are stored with mode `600` below `${GBRE_HOME:-~/.config/gbre}`.
They contain runner credentials and must not be copied or published. `GBRE_LABELS`
sets default Forgejo labels; `GBRE_GITHUB_LABELS` sets default GitHub labels.

For persistent operation, `just install-service` installs a user systemd service
and an hourly garbage-collection timer. `GBRE_GITHUB_API` can override the
GitHub API base URL for testing or compatible API proxies.

## Podman cleanup

```text
gbre prune [--all] [--volumes]
    Run `podman system prune`; the extra flags enable heavier cleanup.
gbre gc [--keep DURATION] [--act-ttl DAYS] [--act-cache DIR] \
  [--no-images] [--dry-run]
    Prune stopped Podman resources and stale `act` cache entries.
```

`gbre gc` defaults to keeping Podman resources newer than `72h`, removing `act`
cache entries older than 14 days, and pruning unused images. `--no-images`
skips image pruning; `--dry-run` prints the planned operations. The equivalent
environment variables are `GBRE_GC_KEEP`, `GBRE_GC_ACT_TTL_DAYS`,
`GBRE_ACT_CACHE_DIR`, and `GBRE_GC_PRUNE_IMAGES`. Set `GBRE_GC_INTERVAL=0`
to disable the daemon's in-process garbage-collection loop.

## Installation and service helpers

```text
just install
bash scripts/install.sh
just install-service
just logs
just verify-logs
```

The installer places the executable in `~/.local/bin` and its source under
`~/.local/share/gbre` by default. Override installation locations with
`GBRE_HOME` and `GBRE_BIN_DIR`; `GBRE_HOME` also controls runtime target storage.

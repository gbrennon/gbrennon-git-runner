# gbrennon-runner

A local runner for Forgejo Actions that executes workflow jobs on your own machine,
so you do not have to wait for hosted runners on [Codeberg](https://codeberg.org) to
pick up and run your jobs.

## Motivation

Workflow jobs pushed to Codeberg wait in a shared queue before a hosted Forgejo Actions
runner becomes available. That wait slows down the feedback loop while developing
pipelines. `gbrennon-runner` runs those same jobs locally to shorten the
edit-run-inspect cycle before pushing.

## Goals

- Run Forgejo Actions workflow jobs locally against a checked-out repository.
- Shorten the feedback loop compared to waiting for hosted Codeberg runners.
- Reproduce the hosted runner environment closely enough to trust local results.

## Status

Working. The `gbr` CLI runs workflows locally and registers/serves runners for any
Forgejo instance and scope (user, organization, repository, or admin).

## Running workflows locally

Run the workflows in `.forgejo/workflows/` on your own machine with the official
[`forgejo-runner exec`](https://forgejo.org/docs/latest/admin/actions/) command. No Forgejo
server is involved: exec runs each job in a container directly from the workflow files.

### Prerequisites

- `forgejo-runner` on your `PATH`.
- A running rootless podman socket. Check it with `systemctl --user status podman.socket`.
- `just` for the convenience recipes below.

There is no `docker` binary on this setup, so `DOCKER_HOST` must point at the podman socket,
and the container daemon socket mount must be disabled with `--container-daemon-socket -`.
The `justfile` recipes handle both automatically.

### Commands

- `just ci-list` — list the jobs discovered from the workflow files.
- `just ci-local` — run every workflow.
- `just ci-job check` — run a single job by its id.

The recipes pass extra flags through, e.g. `just ci-local -E pull_request` or
`just ci-local --dryrun`.

Without `just`, run the equivalent directly:

```bash
DOCKER_HOST=unix:///run/user/$(id -u)/podman/podman.sock \
  forgejo-runner exec --workflows .forgejo/workflows \
  --image ghcr.io/catthehacker/ubuntu:act-latest --container-daemon-socket -
```

### Behavior notes

- exec ignores the `runs-on:` label and uses the `--image` value for every job.
- exec skips `actions/checkout` and copies the current working tree into the container.
- `forgejo.*`/`github.*` event-context values are only partially populated locally, so
  workflows that depend on rich event context may behave differently than on Codeberg.
- `--container-daemon-socket -` disables mounting the host docker socket into the job
  container, which is required on a podman-only host with no `/var/run/docker.sock`.

## Installing the gbr CLI

The `just` recipes are for development inside a checkout. Install the same
commands once as the `gbr` CLI to use them from any repository:

- `just install` — copy the CLI to `~/.local/share/gbr` and link `gbr` into
  `~/.local/bin`.
- `bash scripts/install.sh` — the same install without `just`.

The install is idempotent; a foreign file already at `~/.local/bin/gbr` is moved
to `gbr.bak`. Override the targets with `GBR_HOME` and `GBR_BIN_DIR`.

From any repository checkout:

- `gbr list` — list the jobs Forgejo would run.
- `gbr run` — run every workflow; extra `forgejo-runner` flags pass through.
- `gbr job check` — run a single job by its id.
- `gbr register NAME [options]` — create a runner on any Forgejo instance via its API.
- `gbr list-targets` — show every registered runner target.
- `gbr remove-target NAME` — delete a registered runner target.
- `gbr daemon` — run one runner process that serves every registered target.
- `gbr prune [--all] [--volumes]` — manually reclaim podman disk space so rootless
  storage does not hit its quota.
- `gbr gc [options]` — periodic garbage collection: prune stopped containers,
  unused images/volumes/networks older than `--keep` (default 72h), clear build
  cache, and remove stale `~/.cache/act` entries. Never touches running
  containers or what they use. `gbr daemon` also runs `gbr gc` in-process every
  `GBR_GC_INTERVAL` (default 1h; `0` disables), and `just install-service`
  schedules `gbr gc` hourly via a `gbr-prune.timer` systemd user unit — either
  layer alone keeps the quota from filling.

### `attempt to write a readonly database`

If jobs fail at `docker create` with `... adding volume ... to database: attempt to
write a readonly database`, restart the podman service:

```bash
systemctl --user restart podman.service
```

The service installed by `just install-service` performs this restart before starting
`gbr`.

Without installing, run the CLI straight from the checkout with `just gbr <command>`.

## Running GitHub Actions locally

GitHub workflows in `.github/workflows/` can be run locally with `act` and the same
rootless Podman setup:

- `gbr github list` — list GitHub workflow jobs.
- `gbr github run` — run GitHub workflows locally.
- `gbr github job check` — run one GitHub job by id.

Install `act` and authenticate with GitHub CLI (`gh auth login`) for OAuth-backed
API access. An explicit `--token` or `GITHUB_TOKEN` can be used instead.

Personal GitHub accounts do not have a native all-repositories runner scope. The
account-wide registration command enumerates repositories you own and creates one
managed runner per repository:

```bash
gbr register-all-repos github my-account \
  --name my-machine

gbr daemon
```

The daemon rediscovers owned repositories hourly by default, so newly created
repositories are registered automatically. Set `GBR_GITHUB_SYNC_INTERVAL=0` to
disable this behavior.

See [the GitHub registration guide](docs/registering-on-github.md) for permissions,
OAuth setup, runner installation, synchronization, and cleanup behavior.

## Registering runners for any Forgejo repository

`gbr register` creates a runner on any Forgejo instance through the Forgejo HTTP API and
stores its `uuid` and `token` in a per-target file under `~/.local/share/gbr/targets/`.
The scope decides which jobs the runner receives:

- `--scope user` — every repository owned by the token's user.
- `--scope org --owner ORG` — every repository in an organization.
- `--scope repo --owner OWNER --repo REPO` — a single repository.
- `--scope admin` — every repository on the instance (admin token required).

Use `gbr register-all-repos NAME` when one runner should serve every repository owned by
the authenticated user without specifying an owner or repository. See the
[Forgejo registration guide](docs/registering-on-forgejo.md) for the account-wide flow,
token requirements, and scope details.

Register one or more targets, then run a single daemon for all of them:

```bash
gbr register codeberg-app \
  --instance https://codeberg.org \
  --scope repo --owner myuser --repo myapp \
  --name my-machine --token <forgejo-pat-with-write:actions>

gbr daemon
```

The daemon generates a combined `forgejo-runner` config with one `server.connections`
entry per target and serves them all in one process.

### Run the daemon as a systemd user service

See the [systemd setup](docs/registering-on-forgejo.md#keeping-it-running-with-systemd)
after registering at least one target.

See [docs/using-codeberg-runner.md](docs/using-codeberg-runner.md) for how Forgejo and
Codeberg display workflow status, including an optional Actions badge.

## License

This project is licensed under the [MIT License](LICENSE).

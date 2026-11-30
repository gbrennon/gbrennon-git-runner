# Registering GitHub runners

`gbre` supports personal GitHub accounts in addition to Forgejo. GitHub does not
provide a personal-account-wide runner scope, so `gbre` enumerates repositories
owned by the authenticated user and manages one repository runner for each.
The current implementation does not provide a single-repository GitHub
registration command.

## Prerequisites

- `act` on `PATH` for local workflow execution.
- `curl`, `jq`, `tar`, and rootless Podman.
- The official GitHub Actions runner is downloaded automatically when `gbre daemon`
  first starts a registered repository runner.
- A GitHub token with permission to administer self-hosted runners and read the
  user's repositories.

## Authentication

The CLI resolves credentials in this order:

1. `--token TOKEN`.
2. `GITHUB_TOKEN`.
3. `gh auth token` from an authenticated GitHub CLI session.

For the OAuth-backed path:

```bash
gh auth login
```

Then register all repositories owned by the authenticated personal account:

```bash
gbre register-all-repos github my-account \
  --name my-machine
```

Use an explicit token when needed:

```bash
gbre register-all-repos github my-account \
  --name my-machine \
  --token "$GITHUB_TOKEN"
```

The command creates one private target record per repository. Registration
failures identify the affected repository and can be retried without losing
successful registrations.

Only repositories created within the last two years are registered by default.
Set `GBRE_GITHUB_REPO_MAX_AGE_YEARS` to change the age limit, or set it to `0`
to include all repositories. The cutoff uses GitHub's `created_at` timestamp.

While `gbre daemon` is running, GitHub repositories are rediscovered hourly by
default. Newly created repositories are registered and started automatically.
Set `GBRE_GITHUB_SYNC_INTERVAL=0` to disable this synchronization, or use another
`sleep` duration such as `30m`.

## Running

Start the managed runners together with any Forgejo targets:

```bash
gbre daemon
```

Run GitHub workflows locally without contacting GitHub's runner service:

```bash
gbre github list
gbre github run
gbre github job JOB
```

Local execution reads `.github/workflows/` and uses `act` with the configured
Podman socket and image.

## Target management

```bash
gbre list-targets
gbre remove-target my-account--repository
```

Target files contain registration credentials and are stored with mode `600`
under `${GBRE_HOME:-~/.config/gbre}/targets/`.
Do not copy or publish them. Re-register targets after rotating the GitHub token
or when GitHub registration tokens expire.

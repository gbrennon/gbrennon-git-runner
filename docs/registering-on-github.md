# Registering GitHub runners

`gbr` supports personal GitHub accounts in addition to Forgejo. GitHub does not
provide a personal-account-wide runner scope, so `gbr` enumerates repositories
owned by the authenticated user and manages one repository runner for each.

## Prerequisites

- `act` on `PATH` for local workflow execution.
- `curl`, `jq`, `tar`, and rootless Podman.
- The official GitHub Actions runner is downloaded automatically when `gbr daemon`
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
gbr register-all-repos github my-account \
  --name my-machine
```

Use an explicit token when needed:

```bash
gbr register-all-repos github my-account \
  --name my-machine \
  --token "$GITHUB_TOKEN"
```

The command creates one private target record per repository. Registration
failures identify the affected repository and can be retried without losing
successful registrations.

While `gbr daemon` is running, GitHub repositories are rediscovered hourly by
default. Newly created repositories are registered and started automatically.
Set `GBR_GITHUB_SYNC_INTERVAL=0` to disable this synchronization, or use another
`sleep` duration such as `30m`.

## Running

Start the managed runners together with any Forgejo targets:

```bash
gbr daemon
```

Run GitHub workflows locally without contacting GitHub's runner service:

```bash
gbr github list
gbr github run
gbr github job check
```

Local execution reads `.github/workflows/` and uses `act` with the configured
Podman socket and image.

## Target management

```bash
gbr list-targets
gbr remove-target my-account--repository
```

Target files contain registration credentials and are stored with mode `600`.
Do not copy or publish them. Re-register targets after rotating the GitHub token
or when GitHub registration tokens expire.

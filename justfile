podman_sock := "unix:///run/user/" + `id -u` + "/podman/podman.sock"
image := "ghcr.io/catthehacker/ubuntu:act-latest"
workflows := ".forgejo/workflows"
default:
    @just --list


# List the jobs Forgejo would run, discovered from the workflow files
ci-list:
    DOCKER_HOST={{podman_sock}} forgejo-runner exec --workflows {{workflows}} --list

# Run every workflow locally against the rootless podman socket
ci-local *ARGS:
    DOCKER_HOST={{podman_sock}} forgejo-runner exec --workflows {{workflows}} --image {{image}} --container-daemon-socket - {{ARGS}}

# Run a single job by its id, e.g. `just ci-job check`
ci-job job *ARGS:
    DOCKER_HOST={{podman_sock}} forgejo-runner exec --workflows {{workflows}} --image {{image}} --container-daemon-socket - --job {{job}} {{ARGS}}

# Register a runner on any Forgejo instance via the API, e.g. `just register mine --instance https://codeberg.org --scope repo --owner me --repo app --name ci --token TOKEN`
register name *ARGS:
    @bash cli/gbr register {{name}} {{ARGS}}

# List the registered runner targets
list-targets:
    @bash cli/gbr list-targets

# Remove a registered runner target by name
remove-target name:
    @bash cli/gbr remove-target {{name}}

# Run one runner daemon for all registered targets
daemon:
    @bash cli/gbr daemon

# Run the gbr CLI from the checkout without installing it
gbr *ARGS:
    @bash cli/gbr {{ARGS}}

# Install the gbr CLI into the user PATH by delegating to scripts/install.sh
install:
    @bash scripts/install.sh

# Install gbr and enable its user systemd service
install-service: install
    @mkdir -p "{{ env_var("HOME") }}/.config/systemd/user"
    @printf '%s\n' \
        '[Unit]' \
        'Description=Forgejo Actions runner managed by gbr' \
        'After=network-online.target podman.socket' \
        'Wants=network-online.target podman.socket' \
        'Requires=podman.socket' \
        '' \
        '[Service]' \
        '# Restart the podman API service so the runner always talks to a fresh' \
        '# instance. A long-lived (--time=0) podman service goes stale after a' \
        '# podman package upgrade and then fails container/volume creation with' \
        '# "attempt to write a readonly database".' \
        'ExecStartPre=-/usr/bin/systemctl --user restart podman.service' \
        'ExecStart=%h/.local/bin/gbr daemon' \
        'Restart=on-failure' \
        'RestartSec=10' \
        'Environment=GBR_HOME=%h/.config/gbr' \
        'Environment=PATH=%h/.local/bin:/usr/local/bin:/usr/bin:/bin' \
        '' \
        '[Install]' \
        'WantedBy=default.target' \
        > "{{ env_var("HOME") }}/.config/systemd/user/gbr-runner.service"
    @rm -f "{{ env_var("HOME") }}/.config/systemd/user/gbr-prune.timer" "{{ env_var("HOME") }}/.config/systemd/user/gbr-prune.service"
    @printf '%s\n' \
        '[Unit]' \
        'Description=Reclaim podman disk space for gbr runner' \
        'After=podman.socket' \
        'Wants=podman.socket' \
        '' \
        '[Service]' \
        'Type=oneshot' \
        'ExecStart=%h/.local/bin/gbr gc' \
        'Environment=GBR_HOME=%h/.config/gbr' \
        'Environment=PATH=%h/.local/bin:/usr/local/bin:/usr/bin:/bin' \
        > "{{ env_var("HOME") }}/.config/systemd/user/gbr-prune.service"
    @printf '%s\n' \
        '[Unit]' \
        'Description=Periodically reclaim podman disk space for gbr runner' \
        '' \
        '[Timer]' \
        'OnBootSec=15min' \
        'OnUnitActiveSec=1h' \
        'Persistent=true' \
        '' \
        '[Install]' \
        'WantedBy=timers.target' \
        > "{{ env_var("HOME") }}/.config/systemd/user/gbr-prune.timer"
    @systemctl --user daemon-reload
    @systemctl --user enable gbr-runner.service
    @systemctl --user restart gbr-runner.service
    @systemctl --user enable gbr-prune.timer
    @systemctl --user restart gbr-prune.timer

# Follow logs for the gbr user systemd service
logs:
    @journalctl --user -u gbr-runner.service --no-pager -n 50 -f

# Verify the gbr service state and print recent logs
verify-logs:
    @systemctl --user --no-pager --full status gbr-runner.service
    @journalctl --user -u gbr-runner.service --no-pager -n 20
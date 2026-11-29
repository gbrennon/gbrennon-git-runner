#!/usr/bin/env bash

gbr_github_act_args() {
  printf '%s\n' \
    --workflows "$(gbr_github_workflows)" \
    --container-daemon-socket - \
    -P "ubuntu-latest=$(gbr_image)"
}

gbr_github_list() {
  gbr_require_act || return 1
  gbr_require_workflows_dir "$(gbr_github_workflows)"
  local args=(--workflows "$(gbr_github_workflows)" --container-daemon-socket -
    -P "ubuntu-latest=$(gbr_image)" --list)
  DOCKER_HOST="$(gbr_podman_socket)" act "${args[@]}" "$@"
}

gbr_github_run() {
  gbr_require_act || return 1
  gbr_require_workflows_dir "$(gbr_github_workflows)"
  local args=(--workflows "$(gbr_github_workflows)" --container-daemon-socket -
    -P "ubuntu-latest=$(gbr_image)")
  DOCKER_HOST="$(gbr_podman_socket)" act "${args[@]}" "$@"
}

gbr_github_job() {
  if [ "$#" -lt 1 ]; then
    echo "gbr github job: job requires a job id" >&2
    return 1
  fi
  local job_id="$1"
  shift
  gbr_require_act || return 1
  gbr_require_workflows_dir "$(gbr_github_workflows)"
  local args=(--workflows "$(gbr_github_workflows)" --container-daemon-socket -
    -P "ubuntu-latest=$(gbr_image)" --job "$job_id")
  DOCKER_HOST="$(gbr_podman_socket)" act "${args[@]}" "$@"
}

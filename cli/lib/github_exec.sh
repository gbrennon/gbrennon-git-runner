#!/usr/bin/env bash

fjr_github_act_args() {
  printf '%s\n' \
    --workflows "$(fjr_github_workflows)" \
    --container-daemon-socket - \
    -P "ubuntu-latest=$(fjr_image)"
}

fjr_github_list() {
  fjr_require_act || return 1
  fjr_require_workflows_dir "$(fjr_github_workflows)"
  local args=(--workflows "$(fjr_github_workflows)" --container-daemon-socket -
    -P "ubuntu-latest=$(fjr_image)" --list)
  DOCKER_HOST="$(fjr_podman_socket)" act "${args[@]}" "$@"
}

fjr_github_run() {
  fjr_require_act || return 1
  fjr_require_workflows_dir "$(fjr_github_workflows)"
  local args=(--workflows "$(fjr_github_workflows)" --container-daemon-socket -
    -P "ubuntu-latest=$(fjr_image)")
  DOCKER_HOST="$(fjr_podman_socket)" act "${args[@]}" "$@"
}

fjr_github_job() {
  if [ "$#" -lt 1 ]; then
    echo "fjr github job: job requires a job id" >&2
    return 1
  fi
  local job_id="$1"
  shift
  fjr_require_act || return 1
  fjr_require_workflows_dir "$(fjr_github_workflows)"
  local args=(--workflows "$(fjr_github_workflows)" --container-daemon-socket -
    -P "ubuntu-latest=$(fjr_image)" --job "$job_id")
  DOCKER_HOST="$(fjr_podman_socket)" act "${args[@]}" "$@"
}

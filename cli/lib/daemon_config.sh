#!/usr/bin/env bash

gbr_daemon_config_header() {
  cat <<'YAML'
log:
  level: info

runner:
  file: .runner
  capacity: 1
  timeout: 3h

cache:
  enabled: true

container:
  network: host
  docker_host: "-"
  valid_volumes: []

server:
  connections:
YAML
}

gbr_emit_labels() {
  local labels_csv="$1"
  local label
  local IFS=','
  for label in $labels_csv; do
    [ -n "$label" ] || continue
    printf '        - "%s"\n' "$label"
  done
}

gbr_emit_connection() {
  local name="$1"
  local content
  content="$(gbr_read_target "$name")"

  local instance uuid token labels
  instance="$(gbr_target_field "$content" instance)"
  uuid="$(gbr_target_field "$content" uuid)"
  token="$(gbr_target_field "$content" token)"
  labels="$(gbr_target_field "$content" labels)"

  printf '    %s:\n' "$name"
  printf '      url: %s/\n' "${instance%/}"
  printf '      uuid: %s\n' "$uuid"
  printf '      token: %s\n' "$token"
  printf '      labels:\n'
  gbr_emit_labels "$labels"
}

gbr_forgejo_target_names() {
  local name content provider
  while IFS= read -r name; do
    [ -n "$name" ] || continue
    content="$(gbr_read_target "$name")"
    provider="$(gbr_target_field "$content" provider)"
    [ "$provider" != "github" ] && printf '%s\n' "$name"
  done < <(gbr_list_targets)
}

gbr_generate_daemon_config() {
  local names
  names="$(gbr_forgejo_target_names)"
  if [ -z "$names" ]; then
    echo "gbr: no Forgejo targets registered. Run 'gbr register' first." >&2
    return 1
  fi

  gbr_daemon_config_header
  local name
  while IFS= read -r name; do
    gbr_emit_connection "$name"
  done <<< "$names"
}
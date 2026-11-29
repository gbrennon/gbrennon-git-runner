#!/usr/bin/env bash

# Periodic garbage collection for the disk space the runner consumes.
#
# `gbre prune` is a thin wrapper around `podman system prune` for manual use.
# `gbre gc` is the thorough, periodic variant: it prunes stopped containers,
# unused images/volumes/networks older than a keep window, clears build
# cache, and removes stale entries from the forgejo-runner action cache
# (~/.cache/act) that otherwise grow without bound.
#
# Safe by default:
#   - running containers (and the images/volumes they use) are never touched;
#   - only podman resources older than --keep (default 72h) are pruned;
#   - only children of the act cache dir are removed, never the dir itself;
#   - /tmp and named compose volumes still referenced by containers are left alone.
#
# Environment overrides:
#   GBRE_GC_KEEP (default 72h), GBRE_GC_ACT_TTL_DAYS (default 14, 0 disables),
#   GBRE_ACT_CACHE_DIR (default $HOME/.cache/act),
#   GBRE_GC_PRUNE_IMAGES (default 1, 0 skips image pruning),
#   GBRE_GC_INTERVAL (default 1h, used by `gbre daemon`; 0 disables).

gbre_gc_keep() {
  printf '%s' "${GBRE_GC_KEEP:-72h}"
}

gbre_gc_act_ttl_days() {
  printf '%s' "${GBRE_GC_ACT_TTL_DAYS:-14}"
}

gbre_act_cache_dir() {
  printf '%s' "${GBRE_ACT_CACHE_DIR:-$HOME/.cache/act}"
}

gbre_gc_interval() {
  printf '%s' "${GBRE_GC_INTERVAL:-1h}"
}

gbre_gc_usage() {
  cat <<'USAGE'
Usage: gbre gc [--keep DURATION] [--act-ttl DAYS] [--act-cache DIR] [--no-images] [--dry-run]

  --keep DURATION   only prune podman resources older than this (default 72h,
                    from GBRE_GC_KEEP; podman Go duration like 24h, 7d)
  --act-ttl DAYS    remove act cache entries not modified for DAYS
                    (default 14, from GBRE_GC_ACT_TTL_DAYS; 0 disables)
  --act-cache DIR   action cache dir (default ~/.cache/act, from GBRE_ACT_CACHE_DIR)
  --no-images       skip image pruning (keep the runner image cached)
  --dry-run, -n     print what would be removed without removing it
USAGE
}

gbre_gc_podman() {
  DOCKER_HOST="$(gbre_podman_socket)" "$(gbre_podman_bin)" "$@"
}

# True when the daemon's in-process gc loop should run for this interval value.
gbre_gc_enabled() {
  case "$1" in
    ""|0|off|OFF|no|NO|never|NEVER|false|FALSE|disabled|DISABLED)
      return 1;;
  esac
  return 0
}

gbre_gc() {
  local keep act_ttl act_cache dry_run=0 prune_images=1

  keep="$(gbre_gc_keep)"
  act_ttl="$(gbre_gc_act_ttl_days)"
  act_cache="$(gbre_act_cache_dir)"
  if [ "${GBRE_GC_PRUNE_IMAGES:-1}" = "0" ]; then
    prune_images=0
  fi

  while [ "$#" -gt 0 ]; do
    case "$1" in
      --keep)
        [ "$#" -ge 2 ] || { echo "gbre gc: --keep requires a value" >&2; return 1; }
        keep="$2"; shift 2;;
      --keep=*)
        keep="${1#--keep=}"; shift;;
      --act-ttl)
        [ "$#" -ge 2 ] || { echo "gbre gc: --act-ttl requires a value" >&2; return 1; }
        act_ttl="$2"; shift 2;;
      --act-ttl=*)
        act_ttl="${1#--act-ttl=}"; shift;;
      --act-cache)
        [ "$#" -ge 2 ] || { echo "gbre gc: --act-cache requires a value" >&2; return 1; }
        act_cache="$2"; shift 2;;
      --act-cache=*)
        act_cache="${1#--act-cache=}"; shift;;
      --no-images)
        prune_images=0; shift;;
      --dry-run|--dryrun|-n)
        dry_run=1; shift;;
      -h|--help|help)
        gbre_gc_usage; return 0;;
      *)
        echo "gbre gc: unknown option: $1" >&2; return 1;;
    esac
  done

  case "$act_ttl" in
    ''|*[!0-9]*)
      echo "gbre gc: --act-ttl must be a non-negative number of days (got '$act_ttl')" >&2
      return 1;;
  esac

  gbre_require_podman || return 1

  if [ "$dry_run" -eq 1 ]; then
    echo "gbre gc --dry-run: would run:" >&2
    echo "  podman container prune --force --filter until=${keep}" >&2
    if [ "$prune_images" -eq 1 ]; then
      echo "  podman image prune --force --all --filter until=${keep}" >&2
    fi
    echo "  podman volume prune --force --filter until=${keep}" >&2
    echo "  podman network prune --force --filter until=${keep}" >&2
    echo "  podman image prune --force --build-cache" >&2
    if [ "$act_ttl" != "0" ]; then
      echo "  find ${act_cache} -mindepth 1 -maxdepth 1 -mtime +${act_ttl} -exec rm -rf {} +" >&2
      if [ -d "$act_cache" ]; then
        find "$act_cache" -mindepth 1 -maxdepth 1 -mtime "+$act_ttl" -print 2>/dev/null | sed 's/^/  would remove: /' >&2 || true
      fi
    fi
    return 0
  fi

  local failures=0

  echo "gbre: collecting garbage (keep=${keep}, act-ttl=${act_ttl}d)" >&2

  gbre_gc_podman container prune --force --filter "until=${keep}" >&2 \
    || { echo "gbre gc: container prune failed" >&2; failures=$((failures + 1)); }

  # Image/volume/network prune are best-effort: podman exits non-zero when
  # individual items are skipped (e.g. an image still referenced by an
  # external container) even though everything else was reclaimed.
  if [ "$prune_images" -eq 1 ]; then
    gbre_gc_podman image prune --force --all --filter "until=${keep}" >&2       || echo "gbre gc: image prune partially skipped (some images still in use; ignoring)" >&2
  fi

  gbre_gc_podman volume prune --force --filter "until=${keep}" >&2     || echo "gbre gc: volume prune partially skipped (ignoring)" >&2

  gbre_gc_podman network prune --force --filter "until=${keep}" >&2     || echo "gbre gc: network prune partially skipped (ignoring)" >&2

  # Best effort: older podman releases may not know --build-cache.
  gbre_gc_podman image prune --force --build-cache >&2 \
    || echo "gbre gc: build-cache prune skipped/failed (ignoring)" >&2

  gbre_gc_act_cache "$act_cache" "$act_ttl" || failures=$((failures + 1))

  if [ "$failures" -ne 0 ]; then
    echo "gbre gc: finished with ${failures} error(s)" >&2
    return 1
  fi
  echo "gbre gc: done" >&2
}

# Remove stale children of the forgejo-runner action cache dir.
gbre_gc_act_cache() {
  local act_cache="$1" act_ttl="$2"

  if [ "$act_ttl" = "0" ]; then
    return 0
  fi
  if [ ! -d "$act_cache" ]; then
    return 0
  fi
  case "$act_cache" in
    ""|/|"$HOME")
      echo "gbre gc: refusing to clean unsafe act cache dir '$act_cache'" >&2
      return 1;;
  esac

  local removed=0
  local entry
  while IFS= read -r entry; do
    [ -n "$entry" ] || continue
    if rm -rf -- "$entry" 2>/dev/null; then
      removed=$((removed + 1))
    else
      echo "gbre gc: failed to remove $entry" >&2
    fi
  done < <(find "$act_cache" -mindepth 1 -maxdepth 1 -mtime "+$act_ttl" -print 2>/dev/null)

  echo "gbre gc: removed ${removed} stale entr(ies) from ${act_cache}" >&2
}

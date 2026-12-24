#!/usr/bin/env bash
# Shared fail-closed process lifecycle helpers for privileged CI collection.

builder_processes() {
  local builder_uid=$1 proc_root=${2:-/proc}
  local proc status uid state ppid name proc_uid

  for proc in "$proc_root"/[0-9]*; do
    [[ -d $proc && ! -L $proc ]] || continue
    status="$proc/status"
    [[ -e $status ]] || continue
    if [[ ! -r $status || -L $status ]]; then
      # A matching process whose status cannot be read is not a zombie. The
      # proc directory owner is its effective UID on Linux, so retain it as an
      # unresolved, fail-closed record without reading argv or environment.
      proc_uid=$(stat -c %u -- "$proc" 2>/dev/null || true)
      [[ $proc_uid == "$builder_uid" ]] && printf '%s\t?\t?\tunreadable\n' "${proc##*/}"
      continue
    fi

    # Read each record once. A process may exit between enumeration and this
    # read; skip only that vanished record and determine survivors by rescanning.
    if ! read -r uid state ppid name < <(
      awk '
        /^Uid:/ { uid=$2 }
        /^State:/ { state=$2 }
        /^PPid:/ { ppid=$2 }
        /^Name:/ { name=$2 }
        END {
          if (uid != "") {
            if (state == "") state="?"
            if (ppid == "") ppid="?"
            if (name == "") name="unknown"
            print uid, state, ppid, name
          }
        }
      ' "$status" 2>/dev/null || true
    ); then
      continue
    fi
    [[ $uid == "$builder_uid" && -n $state && -n $ppid && -n $name ]] || continue

    # Z processes have exited and cannot mutate protected paths. Every other
    # state, including D or an unrecognized state, remains actionable.
    [[ $state != Z ]] || continue
    name=$(printf '%s' "$name" | LC_ALL=C tr -cd '[:alnum:]_.+-' | cut -c1-64)
    [[ -n $name ]] || name=unknown
    printf '%s\t%s\t%s\t%s\n' "${proc##*/}" "$state" "$ppid" "$name"
  done
}

terminate_builder_processes() {
  local builder_uid=$1 proc_root=${2:-/proc}
  local -a processes=()
  local process pid

  mapfile -t processes < <(builder_processes "$builder_uid" "$proc_root")
  for process in "${processes[@]}"; do
    IFS=$'\t' read -r pid _ <<<"$process"
    kill -TERM "$pid" 2>/dev/null || true
  done
  sleep 1

  mapfile -t processes < <(builder_processes "$builder_uid" "$proc_root")
  for process in "${processes[@]}"; do
    IFS=$'\t' read -r pid _ <<<"$process"
    kill -KILL "$pid" 2>/dev/null || true
  done
  sleep 1

  mapfile -t processes < <(builder_processes "$builder_uid" "$proc_root")
  if (( ${#processes[@]} )); then
    printf '%s\n' "${processes[@]}"
    return 1
  fi
}

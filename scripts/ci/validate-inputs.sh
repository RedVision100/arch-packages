#!/usr/bin/env bash
# Validate only fixed-schema workflow inputs before they reach shell commands.

validate_inputs() {
  if [[ $# -ne 3 ]]; then
    printf 'expected package, packaging commit, and package job count\n' >&2
    return 2
  fi

  local package=$1
  local packaging_commit=$2
  local package_jobs=$3

  case $package in
    ghostty) ;;
    *)
      printf 'unsupported package: %s\n' "$package" >&2
      return 2
      ;;
  esac

  if [[ ! $packaging_commit =~ ^[0-9a-f]{40}$ ]]; then
    printf 'packaging commit must be a lowercase 40-character SHA-1\n' >&2
    return 2
  fi

  case $package_jobs in
    1|2|4) ;;
    *)
      printf 'package jobs must be one of: 1, 2, 4\n' >&2
      return 2
      ;;
  esac
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  validate_inputs "$@"
fi

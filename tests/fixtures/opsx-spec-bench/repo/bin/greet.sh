#!/usr/bin/env bash
# Print a greeting for the name in a config file. Bash 3.2 compatible.
set -euo pipefail

CONFIG_name=world

# read_config <file> : set CONFIG_name from the file's "name=" line.
read_config() {
  local line
  while IFS= read -r line || [[ -n $line ]]; do
    case $line in
      name=*) CONFIG_name=${line#name=} ;;
    esac
  done <"$1"
}

main() {
  local log="" config=""
  while [[ $# -gt 0 ]]; do
    case $1 in
      --log)
        log=$2
        shift 2
        ;;
      *)
        config=$1
        shift
        ;;
    esac
  done
  if [[ -n $config ]]; then
    read_config "$config"
  fi
  printf 'Hello, %s!\n' "$CONFIG_name"
  if [[ -n $log ]]; then
    printf '%s Hello, %s!\n' "$(date +%Y-%m-%d)" "$CONFIG_name" >>"$log"
  fi
}

main "$@"

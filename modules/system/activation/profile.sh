# shellcheck shell=bash

# Read the generation link itself, even if its store path was collected
profile_generation() {
  local profile=$1 target base=${1##*/}
  if [[ -z $base || $base == . || $base == .. || $base =~ -[0-9]+-link || $profile == *$'\n'* ]]; then
    printf >&2 'error: expected a profile path, not a directory or generation link\n'
    return 2
  fi
  if [[ -L $profile ]]; then
    target=$(readlink -- "$profile") || return
    if [[ $target == "$base-"* && ${target#"$base-"} =~ ^[1-9][0-9]*-link$ ]]; then
      printf '%s\n' "$target"
      return
    fi
  elif [[ ! -e $profile ]]; then
    return 0
  fi
  printf >&2 'error: refusing to replace an unrelated profile destination: %s\n' "$profile"
  return 2
}
